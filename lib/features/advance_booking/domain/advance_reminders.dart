import 'package:flutter/foundation.dart';
import 'package:massdrive/core/utils/baht.dart';
import 'package:massdrive/features/advance_booking/domain/advance_pushes.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/domain/advance_time.dart';

/// The phone's own reminders for the rides a driver holds. The backend's
/// pushes (drv_t60, drv_set_off) don't always arrive (Android), and a missed
/// "กำลังไป" gives the ride away with the late-release fee, so the app
/// schedules its own as well.
enum AdvanceReminderKind {
  /// "กำลังไป" opens (rules.set_off_from).
  open,

  /// [lastCallLead] before rules.set_off_by.
  lastCall,

  /// Design 9B: 20:00 the evening before a morning pickup, to set an alarm.
  eve,
}

/// The evening reminder rings at this Bangkok hour, the day before…
const eveReminderHour = 20;

/// …for a pickup before this Bangkok hour.
const eveReminderMorningBefore = 10;

/// How long before set_off_by the last call rings. Android may deliver an
/// inexact alarm some minutes late; this leaves room for that.
const lastCallLead = Duration(minutes: 15);

/// "กำลังไป" opens this long before pickup when the rules don't say.
const _defaultOpenLead = Duration(minutes: 60);

/// …and must be pressed this long before pickup.
const _defaultReadyLead = Duration(minutes: 20);

