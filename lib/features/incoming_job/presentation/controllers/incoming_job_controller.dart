import 'package:massdrive/features/income/domain/models/cash_job_gate.dart';
import 'package:massdrive/features/income/presentation/controllers/wallet_controller.dart';
import 'package:massdrive/features/income/presentation/widgets/credit_notice_dialog.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/services/push_notification_service.dart';
import 'package:massdrive/core/services/socket_service.dart';
import 'package:massdrive/features/incoming_job/data/sources/food_delivery_api_service.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';
import 'package:massdrive/features/incoming_job/presentation/states/incoming_job_state.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/router/app_routes.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/features/incoming_job/domain/accept_outcome.dart';
import 'package:massdrive/features/job_live/domain/repositories/job_live_repository.dart';
import 'package:massdrive/features/food_live/domain/food_order.dart';
import 'package:flutter/material.dart';
import 'package:massdrive/features/job_live/domain/services/active_job_resolver.dart';
import 'package:massdrive/features/next_ride/domain/next_ride.dart';
import 'package:massdrive/features/next_ride/presentation/next_ride_controller.dart';

part 'incoming_job_controller.g.dart';

@Riverpod(keepAlive: true)
class IncomingJobController extends _$IncomingJobController {
  StreamSubscription? _socketSubscription;

  @override
  IncomingJobState build() {
    final socket = ref.watch(socketServiceProvider);

    _socketSubscription?.cancel();
    _socketSubscription = socket.messages.listen((msg) {
      if (kDebugMode) {
        debugPrint('IncomingJobController Received Message: type=${msg.type}');
      }

      if (msg.type == 'job_offer' ||
          msg.type == 'scheduled_job_offer' ||
          msg.type == nextOfferFrameType) {
        // A ride booked for later (BE v1.6.26) comes as scheduled_job_offer
        // with the same {job} body and is accepted the same way; a
        // back-to-back ride as job_offer_next.
        if (kDebugMode) debugPrint('IncomingJobController: 📥 RECEIVED ${msg.type} message');
        _handleJobOffer(msg.type, msg.raw, msg.data);
      } else if (msg.type == jobQueuedFrameType) {
        ref
            .read(nextRideControllerProvider.notifier)
            .onQueued(msg.raw, msg.data);
      } else if (msg.type == jobUnqueuedFrameType) {
        ref
            .read(nextRideControllerProvider.notifier)
            .onUnqueued(msg.raw, msg.data);
      } else if (msg.type == 'food_delivery_offer') {
        if (kDebugMode) {
          debugPrint(
            'IncomingJobController: 🍔 RECEIVED food_delivery_offer message',
          );
        }
        _handleFoodDeliveryOffer(msg.raw, msg.data);
      } else if (msg.type == 'job_accepted') {
        // Notification that the job is confirmed to us
        try {
          final jobData =
              msg.raw['job'] ?? msg.data?['job'] ?? msg.data ?? msg.raw;
          if (jobData is Map<String, dynamic>) {
            final job = IncomingJobModel.fromJson(jobData);
            if (isNextRideStart(
              acceptedJobId: job.jobId,
              queued: ref
                  .read(nextRideControllerProvider.notifier)
                  .isQueued(job.jobId),
              collecting: AppRouter.currentPath == '/payment',
              currentJobId: state.currentJob?.jobId,
            )) {
              // The ride queued after this trip started as it completed.
              _onQueuedRideStarted(job);
              return;
            }
            state = state.copyWith(currentJob: job);
            if (kDebugMode) {
              debugPrint(
                'IncomingJobController: Job officially accepted: ${job.jobId}',
              );
            }
          }
        } catch (e) {
          if (kDebugMode) debugPrint('IncomingJobController Parse Error (job_accepted): $e');
        }
      } else if (msg.type == 'driver_assigned') {
        // The back office gave this driver a food order (BE v1.6.26): open
        // it as if they had accepted it.
        if (foodFrameOf(msg.type, msg.raw, msg.data) case final f?) {
          unawaited(openAssignedFoodOrder(f.orderId, frameOrder: f.order));
        }
      } else if (jobCancelFromSocket(msg.type, msg.raw, msg.data)
          case final cancel?) {
        // The app-root JobCancelListener closes the job screen and tells the
        // driver who cancelled (BE #191).
        if (kDebugMode) debugPrint('IncomingJobController: cancelled ${cancel.jobId}');
        JobCancellations.instance.report(cancel);
      }
    });

    ref.onDispose(() {
      _socketSubscription?.cancel();
      _handOverTimer?.cancel();
    });

    return const IncomingJobState();
  }

