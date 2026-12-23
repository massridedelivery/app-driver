import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:massdrive/features/referral/domain/driver_referral.dart';
import 'package:massdrive/features/advance_booking/data/advance_reminder_scheduler.dart';
import 'package:massdrive/features/advance_booking/domain/advance_pushes.dart';
import 'package:massdrive/features/call/data/call_pushes.dart';
import 'package:massdrive/features/call/data/callkit_system_ui.dart';
import 'package:massdrive/features/call/domain/call_kind.dart';
import 'package:massdrive/features/call/domain/call_models.dart';
import 'package:massdrive/features/incoming_job/presentation/controllers/incoming_job_controller.dart';
import 'package:massdrive/features/income/domain/models/topup.dart';
import 'package:massdrive/features/food_live/domain/food_push.dart';
import 'package:massdrive/features/messenger/presentation/controllers/messenger_controller.dart';
import 'package:massdrive/features/chat/domain/chat_push_target.dart';
import 'package:massdrive/core/auth/session_notifier.dart';
import 'package:massdrive/features/inbox/domain/campaign_push.dart';
import 'package:massdrive/features/chat/domain/entities/chat_vertical.dart';
import 'package:massdrive/features/chat/presentation/screens/chat_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get_storage/get_storage.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/services/fcm_debug_log.dart';
import 'package:massdrive/features/income/domain/models/payout.dart';
import 'package:massdrive/router/app_routes.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/features/messenger/domain/messenger_status_override.dart';
import 'package:massdrive/features/document_registration/domain/document_expiry.dart';
import 'package:massdrive/features/profile/domain/profile_updates.dart';
// Driver loans (สินเชื่อไรเดอร์) pushes.
import 'package:massdrive/features/loans/domain/loan_paths.dart';
import 'package:massdrive/features/loans/presentation/loan_providers.dart';

/// Requests notification permission and returns the resulting iOS/Firebase
/// [AuthorizationStatus] name for display. Shared by app startup and the FCM
/// debug screen's manual "request permission" action.
///
/// On Android 13+ (API 33+), POST_NOTIFICATIONS is a runtime permission that
/// FirebaseMessaging.requestPermission() alone does not reliably prompt for
/// on every plugin/OS combination — a silent no-op there leaves the OS
/// blocking every notification with no dialog ever shown, and the app has no
/// way to ask again later. permission_handler's request() is the version
/// Android actually guarantees shows the system dialog when the permission
/// has never been decided.
Future<String> requestNotificationPermission() async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    final status = await ph.Permission.notification.status;
    FcmDebugLog.log('Android notification permission (before): $status');
    if (!status.isGranted) {
      final requested = await ph.Permission.notification.request();
      FcmDebugLog.log(
        'Android notification permission (after request): $requested',
      );
    }
  }

  final settings = await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );
  FcmDebugLog.setPermissionStatus(settings.authorizationStatus.name);
  FcmDebugLog.log('Permission: ${settings.authorizationStatus.name}');
  return settings.authorizationStatus.name;
}

/// Generic channel for ordinary notifications (system-drawn by FCM in the
/// background). The id MUST match `default_notification_channel_id` in
/// AndroidManifest.xml.
const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
  'high_importance_channel',
  'Notifications',
  description: 'ใช้สำหรับการแจ้งเตือนสำคัญ',
  importance: Importance.high,
);

/// Dedicated channel for job offers — loud custom sound (res/raw/job_alert),
/// max importance, vibration, and heads-up (full-screen) so a driver notices a
/// new job like Grab/LineMan. The channel id is versioned because a channel's
/// sound is immutable once created: bump `_vN` to roll out a new sound.
const AndroidNotificationChannel _jobChannel = AndroidNotificationChannel(
  'job_offer_channel_v2',
  'งานเข้าใหม่',
  description: 'แจ้งเตือนเมื่อมีงานเข้าใหม่ (เสียงดังพิเศษ)',
  importance: Importance.max,
  sound: RawResourceAndroidNotificationSound('job_alert'),
  playSound: true,
  enableVibration: true,
  audioAttributesUsage: AudioAttributesUsage.alarm,
);

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