/// One local notification to schedule.
@immutable
class AdvanceReminder {
  const AdvanceReminder({
    required this.id,
    required this.jobId,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;
  final String jobId;
  final AdvanceReminderKind kind;
  final DateTime at;
  final String title;
  final String body;

  /// The tap target: "งานของฉัน" with the ride highlighted.
  final String payload;
}

/// Notification ids for these reminders: a block of its own, so a sync can
/// cancel exactly them.
const _idBase = 0x4A000000;
const _idSpan = 0x1000000;

bool isAdvanceReminderId(int id) => id >= _idBase && id < _idBase + _idSpan;

/// A stable id for [jobId]'s reminder of [kind] (FNV-1a: the same on every
/// launch, unlike String.hashCode).
int advanceReminderId(String jobId, AdvanceReminderKind kind) {
  var h = 0x811c9dc5;
  for (final unit in jobId.codeUnits) {
    h ^= unit;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  final kinds = AdvanceReminderKind.values.length;
  return _idBase + (h % (_idSpan ~/ kinds)) * kinds + kind.index;
}

/// When "กำลังไป" opens for [ride].
DateTime advanceSetOffFrom(AdvanceRide ride) =>
    ride.rules?.setOffFrom ?? ride.scheduledAt.subtract(_defaultOpenLead);

/// When "กำลังไป" must have been pressed for [ride].
DateTime advanceSetOffBy(AdvanceRide ride) =>
    ride.rules?.setOffBy ?? ride.scheduledAt.subtract(_defaultReadyLead);

/// What missing set_off_by costs, for the driver.
String missedSetOffCost(AdvanceRide ride) {
  final fee = ride.rules?.lateReleaseFee ?? 0;
  return fee > 0
      ? 'งานจะถูกส่งต่อและมีค่าปรับ ${formatBaht(fee)}'
      : 'งานจะถูกส่งต่อและนับเป็นการคืนงานช้า';
}

/// The reminders for the rides the driver holds ([held], "งานของฉัน"), from
/// [now] on: none for a time already past.
List<AdvanceReminder> planAdvanceReminders(
  List<AdvanceRide> held,
  DateTime now,
) {
  final out = <AdvanceReminder>[];
  for (final ride in held) {
    final from = advanceSetOffFrom(ride);
    final by = advanceSetOffBy(ride);
    final pickup = formatBangkokTime(ride.scheduledAt);
    final deadline = formatBangkokTime(by);
    final payload = advanceJobsLocationFor(ride.id);
    // 20:00 Bangkok the day before (bangkokDay is that day's midnight as UTC
    // fields; Bangkok is UTC+7).
    final eve = bangkokDay(
      ride.scheduledAt,
    ).subtract(Duration(hours: 24 - eveReminderHour + 7));
    if (toBangkok(ride.scheduledAt).hour < eveReminderMorningBefore &&
        eve.isAfter(now) &&
        eve.isBefore(from)) {
      final route = ride.dropoffAddress.isEmpty
          ? ride.pickupAddress
          : '${ride.pickupAddress} → ${ride.dropoffAddress}';
      out.add(
        AdvanceReminder(
          id: advanceReminderId(ride.id, AdvanceReminderKind.eve),
          jobId: ride.id,
          kind: AdvanceReminderKind.eve,
          at: eve,
          title: 'พรุ่งนี้มีงานจอง $pickup',
          body:
              '$route\n'
              'กด "กำลังไป" ได้ตั้งแต่ ${formatBangkokTime(from)} '
              'ตั้งนาฬิกาปลุกไว้ด้วย',
          payload: payload,
        ),
      );
    }
    if (from.isAfter(now)) {
      out.add(
        AdvanceReminder(
          id: advanceReminderId(ride.id, AdvanceReminderKind.open),
          jobId: ride.id,
          kind: AdvanceReminderKind.open,
          at: from,
          title: 'ถึงเวลากด "กำลังไป" แล้ว',
          body:
              'งานจองรับ $pickup · ${ride.pickupAddress}\n'
              'กด "กำลังไป" ก่อน $deadline',
          payload: payload,
        ),
      );
    }
    final last = by.subtract(lastCallLead);
    if (last.isAfter(now) && last.isAfter(from)) {
      out.add(
        AdvanceReminder(
          id: advanceReminderId(ride.id, AdvanceReminderKind.lastCall),
          jobId: ride.id,
          kind: AdvanceReminderKind.lastCall,
          at: last,
          title: 'อีก ${lastCallLead.inMinutes} นาทีต้องกด "กำลังไป"',
          body:
              'งานจองรับ $pickup · ถ้าไม่กดก่อน $deadline '
              '${missedSetOffCost(ride)}',
          payload: payload,
        ),
      );
    }
  }
  return out;
}

// ── Home: the next ride the driver holds ────────────────────────────────

/// Where the driver stands with their next held ride.
enum NextRideStage {
  /// "กำลังไป" isn't open yet.
  upcoming,

  /// "กำลังไป" is open and must be pressed before set_off_by.
  setOffOpen,
}

/// The home card's lines for the driver's next held ride.
@immutable
class NextRideSummary {
  const NextRideSummary({
    required this.ride,
    required this.stage,
    required this.title,
    required this.subtitle,
  });

  final AdvanceRide ride;
  final NextRideStage stage;
  final String title;
  final String subtitle;
}

/// The soonest of [held] still to set off for at [now]; null when there is
/// none (a ride past set_off_by is being given away by the backend).
NextRideSummary? nextHeldRide(List<AdvanceRide> held, DateTime now) {
  final ahead = [
    for (final r in held)
      if (advanceSetOffBy(r).isAfter(now)) r,
  ]..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  if (ahead.isEmpty) return null;
  final ride = ahead.first;
  final from = advanceSetOffFrom(ride);
  final by = advanceSetOffBy(ride);
  if (now.isBefore(from)) {
    return NextRideSummary(
      ride: ride,
      stage: NextRideStage.upcoming,
      title: 'งานจองถัดไป · รับ ${formatBangkokDayTime(ride.scheduledAt, now)}',
      subtitle: 'กด "กำลังไป" ได้ตั้งแต่ ${formatBangkokTime(from)}',
    );
  }
  return NextRideSummary(
    ride: ride,
    stage: NextRideStage.setOffOpen,
    title:
        'งานจองรับ ${formatBangkokTime(ride.scheduledAt)} · ${ride.pickupAddress}',
    subtitle:
        'กดก่อน ${formatBangkokTime(by)} ไม่งั้น${missedSetOffCost(ride)}',
  );
}