  /// Handle ride job_offer event
  void _handleJobOffer(
    String type,
    Map<String, dynamic> raw,
    Map<String, dynamic>? data,
  ) {
    try {
      final jobData = offerJobJson(raw, data);
      if (kDebugMode) debugPrint('IncomingJobController: Job Data extracted: $jobData');

      if (offerPresentationOf(type, jobData) ==
          OfferPresentation.nextRideCard) {
        // A back-to-back ride, offered over the current trip: the compact
        // card on the live screen (which rings), never the full offer screen.
        ref.read(nextRideControllerProvider.notifier).receiveOffer(jobData);
        return;
      }
      if (jobData is Map<String, dynamic> && jobData.containsKey('id')) {
        final job = IncomingJobModel.fromJson(jobData);
        if (kDebugMode) {
          debugPrint(
            'IncomingJobController: ✅ Ride Job parsed. ID=${job.jobId}',
          );
        }

        receiveJob(job);
        // Ring the loud alert locally — the offer arrived over the WebSocket,
        // which carries no sound of its own. De-duped against any FCM push.
        PushNotificationService.instance.alertJobOffer(key: job.jobId);
        AppRouter.router.go(AppRoutes.incomingJobNamedPage);
      } else {
        if (kDebugMode) {
          debugPrint(
            'IncomingJobController: ⚠️ job_offer data invalid. Data: $jobData',
          );
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('IncomingJobController: ❌ Parse Error (job_offer): $e');
    }
  }

  /// Handle food_delivery_offer event
  void _handleFoodDeliveryOffer(
    Map<String, dynamic> raw,
    Map<String, dynamic>? data,
  ) {
    try {
      final jobData = raw['order'] ?? data?['order'] ?? data ?? raw;
      if (kDebugMode) {
        debugPrint(
          'IncomingJobController: Food Order Data extracted: $jobData',
        );
      }

      if (jobData is Map<String, dynamic> && jobData.containsKey('id')) {
        // The offer names its stops after the restaurant and the delivery
        // point (restaurant_lat, delivery_lat, …), not a ride's.
        final job = IncomingJobModel.fromJson(foodOrderAsJobJson(jobData));
        if (kDebugMode) {
          debugPrint(
            'IncomingJobController: 🍔 Food Job parsed. ID=${job.jobId}, '
            'restaurant=${job.restaurantName}, items=${job.orderItems.length}',
          );
        }

        receiveJob(job);
        // Ring the loud alert locally — the offer arrived over the WebSocket,
        // which carries no sound of its own. De-duped against any FCM push.
        PushNotificationService.instance.alertJobOffer(key: job.jobId);
        AppRouter.router.go(AppRoutes.incomingJobNamedPage);
      } else {
        if (kDebugMode) {
          debugPrint(
            'IncomingJobController: ⚠️ food_delivery_offer data invalid. Data: $jobData',
          );
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'IncomingJobController: ❌ Parse Error (food_delivery_offer): $e',
        );
      }
    }
  }

  /// The queued next ride's `job_accepted` (BE: sent as the trip before it
  /// completes). On the collect screen the trip is still being completed
  /// there: it opens the ride once its COMPLETED goes through
  /// ([PaymentScreen] → [NextRideController.handOverAfterTrip]). Anywhere
  /// else (the back office closed the trip, the app was away) it opens now.
  void _onQueuedRideStarted(IncomingJobModel job) {
    final next = ref.read(nextRideControllerProvider.notifier);
    next.onQueuedRideStarted(job);
    if (AppRouter.currentPath != '/payment') {
      if (next.takeStarted() case final started?) openStartedNextRide(started);
      return;
    }
    // Should the collect screen go without taking it (its COMPLETED failed,
    // the trip was closed under it), open it once the driver is off it.
    _handOverTimer?.cancel();
    var ticks = 0;
    _handOverTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (ref.read(nextRideControllerProvider).started?.jobId != job.jobId ||
          ++ticks > 60) {
        t.cancel();
        return;
      }
      if (AppRouter.currentPath == '/payment') return;
      t.cancel();
      if (next.takeStarted() case final started?) openStartedNextRide(started);
    });
  }

