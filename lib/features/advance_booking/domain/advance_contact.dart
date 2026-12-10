import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/domain/advance_time.dart';

/// Chat and calls with the customer on a held ride, before "กำลังไป".
enum AdvanceContact {
  /// The office turned pre-ride contact off: no buttons until set-off.
  off,

  /// Buttons shown, not usable before [AdvanceRide.contactOpensAt].
  notYet,
  open,
}

AdvanceContact advanceContactAt(AdvanceRide ride, DateTime now) {
  final at = ride.contactOpensAt;
  if (at == null) return AdvanceContact.off;
  return now.isBefore(at) ? AdvanceContact.notYet : AdvanceContact.open;
}

/// "แชท/โทรหาลูกค้าได้ตั้งแต่ 20:00 น." (today), or with the day when it is
/// another one ("…ได้ตั้งแต่ พรุ่งนี้ 07:30 น.").
String advanceContactOpensText(DateTime opensAt, DateTime now) {
  final same = bangkokDay(opensAt) == bangkokDay(now);
  final when = same
      ? formatBangkokTime(opensAt)
      : formatBangkokDayTime(opensAt, now);
  return 'แชท/โทรหาลูกค้าได้ตั้งแต่ $when';
}
