import 'package:massdrive/core/data/sources/api_error.dart';
import 'package:massdrive/core/utils/friendly_error.dart';
import 'package:massdrive/features/food_live/domain/food_order.dart';
import 'package:massdrive/features/incoming_job/data/sources/food_delivery_api_service.dart';
import 'package:massdrive/features/job_live/domain/repositories/job_live_repository.dart';

/// Why a driver gives an accepted order back (`reason` of
/// POST /api/food/driver/orders/:id/cancel).
enum GiveBackReason {
  vehicleBreakdown('vehicle_breakdown', 'รถเสีย'),
  emergency('emergency', 'เหตุฉุกเฉิน'),
  longPickupTime('long_pickup_time', 'รอรับอาหารนานเกินไป'),
  other('other', 'อื่นๆ');

  const GiveBackReason(this.code, this.label);
  final String code;
  final String label;
}

/// What a step that ends a food order (or starts ending it) came to.
enum FoodStep {
  /// It went through.
  done,

  /// The driver isn't on the order any more: close its screen.
  closed,

  /// Nothing changed: say why, and let the driver try again.
  stay,

  /// The backend has no no-show report (never sent, or it ran out): the
  /// driver has to report again.
  reportAgain,

  /// The office wants a photo with every delivery (PROOF_REQUIRED).
  proofRequired,

  /// The photo's key wasn't accepted (INVALID_FILE_KEY): upload it again.
  proofInvalid,
}

FoodStepResult? _proofRefused(int status, String? code) =>
    switch ((status, code)) {
      (400, 'PROOF_REQUIRED') => const FoodStepResult(FoodStep.proofRequired),
      (400, 'INVALID_FILE_KEY') => const FoodStepResult(FoodStep.proofInvalid),
      _ => null,
    };

class FoodStepResult {
  const FoodStepResult(this.step, {this.message, this.status});

  final FoodStep step;

  /// What to tell the driver.
  final String? message;

  /// The order's status, when it was read again on the way.
  final String? status;
}

const foodPickedUpMessage =
    'รับอาหารแล้ว คืนงานไม่ได้ หากส่งไม่ได้ให้กด "ติดต่อลูกค้าไม่ได้"';
const foodGiveBackLimitMessage =
    'คุณคืนงานเกินจำนวนที่กำหนด กรุณาลองใหม่ภายหลัง';
const foodTooEarlyMessage = 'ยังไม่ครบเวลารอลูกค้า กรุณารออีกสักครู่';
const foodReportAgainMessage =
    'การแจ้งครั้งก่อนหมดอายุแล้ว กรุณากด "ติดต่อลูกค้าไม่ได้" อีกครั้ง';

/// The calls that take a food order from the pick-up to its end, with every answer
/// read into a [FoodStepResult]. Where the answer doesn't say where the order
/// stands (400, 5xx, no answer at all) it asks GET .../orders/active.
class FoodFinish {
  FoodFinish(this._api, this._jobs);

  final FoodDeliveryApiService _api;
  final JobLiveRepository _jobs;

  /// Requests that may have gone through without the answer reaching us: if
  /// the order turns out to be gone, it was this driver's doing.
  final _unanswered = <String>{};

  /// The food is on the bike. Sent again after a lost answer it is refused,
  /// though the order did move on.
  Future<FoodStepResult> pickedUp(String orderId) => _run(
    'picked-up',
    orderId,
    () => _api.pickedUpOrder(orderId),
    ends: false,
    reaches: 'DRIVER_PICKED_UP',
  );