  Timer? _handOverTimer;

  /// Open the queued ride that started in place of the trip just completed:
  /// straight to the live screen, heading to its pickup. The trip's customer
  /// review is skipped — the next passenger is waiting.
  void openStartedNextRide(IncomingJobModel job) {
    _handOverTimer?.cancel();
    PushNotificationService.instance.cancelJobAlerts();
    state = state.copyWith(currentJob: job, isModalVisible: false);
    AppRouter.router.go('/job-live', extra: 'ACCEPTED');
    _toast('เริ่มงานถัดไปแล้ว · ไปรับที่ ${job.pickupAddress}');
  }

  void receiveJob(IncomingJobModel job) {
    state = state.copyWith(currentJob: job, isModalVisible: true);
  }

  void resumeJob(IncomingJobModel job) {
    JobCancellations.instance.onTaken(job.jobId);
    state = state.copyWith(currentJob: job, isModalVisible: false);
  }

  /// Fresh copy of the job the driver is on from GET /api/driver/jobs/active
  /// (driver_earnings, amount_due and its parts change during the trip —
  /// never keep the offer's). Null when there's no active job or it failed.
  Future<IncomingJobModel?> refreshActiveJob() async {
    final current = state.currentJob;
    try {
      final detail = await getIt<JobLiveRepository>().getActiveJob();
      final json = extractJobJson(detail);
      if (json == null) return null;
      final fresh = IncomingJobModel.fromJson(json);
      if (current == null || current.jobId == fresh.jobId) {
        state = state.copyWith(currentJob: fresh);
      }
      return fresh;
    } catch (e) {
      if (kDebugMode) debugPrint('IncomingJobController: refresh failed $e');
      return null;
    }
  }

  /// Accept a ride job via WebSocket
  /// Accept the ride on offer via POST /api/driver/jobs/:id/accept (BE #198)
  /// and open the live screen only once the backend says it's ours.
  ///
  /// - 200 → accepted (a repeat by this driver is also 200).
  /// - 409 `job_taken` → someone else got it: close the offer, "มีคนรับงานนี้
  ///   ไปแล้ว" — never "งานถูกยกเลิก".
  /// - Anything else / timeout → ask GET /api/driver/jobs/active whether we hold
  ///   it after all; if not, the driver can try again.
  Future<AcceptOutcome> acceptJob() =>
      _inFlightAccept ??= _acceptJob().whenComplete(
        () => _inFlightAccept = null,
      );

  /// The accept being sent, so a second tap (or auto-accept racing a tap)
  /// waits for the same answer instead of sending another request.
  Future<AcceptOutcome>? _inFlightAccept;

  Future<AcceptOutcome> _acceptJob() async {
    // Stop the ~10s job-alert notification sound the moment the driver acts.
    PushNotificationService.instance.cancelJobAlerts();
    final job = state.currentJob;
    if (job == null) {
      state = state.copyWith(isModalVisible: false);
      return AcceptOutcome.failed;
    }

    final repo = getIt<JobLiveRepository>();
    var outcome = AcceptOutcome.failed;
    Object? error;
    try {
      await repo.acceptJob(job.jobId);
      outcome = AcceptOutcome.accepted;
    } catch (e) {
      error = e;
      if (isJobTakenError(e)) {
        outcome = AcceptOutcome.taken;
      } else if (isCashJobBlockedError(e)) {
        outcome = AcceptOutcome.cashBlocked;
      } else if (isOfferGoneError(e)) {
        // 403 "this job was not offered to you" (or another 409): no retry.
        outcome = AcceptOutcome.unavailable;
      } else {
        // Timeout / network error: GET /api/driver/jobs/active decides.
        final held = await refreshActiveJob();
        if (held?.jobId == job.jobId) outcome = AcceptOutcome.accepted;
      }
      if (kDebugMode) debugPrint('IncomingJobController: accept $outcome ($e)');
    }

    switch (outcome) {
      case AcceptOutcome.accepted:
        _sendLocationUpdate();
        state = state.copyWith(isModalVisible: false);
        final isFood = job.serviceType.toLowerCase().contains('food');
        AppRouter.router.go(isFood ? AppRoutes.foodLiveNamedPage : '/job-live');
      case AcceptOutcome.taken:
      case AcceptOutcome.unavailable:
        dismissModal();
        _toast(acceptFailureMessage(outcome, error));
      case AcceptOutcome.cashBlocked:
        dismissModal();
        _showCashBlocked();
      case AcceptOutcome.failed:
        _toast(acceptFailureMessage(outcome, error));
    }
    return outcome;
  }

