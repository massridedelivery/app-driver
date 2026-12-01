import 'package:massdrive/common/widgets/slide_to_confirm.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/common/widgets/qr_image.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/theme/app_palette.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/services/socket_service.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/home/presentation/screens/home_screen.dart';
import 'package:massdrive/features/incoming_job/presentation/controllers/incoming_job_controller.dart';
import 'package:massdrive/features/job_live/domain/repositories/job_live_repository.dart';
import 'package:massdrive/features/messenger/domain/repositories/messenger_repository.dart';
import 'package:massdrive/features/payment/data/payment_api_service.dart';
import 'package:massdrive/features/review/data/customer_review_api.dart';
import 'package:massdrive/core/utils/baht.dart';
import 'package:massdrive/features/payment/domain/collection_amounts.dart';
import 'package:massdrive/features/payment/domain/extra_charge.dart';
import 'package:massdrive/features/payment/presentation/widgets/ride_bill_boxes.dart';
import 'package:massdrive/features/payment/presentation/widgets/extra_charge_sheet.dart';
import 'package:massdrive/features/messenger/domain/models/messenger_order.dart';
import 'package:massdrive/core/utils/friendly_error.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';
import 'package:massdrive/features/incoming_job/domain/models/driver_earnings.dart';
import 'package:massdrive/features/messenger/presentation/controllers/messenger_controller.dart';
import 'package:massdrive/features/call/domain/call_kind.dart';
import 'package:massdrive/features/call/presentation/widgets/call_customer_button.dart';
import 'package:massdrive/features/next_ride/presentation/next_ride_controller.dart';

enum PaymentMethod { cash, qr }

class PaymentScreen extends ConsumerStatefulWidget {
  final String passengerName;
  final double baseFare;

  /// Explicit collect amount/method/title for verticals that don't use the
  /// ride IncomingJobController (e.g. messenger passes its order `fare`).
  final double? amount;
  final String? methodLabel;
  final String? title;

  /// Messenger payer model (dev14). [codAmount] is the goods value collected
  /// from the recipient — a SEPARATE debt from the delivery fee ([amount]),
  /// shown on its own line, never summed. [payer]/[collectAt] describe who pays
  /// and where. [paymentStatus] == 'PAID' means the fee was prepaid (sender QR),
  /// so there is nothing to collect here.
  final double? codAmount;
  final String? payer;
  final String? collectAt;
  final String? paymentStatus;

  /// Mid-trip collection (messenger PICKUP stage): collect the fee, then return
  /// to the live screen (pop true) so the trip continues — instead of the
  /// terminal complete-job + review + home flow. The caller advances the stage.
  final bool midTrip;

  /// Review context for verticals whose job isn't in the ride controller
  /// (messenger passes its order id + service so the post-payment review can
  /// attach to the right order).
  final String? orderId;
  final ReviewService? service;

  /// New payment flow (SCRUM-86): collection gates completion — the job is
  /// marked COMPLETED/delivered only after payment is settled here. When false
  /// (legacy/food), the caller already completed and this screen just collects.
  final bool gateCompletion;

  const PaymentScreen({
    super.key,
    this.passengerName = 'ลูกค้า',
    this.baseFare = 0.0,
    this.amount,
    this.methodLabel,
    this.title,
    this.codAmount,
    this.payer,
    this.collectAt,
    this.paymentStatus,
    this.midTrip = false,
    this.orderId,
    this.service,
    this.gateCompletion = false,
  });

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  PaymentMethod? _currentMethod;

  /// amount_due as the server gave it after the driver set a toll / other
  /// cost here (BE #66); until then what the caller pushed.
  double? _freshAmountDue;
  double? get _amountDue => _freshAmountDue ?? widget.amount;

  /// A toll / other cost is being sent.
  bool _savingCharge = false;

  // The customer pays amount_due: the fare net of any discount, plus the
  // toll and other costs the server holds. No app fee is added on top of the
  // customer's bill — platform commission is deducted separately.
  CollectionAmounts get _amounts {
    final job = ref.read(incomingJobControllerProvider).currentJob;
    return CollectionAmounts.resolve(
      messenger: _isMessenger,
      prepaid: _alreadyPaid || _customerPaid,
      intentAmount: _intentAmount,
      routeAmount: _amountDue,
      jobAmountDue: job?.amountDue,
      jobFare: job?.netIncome,
      baseFare: widget.baseFare,
      cod: widget.codAmount,
    );
  }

  double get _baseFare => _amounts.fee;

  /// The driver's own net and commission for this ride or parcel, from the
  /// server's driver_earnings (BE #191, v1.6.16). Never computed here.
  DriverEarnings? get _earnings => _isMessenger
      ? ref.read(messengerControllerProvider).activeOrder?.driverEarnings
      : ref.read(incomingJobControllerProvider).currentJob?.earnings;