/// Routes that represent a new job/ride/messenger *offer* — these ring with
/// the loud, custom-sound job-alert channel. Other routes (e.g. `/job-live`,
/// already-accepted work) use the default channel/sound. Mirrors the "Allowed
/// route values" table in fcm_push_notification_spec.md.
const _jobOfferRoutes = {AppRoutes.incomingJobNamedPage, '/messenger-offer'};

/// True when a push is a job/offer that should ring with the loud alert.
/// `data.route` is the only data key the backend contract guarantees (see
/// fcm_push_notification_spec.md), so detection keys off that.
bool _isJobOffer(RemoteMessage message) {
  return _jobOfferRoutes.contains(message.data['route']);
}

/// Builds the loud job-offer AndroidNotificationDetails.
AndroidNotificationDetails _jobAndroidDetails() {
  return AndroidNotificationDetails(
    _jobChannel.id,
    _jobChannel.name,
    channelDescription: _jobChannel.description,
    icon: 'ic_stat_notification',
    importance: Importance.max,
    priority: Priority.max,
    category: AndroidNotificationCategory.call,
    fullScreenIntent: true,
    sound: const RawResourceAndroidNotificationSound('job_alert'),
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );
}

/// Draws the loud job-offer notification (heads-up, alarm sound, full-screen
/// intent). A fixed id means a repeat replaces rather than stacks. Title/body
/// default to generic Thai copy when not supplied.
Future<void> _showJobNotification(
  FlutterLocalNotificationsPlugin plugin, {
  String? title,
  String? body,
  String? route,
}) async {
  await plugin.show(
    id: 0x10B, // stable job-alert id (shared by WS + FCM foreground paths)
    title: title ?? 'มีงานเข้าใหม่',
    body: body ?? 'แตะเพื่อดูรายละเอียดงาน',
    notificationDetails: NotificationDetails(
      android: _jobAndroidDetails(),
      iOS: const DarwinNotificationDetails(
        sound: 'job_alert.caf',
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    ),
    payload: route ?? AppRoutes.incomingJobNamedPage,
  );
}

/// Handles messages delivered while the app is in the background or terminated.
///
/// This MUST be a top-level (or static) function so the AOT tree-shaker keeps
/// it, and it runs in its own isolate. Per fcm_push_notification_spec.md the
/// backend always sends a `notification` block and sets
/// `android.notification.channel_id` / `apns.payload.aps.sound` directly on
/// the FCM message, so the OS renders the (correctly loud, for offers) push
/// itself while backgrounded/terminated — this handler only needs to run for
/// side effects (logging, future data-sync work), never to draw a
/// notification, or the driver would see the job offer twice. Registered from
/// [main] via [FirebaseMessaging.onBackgroundMessage].
///
/// The exception is in-app calling: Android's call pushes are data-only and
/// high priority, and this handler rings the full-screen incoming call (or
/// stops it on `call_ended`) — the app isn't running to do it.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('FCM(bg): id=${message.messageId} data=${message.data}');
  if (defaultTargetPlatform == TargetPlatform.android &&
      isCallPush(message.data)) {
    try {
      if (message.data['type'] == 'call_incoming') {
        await ringCallFromPush(message.data);
      } else {
        await endCallFromPush(message.data);
      }
    } catch (e) {
      debugPrint('FCM(bg): call push failed: $e');
    }
  }
  // A ride booked ahead released, cancelled or taken back while the app is
  // closed: its phone reminders must not ring for a ride no longer held.
  if (advancePushDroppedRide(message.data) case final jobId?) {
    await AdvanceReminderScheduler.cancelFor(jobId);
  }
  // This isolate never runs main(), so GetStorage needs its own init before
  // FcmDebugLog (backed by GetStorage) can persist an entry here.
  try {
    await GetStorage.init();
  } catch (_) {}
  FcmDebugLog.log(
    'Background message received: id=${message.messageId} data=${message.data}',
  );
}