  /// Cash job refused for the cash-job limit: refresh the gate (home card)
  /// and explain, with "เติมเครดิต".
  Future<void> _showCashBlocked() async {
    final gate = await ref
        .read(walletControllerProvider.notifier)
        .fetchPayoutSummary();
    final ctx = AppRouter.rootContext;
    if (ctx == null || !ctx.mounted) return;
    await showCashJobBlockedDialog(ctx, gate);
  }

  void _toast(String message) {
    final ctx = AppRouter.rootContext;
    if (ctx == null || !ctx.mounted) return;
    ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Accept the food order on offer via POST /api/food/driver/orders/:id/
  /// accept (BE v1.6.26):
  ///
  /// - 200 → ours (a repeat or double tap by this driver is 200 too).
  /// - 409 → taken by another driver, or "this order is no longer available"
  ///   (cancelled as they accepted): close the offer, show the message.
  /// - 403 → the cash-job limit (close, "เติมเครดิต") or "not offered to you"
  ///   (close, show the message).
  /// - Anything else / timeout → ask GET .../orders/active whether we hold it
  ///   after all; if not, the driver can try again.
  Future<AcceptOutcome> acceptFoodJob() =>
      _inFlightAccept ??= _acceptFoodJob().whenComplete(
        () => _inFlightAccept = null,
      );

  Future<AcceptOutcome> _acceptFoodJob() async {
    PushNotificationService.instance.cancelJobAlerts();
    final job = state.currentJob;
    if (job == null) return AcceptOutcome.failed;

    Object? error;
    var outcome = AcceptOutcome.failed;
    try {
      await getIt<FoodDeliveryApiService>().acceptOrder(job.jobId);
      outcome = AcceptOutcome.accepted;
    } catch (e) {
      error = e;
      if (kDebugMode) debugPrint('IncomingJobController: food accept failed: $e');
      outcome = foodAcceptOutcomeOf(e);
      if (outcome == AcceptOutcome.failed) {
        final held = await _activeFoodOrder(job.jobId);
        if (held != null) {
          outcome = AcceptOutcome.accepted;
        }
      }
    }

    switch (outcome) {
      case AcceptOutcome.accepted:
        _sendLocationUpdate();
        state = state.copyWith(isModalVisible: false);
        JobCancellations.instance.onTaken(job.jobId);
        // The offer carries no customer and no status: take the order as the
        // backend now holds it (restaurant still preparing, or ready).
        final held = await _activeFoodOrder(job.jobId);
        if (held != null) {
          resumeJob(IncomingJobModel.fromJson(held.json));
        }
        AppRouter.router.go(AppRoutes.foodLiveNamedPage, extra: held?.status);
      case AcceptOutcome.taken:
      case AcceptOutcome.unavailable:
        dismissModal();
        AppRouter.router.go(AppRoutes.homeNamedPage);
        _toast(acceptFailureMessage(outcome, error));
      case AcceptOutcome.cashBlocked:
        dismissModal();
        _showCashBlocked();
      case AcceptOutcome.failed:
        _toast(acceptFailureMessage(outcome, error));
    }
    return outcome;
  }

  /// [orderId] as the backend has this driver on it, or null (they aren't,
  /// or offline).
  Future<({Map<String, dynamic> json, String? status})?> _activeFoodOrder(
    String orderId,
  ) async {
    try {
      return activeFoodOrderFrom(
        await getIt<JobLiveRepository>().getActiveFoodOrder(),
        orderId: orderId,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('IncomingJobController: food active failed: $e');
      return null;
    }
  }

  /// `driver_assigned` (BE v1.6.26): the back office assigned [orderId] to
  /// this driver. Opens the live screen as after an accept — with the order
  /// from GET .../orders/active (the frame's copy has no restaurant), or the
  /// frame's own when that read fails. A repeat for the order already open
  /// is ignored.
  Future<void> openAssignedFoodOrder(
    String orderId, {
    Map<String, dynamic>? frameOrder,
  }) async {
    final path = AppRouter.router.routerDelegate.currentConfiguration.uri.path;
    if (state.currentJob?.jobId == orderId &&
        path == AppRoutes.foodLiveNamedPage) {
      return;
    }
    PushNotificationService.instance.cancelJobAlerts();
    final held = await _activeFoodOrder(orderId);
    final json = held != null
        ? held.json
        : (frameOrder != null ? foodOrderAsJobJson(frameOrder) : null);
    if (json == null) return;
    try {
      resumeJob(IncomingJobModel.fromJson(json));
    } catch (e) {
      if (kDebugMode) debugPrint('IncomingJobController: driver_assigned parse: $e');
      return;
    }
    AppRouter.router.go(
      AppRoutes.foodLiveNamedPage,
      extra: held?.status ?? frameOrder?['status']?.toString(),
    );
  }

  /// A tapped `driver_assigned` / `order_ready` push about [orderId]: opens
  /// its live screen if GET .../orders/active has the driver on it, else
  /// goes home. Another job or offer on screen is left alone, and so is this
  /// order's own screen when the backend can't be asked.
  Future<void> openFoodOrderFromPush(String orderId) async {
    PushNotificationService.instance.cancelJobAlerts();
    Object? body;
    var asked = true;
    try {
      body = await getIt<JobLiveRepository>().getActiveFoodOrder();
    } catch (e) {
      asked = false;
      if (kDebugMode) debugPrint('IncomingJobController: food push: $e');
    }
    final held = activeFoodOrderFrom(body, orderId: orderId);
    if (held != null) {
      try {
        resumeJob(IncomingJobModel.fromJson(held.json));
        AppRouter.router.go(AppRoutes.foodLiveNamedPage, extra: held.status);
        return;
      } catch (e) {
        if (kDebugMode) debugPrint('IncomingJobController: food push: $e');
      }
    }
    if (AppRouter.isOnJobOrOffer) {
      if (asked &&
          state.currentJob?.jobId == orderId &&
          foodHoldOf(body, orderId).hold == FoodHold.gone &&
          !JobCancellations.instance.isDriverEnding(orderId)) {
        JobCancellations.instance.report(
          JobCancelEvent(
            orderId,
            title: foodNotYoursTitle,
            message: foodNotYoursMessage,
          ),
        );
      }
      return;
    }
    AppRouter.router.go(AppRoutes.homeNamedPage);
  }

  void declineJob() {
    PushNotificationService.instance.cancelJobAlerts();
    final job = state.currentJob;
    if (job != null) {
      ref.read(socketServiceProvider).rejectJob(job.jobId);
      _sendLocationUpdate();
    }
    state = state.copyWith(isModalVisible: false, currentJob: null);
    // '/' matches no route: it lands in the router's error state, which only
    // *looks* right because errorBuilder renders HomeScreen.
    AppRouter.router.go(AppRoutes.homeNamedPage);
  }

  /// Decline a food delivery offer via REST. Food orders live in a separate
  /// backend service with their own reject endpoint (POST .../orders/:id/reject
  /// to release the offer lock) — the WS `reject_job` used by [declineJob] only
  /// touches the ride dispatcher, so a food decline must go through here.
  Future<void> declineFoodJob() async {
    PushNotificationService.instance.cancelJobAlerts();
    final job = state.currentJob;
    state = state.copyWith(isModalVisible: false, currentJob: null);
    if (job != null) {
      try {
        await getIt<FoodDeliveryApiService>().rejectOrder(job.jobId);
      } catch (e) {
        // Best-effort: the offer still disappears client-side and the server
        // lock expires on its own; don't strand the driver on a failure.
        if (kDebugMode) {
          debugPrint('IncomingJobController: ❌ Failed to reject food job: $e');
        }
      }
    }
    AppRouter.router.go(AppRoutes.homeNamedPage);
  }

  void dismissModal() {
    state = state.copyWith(isModalVisible: false, currentJob: null);
    _sendLocationUpdate();
  }

  Future<void> _sendLocationUpdate() async {
    try {
      final socketService = ref.read(socketServiceProvider);
      if (socketService.isConnected) {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );
        socketService.sendLocationUpdate(position.latitude, position.longitude);
        if (kDebugMode) {
          debugPrint(
            'IncomingJobController: Sent location_update after job flow',
          );
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('IncomingJobController: Error sending location update: $e');
    }
  }
}
