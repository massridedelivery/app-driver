import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:massdrive/features/advance_booking/domain/advance_reminders.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:timezone/timezone.dart' as tz;

/// Keeps the phone's scheduled reminders ([planAdvanceReminders]) in step
/// with the rides the driver holds. Each sync cancels the ones scheduled
/// before and schedules the current set, so a released, started or
/// cancelled ride loses its reminders on the next read of "งานของฉัน".
class AdvanceReminderScheduler {
  AdvanceReminderScheduler._();

  /// Syncs run one after another: two reads of "งานของฉัน" close together
  /// must not interleave their cancels and schedules.
  static Future<void> _last = Future.value();

  static Future<void> sync(List<AdvanceRide> held, {DateTime? now}) =>
      _last = _last.then((_) => _sync(held, now ?? DateTime.now()));

  /// Logging out: no reminders for a driver who is no longer signed in.
  static Future<void> cancelAll() => sync(const []);

  /// [jobId] is no longer the driver's to set off for ("กำลังไป" done, or a
  /// push saying it was released, cancelled or taken back): its reminders
  /// go now, without waiting for the next read of "งานของฉัน".
  static Future<void> cancelFor(String jobId) => _last = _last.then((_) async {
    try {
      final plugin = FlutterLocalNotificationsPlugin();
      for (final kind in AdvanceReminderKind.values) {
        await plugin.cancel(id: advanceReminderId(jobId, kind));
      }
    } catch (e) {
      if (kDebugMode) debugPrint('AdvanceReminderScheduler: $e');
    }
  });

  static Future<void> _sync(List<AdvanceRide> held, DateTime now) async {
    try {
      final plugin = FlutterLocalNotificationsPlugin();
      for (final p in await plugin.pendingNotificationRequests()) {
        if (isAdvanceReminderId(p.id)) await plugin.cancel(id: p.id);
      }
      for (final r in planAdvanceReminders(held, now)) {
        await plugin.zonedSchedule(
          id: r.id,
          title: r.title,
          body: r.body,
          // An instant, not a wall-clock time: UTC needs no zone database.
          scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
          notificationDetails: _details,
          // Exact alarms need a permission Android 14 denies by default; the
          // last call rings early enough for an inexact one.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: r.payload,
        );
      }
    } catch (e) {
      // No plugin (tests) or the OS refused: the backend's pushes remain.
      if (kDebugMode) debugPrint('AdvanceReminderScheduler: $e');
    }
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      // The app's ordinary channel (PushNotificationService creates it).
      'high_importance_channel',
      'Notifications',
      channelDescription: 'ใช้สำหรับการแจ้งเตือนสำคัญ',
      icon: 'ic_stat_notification',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    ),
  );
}