  /// The ride as last read from the server (fare, toll, waiting, discount,
  /// payment status) — the parts of amount_due. Null for messenger.
  IncomingJobModel? get _rideJob =>
      _isMessenger ? null : ref.read(incomingJobControllerProvider).currentJob;

  /// The customer already paid by QR/card (amount_due 0, payment_status PAID).
  bool get _customerPaid =>
      (_rideJob?.paymentStatus ?? '').toUpperCase() == 'PAID';

  /// Show the fare / toll / waiting / discount / earlier-cancel-fee lines
  /// (BE #199, PR #15) when the ride
  /// has any part beyond the plain fare.
  bool get _showRideParts {
    final j = _rideJob;
    return j != null &&
        (j.tollFee > 0 ||
            j.otherFee > 0 ||
            j.waitingFee > 0 ||
            j.discount > 0 ||
            j.priorCancelFee > 0);
  }

  /// Under the amount to collect: what the platform keeps and what the
  /// driver really earns — "เก็บ ฿44 · หักค่าคอม 20% −฿7 · รายได้สุทธิ ฿37".
  /// The amount to collect above stays amount_due: nothing is taken off it.
  List<Widget> _earningsRows() {
    final earnings = _earnings;
    if (earnings == null) return const [];
    final net = earnings.driverNet;
    // At the driver's rate, on the fare without an advance booking fee; the
    // fee's split gets its own line (BE v1.6.26).
    final commission = earnings.rateCommission;
    final pct = commissionPercent(earnings.commissionRate);
    final feeLine = earnings.advanceFeeLine;
    return [
      const SizedBox(height: 12),
      if (commission != null && commission > 0) ...[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              pct == null ? 'หักค่าคอมมิชชัน' : 'หักค่าคอมมิชชัน $pct',
              style: AppTypography.body2.copyWith(
                color: context.palette.textSecondary,
              ),
            ),
            Text(
              '−${formatBaht(commission)}',
              style: AppTypography.body2.copyWith(
                color: AppColors.semanticErrorFgHigh,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      if (feeLine != null) ...[
        Text(
          feeLine,
          key: const ValueKey('payment-advance-fee'),
          style: AppTypography.body2.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
      ],
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'รายได้สุทธิของคุณ',
            style: AppTypography.heading6.copyWith(
              color: context.palette.textPrimary,
            ),
          ),
          Text(
            formatBaht(net),
            style: AppTypography.heading5.copyWith(
              color: AppColors.semanticSupportMintBgHigh,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    ];
  }

  double get _totalFare => _amounts.feeTotal;

  /// A ride or parcel whose amount_due is 0 (a promo covered it all) and no
  /// COD. Food pushes no amount; a prepaid food order is [_customerPaid].
  bool get _nothingToCollect =>
      _amountDue == 0 && (widget.codAmount ?? 0) <= 0;

  /// No fee left to collect (amount_due 0) — only COD, if any, in cash. A ฿0
  /// QR can't be minted (payment/intent refuses it).
  bool get _noFeeDue => _amountDue != null && _amountDue! <= 0;

  // ── QR collection (SCRUM-86) ───────────────────────────────────────────────
  static const _pollInterval = Duration(seconds: 3);
  Timer? _pollTimer;
  StreamSubscription? _wsSub;
  bool _loadingQr = false;
  bool _intentError = false;
  bool _submitting = false;
  String? _intentId;
  String? _qrCodeUrl;

  /// The live intent's amount (fare + waiting fee) once the QR is minted.
  double? _intentAmount;
  String _status = 'AWAITING_PAYMENT';
  String? _overrideReason;
  // Hidden for now (per product): the "ลูกค้าจ่ายแล้วแต่ระบบยังไม่ขึ้น?" manual
  // override entry point. Flip to true to re-expose it. The override logic
  // itself is intact — only the UI affordance is gated.
  final bool _showManualOverride = false;

  bool get _paid => _status == 'PAID';
  // Fee already settled before this screen (sender prepaid by QR, dev14) — no
  // collection to do, just confirm the delivery.
  bool get _alreadyPaid => (widget.paymentStatus ?? '').toUpperCase() == 'PAID';
  bool get _isMessenger => widget.service == ReviewService.messenger;

  /// A ride (not food, a parcel or COD): the bill is the two boxes of
  /// design 11A, "ลูกค้าจ่าย" and "รายได้ของคุณ".
  bool get _rideBill {
    final job = _rideJob;
    return job != null &&
        !job.isFood &&
        widget.service != ReviewService.food &&
        (widget.codAmount ?? 0) <= 0;
  }

  Widget _rideBillBoxes() => RideBillBoxes(
    job: _rideJob!,
    total: _totalFare,
    earnings: _earnings,
  );

  /// The order to call the customer of from here (at the drop-off, where it's
  /// most often needed): messenger by its order id, food/ride by the current
  /// job. Null when neither is known.
  (CallKind, String)? get _callTarget {
    if (_isMessenger) {
      final id = widget.orderId;
      return id == null || id.isEmpty ? null : (CallKind.messenger, id);
    }
    final job = ref.read(incomingJobControllerProvider).currentJob;
    if (job == null || job.jobId.isEmpty) return null;
    final isFood = job.isFood || widget.service == ReviewService.food;
    return (isFood ? CallKind.food : CallKind.ride, job.jobId);
  }

  /// Status is left to the backend: this screen sits on the PICKED_UP →
  /// COMPLETED edge, and both are callable.
  Widget _callButton((CallKind, String) target) => CallCustomerButton(
    kind: target.$1,
    jobId: target.$2,
    customerName: widget.title ?? widget.passengerName,
    builder: (context, onCall) => IconButton(
      icon: const Icon(Icons.phone_outlined, color: Colors.white),
      tooltip: 'โทรหาลูกค้า',
      onPressed: onCall,
    ),
  );
  double get _codAmount => _amounts.cod;

  /// Messenger context line: who to collect from + at which stage (dev14).
  String? get _collectContext {
    final who = switch (widget.payer?.toUpperCase()) {
      'RECIPIENT' => 'ผู้รับ',
      'SENDER' => 'ผู้ส่ง',
      _ => null,
    };
    final where = switch (widget.collectAt?.toUpperCase()) {
      'PICKUP' => 'จุดรับ',
      'DELIVERY' => 'จุดส่ง',
      _ => null,
    };
    if (who == null && where == null) return null;
    if (who != null && where != null) return 'เก็บจาก$who ที่$where';
    return 'เก็บจาก${who ?? where}';
  }

  // ── Toll / other costs the driver paid (BE #66) ────────────────────────────

  bool get _isFood =>
      widget.service == ReviewService.food ||
      (!_isMessenger &&
          (ref.read(incomingJobControllerProvider).currentJob?.isFood ??
              false));

  /// A ride takes a toll and another cost, a parcel another cost only, food
  /// neither — and only until the customer has paid.
  bool get _canAddCharges =>
      !_isFood && !_paid && !_alreadyPaid && !_customerPaid;

  /// The parcel's other cost and what it was, when it has one.
  (double, String?)? get _parcelOtherFee {
    if (!_isMessenger) return null;
    final order = ref.read(messengerControllerProvider).activeOrder;
    if (order == null || order.otherFee <= 0) return null;
    return (order.otherFee, order.otherFeeNote);
  }

  /// "ค่าทางด่วน +" / "อื่นๆ +", or the amount set ("ค่าทางด่วน ฿25") to
  /// change it. Null when no charge can be added.
  Widget? _chargeButtons() {
    if (!_canAddCharges) return null;
    final ride = _rideJob;
    final order = _isMessenger
        ? ref.read(messengerControllerProvider).activeOrder
        : null;
    final other = _isMessenger ? order?.otherFee ?? 0 : ride?.otherFee ?? 0;
    final busy = _savingCharge || _submitting;
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!_isMessenger)
          _buildAddButton(
            "ค่าทางด่วน",
            value: ride?.tollFee ?? 0,
            onTap: busy ? null : () => _editCharge(ExtraCharge.toll),
          ),
        _buildAddButton(
          "อื่นๆ",
          value: other,
          onTap: busy ? null : () => _editCharge(ExtraCharge.other),
        ),
        if (_savingCharge)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
      ],
    );
  }

  /// Ask for the charge, send it as the job's total, then take the new
  /// amount_due from the server. A QR showing was voided by the server, so a
  /// new one is asked for. Nothing is added up here.
  Future<void> _editCharge(ExtraCharge kind) async {
    final ride = _rideJob;
    final order = _isMessenger
        ? ref.read(messengerControllerProvider).activeOrder
        : null;
    final input = await showExtraChargeSheet(
      context,
      kind: kind,
      current: kind == ExtraCharge.toll
          ? ride?.tollFee ?? 0
          : (_isMessenger ? order?.otherFee : ride?.otherFee) ?? 0,
      currentNote: _isMessenger ? order?.otherFeeNote : ride?.otherFeeNote,
    );
    if (input == null || !mounted) return;
    setState(() => _savingCharge = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final api = ref.read(paymentApiServiceProvider);
      double? due;
      if (_isMessenger) {
        final json = await api.setParcelOtherFee(
          orderId: _orderId,
          fee: input.amount,
          note: input.note,
        );
        final updated = MessengerOrder.fromJson({
          ...json,
          if (json['driver_earnings'] == null && order?.driverEarnings != null)
            'driver_earnings': order!.driverEarnings!.toJson(),
        });
        ref.read(messengerControllerProvider.notifier).setActiveOrder(updated);
        due = updated.feeDue;
      } else {
        if (kind == ExtraCharge.toll) {
          await api.setRideToll(jobId: _orderId, toll: input.amount);
        } else {
          await api.setRideOtherFee(
            jobId: _orderId,
            fee: input.amount,
            note: input.note,
          );
        }
        due = (await ref
                .read(incomingJobControllerProvider.notifier)
                .refreshActiveJob())
            ?.amountDue;
      }
      if (!mounted) return;
      if (due == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('ตรวจยอดที่ต้องเก็บไม่สำเร็จ กรุณาลองใหม่อีกครั้ง'),
          ),
        );
        return;
      }
      setState(() {
        _freshAmountDue = due! < 0 ? 0 : due;
        _intentAmount = null;
      });
      if (_currentMethod == PaymentMethod.qr) await _requestNewQr();
      messenger.showSnackBar(const SnackBar(content: Text('บันทึกแล้ว')));
    } catch (e) {
      // The backend's reason as sent (e.g. "เพิ่มค่าใช้จ่ายได้ก่อนลูกค้า
      // ชำระเงินเท่านั้น" once paid).
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _savingCharge = false);
    }
  }

  String get _orderId =>
      widget.orderId ??
      ref.read(incomingJobControllerProvider).currentJob?.jobId ??
      '';

  @override
  void initState() {
    super.initState();
    // Resolve the method from the passed label OR the ride/food job (ride and
    // food push /payment without a methodLabel, so fall back to the job's).
    final job = ref.read(incomingJobControllerProvider).currentJob;
    final label = (widget.methodLabel ?? job?.paymentMethod ?? '')
        .toLowerCase();
    final isQr = label.contains('qr') || label.contains('promptpay');
    final isFood = job?.isFood ?? (widget.service == ReviewService.food);
    // Fee already prepaid (sender QR, dev14): nothing to collect — reflect PAID
    // so completion is ungated and skip the intent/poll entirely.
    // Same for a ride or food order the server says is paid (QR/card, or a
    // promo that made it ฿0 — paid as placed, BE v1.6.13).
    if (_alreadyPaid || _customerPaid) {
      _status = 'PAID';
      // The cash view says "ลูกค้าชำระแล้ว · ไม่ต้องเก็บเงินสด" (a parcel's
      // prepaid view is unchanged).
      if (_customerPaid) _currentMethod = PaymentMethod.cash;
      return;
    }
    // A ride a promo covered in full (amount_due 0, BE #198): nothing to
    // collect — no QR to mint, no cash to confirm, just finish the job.
    if (_nothingToCollect) {
      _currentMethod = PaymentMethod.cash;
      return;
    }
    // Food's payment-intent endpoint isn't defined yet (BE) — keep the static
    // QR for food; only ride/messenger fetch a live intent + poll.
    if (isQr && !isFood && !_noFeeDue) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startQrFlow());
    } else if (_noFeeDue) {
      // Fee ฿0 but COD to take at the door: cash, never a QR or an override.
      _currentMethod = PaymentMethod.cash;
    }
  }

  Future<void> _startQrFlow() async {
    if (_intentId != null) return; // already started
    setState(() {
      _loadingQr = true;
      _intentError = false;
    });
    Map<String, dynamic> intent = {};
    bool ok = false;
    try {
      final res = await ref
          .read(paymentApiServiceProvider)
          .createIntent(orderId: _orderId, messenger: _isMessenger);
      // BE returns a non-200 (e.g. 502) with a clear error when the gateway
      // can't mint the QR — we must NOT render a blank/placeholder QR then.
      if (res.isSuccessful && res.data is Map) {
        intent = Map<String, dynamic>.from(res.data as Map);
        ok = true;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('PaymentScreen.createIntent: $e');
    }
    if (!mounted) return;
    final status = intent['status']?.toString() ?? 'AWAITING_PAYMENT';
    final qr = intent['qr_code_url']?.toString();
    setState(() {
      _intentId = intent['intent_id']?.toString();
      _qrCodeUrl = qr;
      _intentAmount = (intent['amount'] as num?)?.toDouble();
      _status = status;
      // Error when the call failed OR it came back without a usable QR.
      _intentError = !ok || ((qr == null || qr.isEmpty) && status != 'PAID');
      _loadingQr = false;
    });
    if (_intentError || _paid) return;
    // Primary: payment_paid WS event. Fallback: poll.
    _wsSub = ref.read(socketServiceProvider).messages.listen((msg) {
      if (msg.type != 'payment_paid') return;
      final data = msg.data ?? msg.raw;
      final id = data['intent_id']?.toString();
      if ((id == null || id == _intentId) &&
          data['status']?.toString() == 'PAID') {
        _markPaid();
      }
    });
    _pollTimer = Timer.periodic(_pollInterval, (_) => _pollStatus());
  }

  Future<void> _pollStatus() async {
    final id = _intentId;
    if (id == null || _paid) return;
    try {
      final res = await ref.read(paymentApiServiceProvider).getIntent(id);
      final status = (res.data is Map) ? res.data['status']?.toString() : null;
      if (status == 'PAID') {
        _markPaid();
      } else if (status == 'VOIDED') {
        // The amount changed (waiting fee / toll) and the server voided this
        // QR — mint the new one straight away.
        if (mounted) await _requestNewQr();
      } else if (status == 'EXPIRED' || status == 'FAILED') {
        // QR expired/failed (10-min TTL) — stop polling and let the driver
        // request a fresh QR (or switch to cash). The order is NOT cancelled.
        _pollTimer?.cancel();
        if (mounted) setState(() => _status = status!);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('PaymentScreen.poll: $e');
    }
  }

  bool get _expired => _status == 'EXPIRED' || _status == 'FAILED';

  /// Request a fresh QR after the previous one expired (BE keeps the order).
  Future<void> _requestNewQr() async {
    _pollTimer?.cancel();
    _wsSub?.cancel();
    setState(() {
      _intentId = null;
      _qrCodeUrl = null;
      _intentAmount = null;
      _status = 'AWAITING_PAYMENT';
    });
    await _startQrFlow();
  }

  void _markPaid() {
    if (_paid || !mounted) return;
    _pollTimer?.cancel();
    _wsSub?.cancel();
    setState(() => _status = 'PAID');
    // Auto-finish once paid — the driver shouldn't have to tap a second time.
    // Briefly show the "ชำระเงินแล้ว ✓" state, then advance the flow itself.
    // Only for the collect-first gate (or a mid-trip collection); legacy
    // non-gated callers keep their manual confirm.
    if (widget.gateCompletion || widget.midTrip) {
      Future.delayed(const Duration(milliseconds: 900), () {
        if (!mounted || _status != 'PAID' || _submitting) return;
        _onConfirmPayment();
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _wsSub?.cancel();
    super.dispose();
  }

  /// The confirm gate applies only to the new collect-first flow
  /// ([gateCompletion]). There, a QR job may be confirmed only once PAID (or a
  /// manual override is filed); cash settles on confirm. Legacy/food (already
  /// completed by the caller) is never gated.
  bool get _canConfirm =>
      !widget.gateCompletion ||
      _currentMethod == PaymentMethod.cash ||
      _paid ||
      _overrideReason != null;

  /// Send the completion the collection was gating (SCRUM-86). Only when
  /// [PaymentScreen.gateCompletion] — otherwise the caller already completed.
  Future<bool> _completeJob() async {
    if (!widget.gateCompletion) return true;
    try {
      if (_isMessenger) {
        await getIt<MessengerRepository>().deliveredOrder(
          _orderId,
          paymentOverrideReason: _overrideReason,
        );
      } else {
        // The job_status COMPLETED frame this sends back is ours, not the
        // back office closing the ride.
        JobCancellations.instance.markOwnCompletion(_orderId);
        await getIt<JobLiveRepository>().updateJobStatus(_orderId, {
          'status': 'COMPLETED',
          if (_overrideReason != null)
            'payment_override_reason': _overrideReason,
        });
      }
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('PaymentScreen.complete: $e');
      if (!_isMessenger) JobCancellations.instance.clearOwnCompletion(_orderId);
      // Cancelled meanwhile (409 job_cancelled): leave, don't offer a retry.
      if (isJobCancelledError(e)) {
        JobCancellations.instance.report(JobCancelEvent(_orderId));
        return false;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('จบงานไม่สำเร็จ กรุณาลองใหม่')),
        );
      }
      return false;
    }
  }

  Future<void> _showOverrideDialog() async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: dctx.palette.surface,
        title: Text(
          'ลูกค้าจ่ายแล้วแต่ระบบยังไม่ขึ้น?',
          style: AppTypography.heading5.copyWith(
            color: dctx.palette.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ระบุเหตุผล (เช่น ลูกค้าโชว์สลิปแล้ว) — งานจะจบได้ทันที '
              'แต่ค่างานจะยังไม่เข้า จนกว่าฝ่ายการเงินจะตรวจสอบและอนุมัติ',
              style: AppTypography.caption4.copyWith(
                color: dctx.palette.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'เหตุผล'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dctx, ctrl.text.trim()),
            child: const Text('ยืนยัน'),
          ),
        ],
      ),
    );
    if (reason != null && reason.isNotEmpty && mounted) {
      setState(() => _overrideReason = reason);
    }
  }

  Future<void> _onConfirmPayment() async {
    if (_submitting || !_canConfirm) return;
    setState(() => _submitting = true);

    // Messenger cash needs an explicit collect-cash call (settlement); ride
    // cash settles via the complete-job call below.
    if (_currentMethod == PaymentMethod.cash &&
        _isMessenger &&
        _overrideReason == null) {
      try {
        final res = await ref
            .read(paymentApiServiceProvider)
            .collectCash(orderId: _orderId);
        if (!res.isSuccessful) throw Exception('collect-cash failed');
      } catch (e) {
        if (kDebugMode) debugPrint('PaymentScreen.collectCash: $e');
        if (mounted) {
          setState(() => _submitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ยืนยันเงินสดไม่สำเร็จ กรุณาลองใหม่')),
          );
        }
        return;
      }
    }

    // Mid-trip (messenger PICKUP): payment settled → hand back to the live
    // screen, which advances the stage. Don't complete the job or run the
    // terminal review/home flow.
    if (widget.midTrip) {
      if (mounted) Navigator.of(context).pop(true);
      return;
    }

    // Gate: complete the job only once payment is settled (or overridden).
    if (!await _completeJob()) {
      if (mounted) setState(() => _submitting = false);
      return;
    }
    if (!mounted) return;

    // A ride queued after this one (back-to-back) started as it completed:
    // go straight to its pickup. The driver stays busy on the backend, so no
    // reconnect / ONLINE refresh, and this customer's review is skipped.
    if (!_isMessenger && widget.gateCompletion) {
      final next = await ref
          .read(nextRideControllerProvider.notifier)
          .handOverAfterTrip();
      if (next != null) {
        ref.read(incomingJobControllerProvider.notifier).openStartedNextRide(next);
        return;
      }
      if (!mounted) return;
    }

    // Capture the review context BEFORE clearing the job state below.
    final job = ref.read(incomingJobControllerProvider).currentJob;
    final reviewId = job?.jobId ?? widget.orderId;
    final reviewService =
        widget.service ??
        ((job?.isFood ?? false) ? ReviewService.food : ReviewService.ride);
    final customerName =
        widget.title ?? job?.passengerName ?? widget.passengerName;

    // 1. Dismiss modal and clear current job state (IncomingJobController)
    ref.read(incomingJobControllerProvider.notifier).dismissModal();

    // 2. Explicitly disconnect socket to ensure a fresh session for the next job
    ref.read(socketServiceProvider).disconnect();

    // 3. Refresh online status on backend (Ensures status BUSY -> ONLINE)
    // setStatus(true, force: true) will automatically call connect() and start location updates
    ref.read(onlineStatusProvider.notifier).setStatus(true, force: true);

    if (!mounted) return;

    // 4. Ask the driver to rate the customer, then home. With no job id to
    // attach the review to, go straight home. ('/' matches no route and only
    // looks right because errorBuilder renders HomeScreen.)
    if (reviewId != null && reviewId.isNotEmpty) {
      context.go(
        '/review-customer',
        extra: {
          'jobId': reviewId,
          'service': reviewService,
          'customerName': customerName,
        },
      );
    } else {
      context.go(AppRoutes.homeNamedPage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobState = ref.watch(incomingJobControllerProvider);
    final job = jobState.currentJob;
    final paymentMethodStr = widget.methodLabel ?? job?.paymentMethod ?? 'cash';

    _currentMethod ??=
        (paymentMethodStr.toLowerCase().contains('qr') ||
            paymentMethodStr.toLowerCase().contains('promptpay'))
        ? PaymentMethod.qr
        : PaymentMethod.cash;

    return Scaffold(
      backgroundColor: AppColors.foundationGreen900,
      // Dark green background from mockup
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text(
          "รายการชำระเงินของ ${widget.title ?? job?.passengerName ?? widget.passengerName}",
          style: AppTypography.heading6.copyWith(color: Colors.white),
        ),
        centerTitle: true,
        actions: [if (_callTarget case final target?) _callButton(target)],
      ),
      body: Column(
        children: [
          // Top price header: only as tall as its lines, so the sheet below
          // (QR, buttons) gets the rest of the screen.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatBahtNumber(_totalFare),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 56,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _amounts.cashTotal <= 0
                        // Nothing to collect: paid by QR/card, or a promo
                        // covered it all (BE #199).
                        ? (_customerPaid
                              ? "ลูกค้าชำระแล้ว · ไม่ต้องเก็บเงินสด"
                              : "ไม่ต้องเก็บเงินสด (ใช้ส่วนลดเต็มจำนวน)")
                        : _currentMethod == PaymentMethod.cash
                        ? "เก็บเงินสด"
                        : "สแกนจ่าย",
                    style: AppTypography.heading6.copyWith(color: Colors.white),
                  ),

                  // Tell the driver who to collect from and at which stage
                  // (messenger PICKUP/DELIVERY) — dev14.
                  if (_collectContext != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _collectContext!,
                        style: AppTypography.body2.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Bottom Sheet Content
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: context.palette.sheet, // themeable panel
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: _currentMethod == PaymentMethod.cash
                  ? _buildCashContent()
                  : _buildQRContent(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCashContent() {
    // The bill scrolls (a toll, another cost and the earnings can make it
    // long on a small phone); the slide stays pinned above the nav bar.
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _cashBill(),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            8,
            24,
            16 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          // Confirm Button — cash settles on confirm.
          // Nothing to collect: finishing the job is all that's left.
          // A slide, not a tap: harder to confirm cash by accident.
          child: SlideToConfirm(
            label: _amounts.cashTotal <= 0
                ? 'เลื่อนเพื่อจบงาน'
                : 'เลื่อนเมื่อรับเงินสดแล้ว',
            color: AppColors.foundationGreen700,
            enabled: _canConfirm,
            loading: _submitting,
            onConfirmed: _onConfirmPayment,
          ),
        ),
      ],
    );
  }

  List<Widget> _cashBill() {
    return [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.palette.border,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 24),

          if (_chargeButtons() case final buttons?) ...[
            buttons,
            const SizedBox(height: 24),
          ],

          if (_rideBill)
            _rideBillBoxes()
          else ...[
          // Breakdown
          // The parts of amount_due as the server gave them (BE #199):
          // fare + toll + waiting − discount = เก็บเงินลูกค้า.
          if (_showRideParts) ...[
            _buildBreakdownRow("ค่าโดยสาร", _rideJob!.netIncome),
            if (_rideJob!.tollFee > 0) ...[
              const SizedBox(height: 16),
              _buildBreakdownRow("ค่าทางด่วน", _rideJob!.tollFee),
            ],
            if (_rideJob!.otherFee > 0) ...[
              const SizedBox(height: 16),
              _buildBreakdownRow(
                extraChargeLabel(
                  ExtraCharge.other,
                  note: _rideJob!.otherFeeNote,
                ),
                _rideJob!.otherFee,
              ),
            ],
            if (_rideJob!.waitingFee > 0) ...[
              const SizedBox(height: 16),
              _buildBreakdownRow("ค่ารอ", _rideJob!.waitingFee),
            ],
            // Inside amount_due; the company's money, collected on its behalf.
            if (_rideJob!.priorCancelFee > 0) ...[
              const SizedBox(height: 16),
              _buildBreakdownRow(
                "ค่ายกเลิกครั้งก่อนของลูกค้า\n(เก็บแทนบริษัท)",
                _rideJob!.priorCancelFee,
              ),
            ],
            if (_rideJob!.discount > 0) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "ส่วนลด (บริษัทออกให้)",
                    style: AppTypography.body1.copyWith(
                      color: AppColors.semanticSupportMintBgHigh,
                    ),
                  ),
                  Text(
                    "−${formatBahtNumber(_rideJob!.discount)}",
                    style: AppTypography.body1.copyWith(
                      color: AppColors.semanticSupportMintBgHigh,
                    ),
                  ),
                ],
              ),
            ],
          ] else if (_parcelOtherFee case final other? when _baseFare > 0) ...[
            // amount_due holds the parcel's other cost: show it as its own
            // line under the delivery fee.
            _buildBreakdownRow("ค่าส่ง", _baseFare - other.$1),
            const SizedBox(height: 16),
            _buildBreakdownRow(
              extraChargeLabel(ExtraCharge.other, note: other.$2),
              other.$1,
            ),
          ] else
            _buildBreakdownRow(
              _isMessenger ? "ค่าส่ง" : "ค่าโดยสาร",
              _baseFare,
            ),
          const SizedBox(height: 16),
          // COD goods value (dev14): a SEPARATE debt from the delivery fee —
          // its own line, never folded into the fee total above.
          if (_codAmount > 0) ...[
            _buildBreakdownRow("ค่าสินค้า (เก็บปลายทาง)", _codAmount),
            const SizedBox(height: 16),
          ],

          Divider(color: context.palette.border, height: 40),

          // Total
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    _isMessenger ? "ทั้งหมด" : "เก็บเงินลูกค้า",
                    style: AppTypography.heading5.copyWith(
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      "เงินสด",
                      style: AppTypography.caption4.copyWith(
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                formatBaht(_totalFare),
                style: AppTypography.heading5.copyWith(
                  color: context.palette.textPrimary,
                ),
              ),
            ],
          ),
          // When there is COD, the driver physically collects fee + goods value —
          // show the combined cash figure without conflating the two line items.
          if (_codAmount > 0) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "รวมเก็บเงินสด",
                  style: AppTypography.body2.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
                Text(
                  formatBaht(_amounts.cashTotal),
                  style: AppTypography.body2.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
              ],
            ),
          ],

          ..._earningsRows(),
          ],
    ];
  }

  Widget _buildQRContent() {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    // The QR and the earnings scroll; the confirm button and the cash
    // fallback stay pinned above the nav bar, so on a short screen they're
    // never half under it.
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              children: [
                // Drag handle
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.palette.border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 16),
                // Toll / other cost first: the QR is minted for amount_due.
                if (_chargeButtons() case final buttons?) ...[
                  Align(alignment: Alignment.centerLeft, child: buttons),
                  const SizedBox(height: 12),
                ],

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F3B66), // QR Banner Blue
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.qr_code_scanner,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "ชำระผ่าน QR พร้อมเพย์",
                        style: AppTypography.heading6.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Live Omise QR (SCRUM-86) — fetched from the payment intent.
                Container(
                  width: 200,
                  height: 200,
                  color: Colors.white,
                  alignment: Alignment.center,
                  child: _loadingQr
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : _intentError
                      ? const Icon(
                          Icons.error_outline,
                          size: 72,
                          color: Colors.black38,
                        )
                      : _expired
                      ? const Icon(
                          Icons.timer_off_outlined,
                          size: 72,
                          color: Colors.black38,
                        )
                      : QrImage(source: _qrCodeUrl ?? ''),
                ),

                const SizedBox(height: 20),
                if (_paid)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: AppColors.semanticSuccessBorderHigh,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "ชำระเงินแล้ว",
                        style: AppTypography.body1.copyWith(
                          color: AppColors.semanticSuccessBorderHigh,
                        ),
                      ),
                    ],
                  )
                else if (_intentError) ...[
                  Text(
                    "สร้าง QR ไม่สำเร็จ",
                    textAlign: TextAlign.center,
                    style: AppTypography.body1.copyWith(
                      color: AppColors.semanticErrorBgHigh,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _requestNewQr,
                    child: Text(
                      "ลองใหม่",
                      style: AppTypography.body1.copyWith(
                        color: AppColors.foundationOrange500,
                        fontWeight: FontWeight.bold,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ] else if (_expired) ...[
                  Text(
                    "QR หมดอายุแล้ว",
                    style: AppTypography.body1.copyWith(
                      color: AppColors.semanticErrorBgHigh,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _requestNewQr,
                    child: Text(
                      "ขอ QR ใหม่",
                      style: AppTypography.body1.copyWith(
                        color: Colors.blueAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "รอลูกค้าสแกนชำระเงิน…",
                        style: AppTypography.body2.copyWith(
                          color: context.palette.textSecondary,
                        ),
                      ),
                    ],
                  ),

                if (_rideBill) ...[
                  const SizedBox(height: 16),
                  _rideBillBoxes(),
                ] else
                  ..._earningsRows(),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(24, 8, 24, 8 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Gate: only enabled once PAID (or a manual override filed).
              _buildConfirmButton(
                label: !widget.gateCompletion
                    ? 'ยืนยันการชำระเงิน'
                    : (_paid || _overrideReason != null
                          ? 'ยืนยันจบงาน'
                          : 'รอชำระเงิน'),
              ),
              const SizedBox(height: 12),
              // Manual-override entry point — hidden for now (product).
              if (_showManualOverride && widget.gateCompletion && !_paid)
                TextButton(
                  onPressed: _showOverrideDialog,
                  child: Text(
                    _overrideReason != null
                        ? 'บันทึกเหตุผลแล้ว — ค่างานจะรอฝ่ายการเงินตรวจสอบ'
                        : 'ลูกค้าจ่ายแล้วแต่ระบบยังไม่ขึ้น?',
                    textAlign: TextAlign.center,
                    style: AppTypography.body2.copyWith(
                      color: Colors.blueAccent,
                    ),
                  ),
                ),
              // Clear, tappable fallback when the QR can't be scanned.
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _currentMethod = PaymentMethod.cash),
                  icon: const Icon(Icons.payments_outlined, size: 20),
                  label: const Text('QR ใช้ไม่ได้? เปลี่ยนไปรับเงินสดแทน'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.palette.textPrimary,
                    side: BorderSide(color: context.palette.border),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Shared confirm CTA — disabled (dimmed) until [_canConfirm], shows a spinner
  /// while submitting.
  Widget _buildConfirmButton({String label = 'ยืนยันการชำระเงิน'}) {
    final enabled = _canConfirm && !_submitting;
    return GestureDetector(
      onTap: enabled ? _onConfirmPayment : null,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          color: enabled
              ? AppColors.foundationGreen700
              : AppColors.foundationGreen700.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(28),
        ),
        alignment: Alignment.center,
        child: _submitting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: AppTypography.heading5.copyWith(color: Colors.white),
              ),
      ),
    );
  }

  Widget _buildAddButton(
    String text, {
    double value = 0,
    VoidCallback? onTap,
  }) {
    final set = value > 0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.transparent,
            border: Border.all(
              color: set
                  ? AppColors.semanticSupportMintBgHigh
                  : context.palette.border,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                set ? '$text ${formatBaht(value)}' : text,
                style: AppTypography.body2.copyWith(
                  color: onTap == null
                      ? context.palette.textSecondary
                      : context.palette.textPrimary,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                set ? Icons.edit_outlined : Icons.add,
                color: context.palette.textPrimary,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(String title, double value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: AppTypography.body1.copyWith(
            color: context.palette.textPrimary,
          ),
        ),
        Text(
          formatBahtNumber(value),
          style: AppTypography.body1.copyWith(
            color: context.palette.textPrimary,
          ),
        ),
      ],
    );
  }
}