/// Wires up foreground / tap / launch message handling and the local
/// notification used to display foreground messages on Android. Token
/// registration is handled separately in the app-startup controller.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  bool _initialized = false;

  // De-dupe for the loud alert: the in-app WebSocket offer path and a
  // foreground FCM push can both fire for the same offer. Whichever lands
  // first rings; a matching second one within the window is swallowed.
  DateTime? _lastAlertAt;
  String? _lastAlertKey;

  /// Rings the loud job-offer alert locally (Android heads-up on the alarm
  /// channel; iOS alert sound). Called by BOTH the in-app WebSocket offer
  /// path — so a foregrounded driver hears the alert even when NO FCM push is
  /// delivered — and the foreground-FCM path. De-duped by [key] within a short
  /// window so the two paths never double-ring for the same offer.
  Future<void> alertJobOffer({
    String? key,
    String? title,
    String? body,
    String? route,
  }) async {
    final now = DateTime.now();
    final recent =
        _lastAlertAt != null &&
        now.difference(_lastAlertAt!) < const Duration(seconds: 6);
    final sameOrUnkeyed =
        key == null || _lastAlertKey == null || key == _lastAlertKey;
    if (recent && sameOrUnkeyed) return;
    _lastAlertAt = now;
    _lastAlertKey = key;
    try {
      await _showJobNotification(
        _localNotifications,
        title: title,
        body: body,
        route: route,
      );
    } catch (e) {
      debugPrint('PushNotificationService: alertJobOffer failed: $e');
    }
  }

  /// Clears every delivered notification for this app — which also stops the
  /// ~10s job-alert sound if it is still ringing. Called when the driver acts
  /// on a job offer (accept/decline), so the alert doesn't keep playing under
  /// the live screen. Cancels both locally-drawn notifications (foreground
  /// path) and OS-drawn FCM ones (background path).
  Future<void> cancelJobAlerts() async {
    try {
      await _localNotifications.cancelAll();
    } catch (e) {
      debugPrint('PushNotificationService: cancelJobAlerts failed: $e');
    }
  }

  /// Set up message listeners. Safe to call once after Firebase is initialized;
  /// repeat calls are no-ops.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    final messaging = FirebaseMessaging.instance;

    await _initLocalNotifications();

    // iOS: present alert/badge/sound even while the app is in the foreground
    // (no-op on Android, which is handled by the local notification below).
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // Message received while the app is open and foregrounded.
    FirebaseMessaging.onMessage.listen(_onForegroundMessage);

    // User tapped a notification while the app was backgrounded.
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    // App was launched from a terminated state by tapping a notification.
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      // Defer until the first frame so the router is mounted before we navigate.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _handleTap(initialMessage),
      );
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('ic_stat_notification');
    // firebase_messaging already handles iOS permission prompts, so don't
    // request again here.
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
      ),
      onDidReceiveNotificationResponse: (response) {
        final route = response.payload;
        if (ChatPushTarget.fromPayload(route) case final chat?) {
          _openChat(chat);
          return;
        }
        if (CampaignPush.fromPayload(route) case final campaign?) {
          _openCampaign(campaign);
          return;
        }
        // Driver loans: the payload is the loan screen's location.
        if (route != null && route.startsWith('${LoanPaths.offer}/')) {
          _openLoan(route);
          return;
        }
        if (foodOrderIdFromRoute(route) case final orderId?) {
          openFoodOrder(orderId);
          return;
        }
        if (route != null) _navigateTo(route);
      },
    );

    // Register both channels up front so their importance/sound is honoured
    // (Android 8+). Channel sound is immutable after creation.
    final android = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(_androidChannel);
    await android?.createNotificationChannel(_jobChannel);

    // A reminder for a ride booked ahead (scheduled on the phone) that
    // opened the app from closed: no response callback fires for it.
    final launch = await _localNotifications.getNotificationAppLaunchDetails();
    final route = launch?.notificationResponse?.payload;
    // Likewise a food push the app drew itself, tapped after it was closed.
    if (launch?.didNotificationLaunchApp ?? false) {
      if (foodOrderIdFromRoute(route) case final orderId?) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => openFoodOrder(orderId),
        );
      }
    }
    if ((launch?.didNotificationLaunchApp ?? false) &&
        route != null &&
        Uri.tryParse(route)?.path == AppRoutes.advanceJobsNamedPage) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _navigateTo(route));
    }
  }

  void _onForegroundMessage(RemoteMessage message) {
    debugPrint(
      'FCM(fg): id=${message.messageId} '
      'title=${message.notification?.title} data=${message.data}',
    );
    FcmDebugLog.log(
      'Foreground message received: id=${message.messageId} data=${message.data}',
    );

    // In-app call ringing / stopped: the call controller rings it through
    // the system call UI — no notification of our own.
    if (isCallPush(message.data)) {
      CallPushes.instance.report(message.data);
      return;
    }

    // A marketing campaign landed in the inbox: the bell re-reads its badge.
    // It shows like any other notification below (default channel).
    final campaign = CampaignPush.fromData(message.data);
    if (campaign != null) InboxUpdates.instance.notifyChanged();

    // Payout status changed (payout_approved / _rejected / _completed /
    // _failed): refresh any open payout screen and the balance.
    if (_isPayoutUpdate(message)) PayoutUpdates.instance.notifyChanged();
    // Slip approved/rejected (topup_approved / topup_rejected): wallet and
    // COD status changed — refresh them and the slip list.
    if (_isTopupUpdate(message)) TopupUpdates.instance.notifyChanged();
    // A referral bonus landed in the wallet: refresh it and the invite screen.
    if (isDriverReferralBonusPush(message.data)) {
      ReferralUpdates.instance.notifyChanged();
    }
    // A ride booked ahead changed (reminder, released, cancelled, assigned,
    // unassigned): the board and "งานของฉัน" re-read.
    if (isAdvanceBookingPush(message.data)) {
      AdvanceBookingUpdates.instance.notifyChanged();
      if (advancePushDroppedRide(message.data) case final jobId?) {
        unawaited(AdvanceReminderScheduler.cancelFor(jobId));
      }
    }
    // Driver loans: a decision or the morning notice — open loan screens
    // and the profile row re-read.
    final loanRoute = loanPushRoute(message.data);
    if (loanRoute != null) LoanUpdates.instance.notifyChanged();
    // A document was reviewed, asked for again or is about to expire
    // (document_status / document_expiring): an approved selfie is now the
    // avatar, and verification may have changed — re-read the profile and
    // the document list.
    if (isDocumentStatusPush(message.data)) {
      RequestedDocuments.addFromPush(message.data);
      ProfileUpdates.instance.notifyChanged();
    }
    // The office decided on a request to add a kind of work: the tier and
    // the vehicle types may have changed.
    if (isWorkUpgradePush(message.data)) {
      ProfileUpdates.instance.notifyChanged();
    }
    // The job was cancelled (customer / admin / system) or closed by the
    // back office: the app-root listener closes the job screen and shows its
    // own dialog.
    if (jobCancelFromPush(message.data) case final cancel?) {
      JobCancellations.instance.report(cancel);
      return;
    }
    // The back office forced the parcel's status: the messenger controller
    // leaves the live screen (or re-reads the order) with its own dialog.
    if (messengerStatusOverrideOf(message.data['type']?.toString(),
        message.data) case final o?) {
      MessengerStatusOverrides.instance.report(o);
      return;
    }

    // iOS presents notifications itself via the foreground options above,
    // including the loud job-alert sound set in `apns.payload.aps.sound` — no
    // local draw needed, and drawing one too would double the alert. Android
    // does not display notification messages while foregrounded, so this app
    // draws one itself, using the loud channel for job offers.
    if (defaultTargetPlatform != TargetPlatform.android) return;

    if (_isJobOffer(message)) {
      final key =
          message.data['job_id']?.toString() ??
          message.data['order_id']?.toString() ??
          message.data['id']?.toString() ??
          message.messageId;
      alertJobOffer(
        key: key,
        title: message.data['title'] as String? ?? message.notification?.title,
        body: message.data['body'] as String? ?? message.notification?.body,
        route: message.data['route'] as String?,
      );
      return;
    }

    final notification = message.notification;
    if (notification == null) return;

    _localNotifications.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          icon: 'ic_stat_notification',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload:
          chatTargetFromPush(message.data)?.payload ??
          campaign?.payload ??
          _advanceJobsPayload(message.data) ??
          loanRoute ??
          _foodPayload(message.data) ??
          message.data['route'] as String?,
    );
  }

  /// Opens the chat for [target] over whatever is on screen (the live job
  /// screen usually), so back returns there.
  void _openChat(ChatPushTarget target, [int tries = 0]) {
    final ctx = AppRouter.rootContext;
    if (ctx == null || !ctx.mounted) {
      // Cold start: the router isn't up yet.
      if (tries < 20) {
        Future.delayed(
          const Duration(milliseconds: 250),
          () => _openChat(target, tries + 1),
        );
      }
      return;
    }
    Navigator.of(ctx).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          jobId: target.id,
          vertical: target.vertical,
          passengerName: target.vertical == ChatVertical.ride
              ? 'ผู้โดยสาร'
              : 'ลูกค้า',
        ),
      ),
    );
  }

  /// Opens the inbox on top of home and, when the push names its row, that
  /// message (the inbox marks it read). Waits out a cold start: the session
  /// must be restored and the splash gone, or the router would bounce it.
  void _openCampaign(CampaignPush campaign, [int tries = 0]) {
    final path = AppRouter.router.routerDelegate.currentConfiguration.uri.path;
    final ready =
        SessionNotifier.instance.isAuthenticated &&
        path.isNotEmpty &&
        path != AppRoutes.splashNamedPage;
    if (!ready) {
      if (tries < 40) {
        Future.delayed(
          const Duration(milliseconds: 250),
          () => _openCampaign(campaign, tries + 1),
        );
      }
      return;
    }
    FcmDebugLog.log(
      'Campaign tapped: ${campaign.campaignId} row=${campaign.notificationId}',
    );
    AppRouter.router.go(AppRoutes.homeNamedPage);
    AppRouter.router.push(
      AppRoutes.inboxNamedPage,
      extra: campaign.notificationId,
    );
  }

  /// Opens the food order a push is about ([IncomingJobController
  /// .openFoodOrderFromPush]). Waits out a cold start: the startup's own
  /// active-job check takes up to 8 s before the splash goes.
  @visibleForTesting
  void openFoodOrder(String orderId, [int tries = 0]) {
    final path = AppRouter.currentPath;
    final ctx = AppRouter.rootContext;
    final ready =
        ctx != null &&
        ctx.mounted &&
        SessionNotifier.instance.isAuthenticated &&
        path.isNotEmpty &&
        path != AppRoutes.splashNamedPage;
    if (!ready) {
      if (tries < 80) {
        Future.delayed(
          const Duration(milliseconds: 250),
          () => openFoodOrder(orderId, tries + 1),
        );
      }
      return;
    }
    FcmDebugLog.log('Food push tapped: $orderId');
    unawaited(
      ProviderScope.containerOf(ctx, listen: false)
          .read(incomingJobControllerProvider.notifier)
          .openFoodOrderFromPush(orderId),
    );
  }

  /// The local notification's tap target for a food order push.
  String? _foodPayload(Map<String, dynamic> data) =>
      switch (foodOrderIdFromPush(data)) {
        final id? => foodLivePayload(id),
        null => null,
      };

  /// Opens a loan screen on top of home, once the session is restored and
  /// the splash is gone (a cold start from the push). The screen loads its
  /// own data; a server without lending (404) sends it back home.
  void _openLoan(String route, [int tries = 0]) {
    final path = AppRouter.router.routerDelegate.currentConfiguration.uri.path;
    final ready =
        SessionNotifier.instance.isAuthenticated &&
        path.isNotEmpty &&
        path != AppRoutes.splashNamedPage;
    if (!ready) {
      if (tries < 40) {
        Future.delayed(
          const Duration(milliseconds: 250),
          () => _openLoan(route, tries + 1),
        );
      }
      return;
    }
    FcmDebugLog.log('Loan push tapped: $route');
    AppRouter.router.go(AppRoutes.homeNamedPage);
    AppRouter.router.push(route);
  }

  /// A call's order: nothing to do when it is the job on screen (the live
  /// job screen stays put under any chat); otherwise its chat — the one
  /// per-order screen that also works after the order is done.
  void _openCallOrder(Map<String, dynamic> data) {
    final call = CallInfo.fromPush(data);
    final ctx = AppRouter.rootContext;
    if (call == null) return;
    if (ctx != null && ctx.mounted) {
      final container = ProviderScope.containerOf(ctx, listen: false);
      final onScreen = switch (call.kind) {
        CallKind.ride || CallKind.food =>
          container.read(incomingJobControllerProvider).currentJob?.jobId,
        CallKind.messenger =>
          container.read(messengerControllerProvider).activeOrder?.id,
      };
      if (onScreen == call.jobId) return;
    }
    _openChat(ChatPushTarget(call.kind.chatVertical, call.jobId));
  }

  /// Navigate in response to a notification tap. The backend can steer the
  /// driver to a screen by including a `route` path (e.g. `/incoming-job`) in
  /// the message data; unknown or missing routes are ignored.
  void _handleTap(RemoteMessage message) {
    debugPrint('FCM(tap): id=${message.messageId} data=${message.data}');
    FcmDebugLog.log(
      'Notification tapped: id=${message.messageId} route=${message.data['route']}',
    );
    // Opened from a document review: the app may have been in the background
    // when the photo changed, so re-read the profile before the route opens.
    if (isDocumentStatusPush(message.data)) {
      RequestedDocuments.addFromPush(message.data);
      ProfileUpdates.instance.notifyChanged();
    }
    if (isWorkUpgradePush(message.data)) {
      ProfileUpdates.instance.notifyChanged();
    }
    // Finance decided on a held (override-claimed) fare → open the held list.
    final type = message.data['type']?.toString();
    if (jobCancelFromPush(message.data) case final cancel?) {
      JobCancellations.instance.report(cancel);
      return;
    }
    if (messengerStatusOverrideOf(type, message.data) case final o?) {
      MessengerStatusOverrides.instance.report(o);
      return;
    }
    // A food order given to the driver, or ready at the restaurant.
    if (foodOrderIdFromPush(message.data) case final orderId?) {
      openFoodOrder(orderId);
      return;
    }
    if (type == 'held_fare_approved' || type == 'held_fare_rejected') {
      _navigateTo('/held-fares');
      return;
    }
    // The "สายเรียกเข้า" alert (no PushKit token): ring it if it still rings,
    // and open its order.
    if (isCallPush(message.data)) {
      CallPushes.instance.report(message.data);
      _openCallOrder(message.data);
      return;
    }
    // A marketing campaign → its message in the inbox (never a job screen).
    if (CampaignPush.fromData(message.data) case final campaign?) {
      _openCampaign(campaign);
      return;
    }
    // "ลูกค้าส่งรูปภาพ" / a chat message → that job's chat (room_id).
    if (chatTargetFromPush(message.data) case final chat?) {
      _openChat(chat);
      return;
    }
    // Slip reviewed → open the credit wallet on top of home.
    if (_isTopupUpdate(message)) {
      TopupUpdates.instance.notifyChanged();
      AppRouter.router.go(AppRoutes.homeNamedPage);
      AppRouter.router.push(AppRoutes.creditWalletNamedPage);
      return;
    }
    // Referral bonus paid → the wallet (income) on top of home.
    if (isDriverReferralBonusPush(message.data)) {
      ReferralUpdates.instance.notifyChanged();
      AppRouter.router.go(AppRoutes.homeNamedPage);
      AppRouter.router.push(AppRoutes.incomeNamedPage);
      return;
    }
    // Driver loans: loan_approved / loan_rejected → that application;
    // loan_daily_notice → that loan's day.
    if (loanPushRoute(message.data) case final loanRoute?) {
      LoanUpdates.instance.notifyChanged();
      _openLoan(loanRoute);
      return;
    }
    // Payout status push → open the withdrawal history on top of home.
    if (_isPayoutUpdate(message)) {
      PayoutUpdates.instance.notifyChanged();
      AppRouter.router.go(AppRoutes.homeNamedPage);
      AppRouter.router.push(AppRoutes.payoutHistoryNamedPage);
      return;
    }
    // A ride booked ahead → "งานของฉัน", highlighting the ride while it is
    // still the driver's. The older advance_booking_drv_* reminders pointed
    // at /live/{job_id}, which is no driver route.
    if (isAdvanceBookingPush(message.data)) {
      _openAdvanceJobs(advanceJobsLocation(message.data));
      return;
    }
    final route = message.data['route'];
    if (route is String) {
      _navigateTo(route);
    } else if (isDocumentStatusPush(message.data)) {
      // Document pushes always mean the documents screen, route or not.
      _navigateTo('/documents');
    } else if (isWorkUpgradePush(message.data)) {
      // Approved: the new types are under ประเภทบริการ. Rejected: the request.
      _navigateTo(workUpgradePushRoute(message.data));
    }
  }

  /// Manually re-fetch the current FCM token and log it, without going
  /// through the permission-request flow again. Used by the FCM debug
  /// screen's "Refresh token" action.
  Future<void> refreshTokenForDebug() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) {
        FcmDebugLog.log(
          'Refresh: token unavailable (Simulator or no APNs token)',
        );
        return;
      }
      FcmDebugLog.setToken(token);
      FcmDebugLog.log('Refresh: token = ${FcmDebugLog.truncate(token, 24)}...');
    } catch (e) {
      FcmDebugLog.log('Refresh: ERROR $e');
    }
  }

  bool _isTopupUpdate(RemoteMessage message) =>
      message.data['type']?.toString().startsWith('topup_') ?? false;

  bool _isPayoutUpdate(RemoteMessage message) =>
      message.data['type']?.toString().startsWith('payout_') ?? false;

  void _navigateTo(String route) {
    final target = resolveNotificationRoute(route, AppRouter.isKnownLocation);
    if (target == null) {
      FcmDebugLog.log('Notification route ignored (unknown): $route');
      return;
    }
    // An offer push while the driver is on a job can only be a back-to-back
    // ride: it shows as the next-ride card on the live screen (from the WS
    // job_offer_next), and the full offer screen over the trip would hide it.
    if (offerPushBlocked(target, onAcceptedJob: AppRouter.isOnAcceptedJob)) {
      FcmDebugLog.log('Offer push ignored: on an accepted job');
      return;
    }
    if (target == AppRoutes.documentRegistrationChecklistNamedPage ||
        target == AppRoutes.workUpgradeNamedPage ||
        target == AppRoutes.serviceTypeNamedPage) {
      // Open the checklist on top of home so "back" returns there. Our
      // redirect is synchronous, so the go() is applied before the push and
      // the push lands on a valid /home base.
      AppRouter.router.go(AppRoutes.homeNamedPage);
      AppRouter.router.push(target);
      return;
    }
    if (Uri.tryParse(target)?.path == AppRoutes.advanceJobsNamedPage) {
      _openAdvanceJobs(target);
      return;
    }
    AppRouter.router.go(target);
  }

  /// The local notification's tap target for an advance booking push.
  String? _advanceJobsPayload(Map<String, dynamic> data) =>
      isAdvanceBookingPush(data) ? advanceJobsLocation(data) : null;

  /// "งานของฉัน" ([location], `?job=` for the ride to highlight) on top of
  /// home — or on top of the live job screen when the driver is on a trip,
  /// so back returns to it. Already open: it re-reads and highlights there.
  void _openAdvanceJobs(String location) {
    final jobId = Uri.tryParse(location)?.queryParameters['job'];
    AdvanceBookingUpdates.instance.notifyChanged(highlightJobId: jobId);
    final path = AppRouter.router.routerDelegate.currentConfiguration.uri.path;
    if (path == AppRoutes.advanceJobsNamedPage) return;
    if (path != '/job-live' && path != AppRoutes.foodLiveNamedPage) {
      AppRouter.router.go(AppRoutes.homeNamedPage);
    }
    AppRouter.router.push(location);
  }
}

/// A tapped offer push (route /incoming-job) is not followed while the driver
/// is on an accepted job: there it can only be a back-to-back ride, shown as
/// the next-ride card over the trip.
bool offerPushBlocked(String target, {required bool onAcceptedJob}) =>
    target == AppRoutes.incomingJobNamedPage && onAcceptedJob;

/// Backend notification routes that aren't app routes, mapped to the screen
/// that handles them. Document-review notifications send `/documents`.
const Map<String, String> notificationRouteAliases = {
  '/documents': AppRoutes.documentRegistrationChecklistNamedPage,
};

/// Turn a notification `route` into an app location, or null to ignore it.
///
/// Navigating to a location the router doesn't define used to strand the
/// driver on a dead "home" where no button navigated (see the router's
/// onException), so unknown routes are dropped rather than followed.
String? resolveNotificationRoute(
  String route,
  bool Function(String location) isKnown,
) {
  if (!route.startsWith('/')) return null;
  final path = Uri.tryParse(route)?.path ?? route;
  final target = notificationRouteAliases[path] ?? route;
  return isKnown(target) ? target : null;
}