  /// Give the order back before the pick-up.
  Future<FoodStepResult> giveBack(String orderId, GiveBackReason reason) =>
      _run(
        'cancel',
        orderId,
        () => _api.giveBackOrder(orderId, reason.code),
        refused: (status, code) => switch ((status, code)) {
          (409, 'ORDER_PICKED_UP') => const FoodStepResult(
            FoodStep.stay,
            message: foodPickedUpMessage,
            status: 'DRIVER_PICKED_UP',
          ),
          (409, 'ORDER_ENDED') => const FoodStepResult(
            FoodStep.closed,
            message: 'ออเดอร์นี้จบไปแล้ว',
          ),
          (429, _) => const FoodStepResult(
            FoodStep.stay,
            message: foodGiveBackLimitMessage,
          ),
          _ => null,
        },
      );

  /// Tell the customer the driver is at the door. Once per wait: sending it
  /// again starts the wait over.
  Future<FoodStepResult> reportNoShow(String orderId) =>
      _run('no-show', orderId, () => _api.reportNoShow(orderId), ends: false);

  /// Close the order as not delivered, after the wait. [proofPhoto]: the
  /// file key of a photo, here and in [delivered].
  Future<FoodStepResult> failed(String orderId, {String? proofPhoto}) => _run(
    'failed',
    orderId,
    () => _api.failedOrder(orderId, proofPhoto: proofPhoto),
    refused: (status, code) => status == 409
        ? const FoodStepResult(FoodStep.stay, message: foodTooEarlyMessage)
        : _proofRefused(status, code),
    // The order is still on the bike, so what's missing is the report.
    stillHeld: (status) => status == 400
        ? const FoodStepResult(
            FoodStep.reportAgain,
            message: foodReportAgainMessage,
          )
        : null,
  );

  Future<FoodStepResult> delivered(String orderId, {String? proofPhoto}) =>
      _run(
        'delivered',
        orderId,
        () => _api.deliveredOrder(orderId, proofPhoto: proofPhoto),
        refused: _proofRefused,
      );

  /// [refused] reads an HTTP status and the body's `code` that say it all;
  /// [stillHeld] an HTTP status once the driver is known to hold the order.
  /// [ends]: a success takes the driver off the order. [reaches]: the status
  /// a success leaves the order in.
  Future<FoodStepResult> _run(
    String call,
    String orderId,
    Future<void> Function() send, {
    FoodStepResult? Function(int status, String? code)? refused,
    FoodStepResult? Function(int? status)? stillHeld,
    bool ends = true,
    String? reaches,
  }) async {
    final key = '$call/$orderId';
    try {
      await send();
      return const FoodStepResult(FoodStep.done);
    } catch (e) {
      final http = ApiError.httpOf(e);
      final status = http.status;
      final body = http.body;
      if (status != null) {
        final code = body is Map ? body['code']?.toString() : null;
        if (refused?.call(status, code) case final known?) return known;
      }
      if (ends && (status == null || status >= 500)) _unanswered.add(key);

      // 403: not theirs, no need to ask.
      final now = status == 403
          ? (hold: FoodHold.gone, status: null)
          : await _holdOf(orderId);
      switch (now.hold) {
        case FoodHold.gone:
          return _unanswered.contains(key)
              ? const FoodStepResult(FoodStep.done)
              : const FoodStepResult(
                  FoodStep.closed,
                  message: foodNotYoursMessage,
                );
        case FoodHold.held:
          if (reaches != null && now.status == reaches) {
            return const FoodStepResult(FoodStep.done);
          }
          final known = stillHeld?.call(status);
          return FoodStepResult(
            known?.step ?? FoodStep.stay,
            message:
                known?.message ??
                (call == 'cancel' && now.status == 'DRIVER_PICKED_UP'
                    ? foodPickedUpMessage
                    : friendlyErrorMessage(e)),
            status: now.status,
          );
        case FoodHold.unknown:
          return FoodStepResult(
            FoodStep.stay,
            message: friendlyErrorMessage(e),
          );
      }
    }
  }

  Future<({FoodHold hold, String? status})> _holdOf(String orderId) async {
    try {
      return foodHoldOf(await _jobs.getActiveFoodOrder(), orderId);
    } catch (_) {
      return (hold: FoodHold.unknown, status: null);
    }
  }
}
