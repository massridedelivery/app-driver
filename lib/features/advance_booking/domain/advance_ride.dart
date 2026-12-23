import 'package:flutter/foundation.dart';
import 'package:massdrive/core/utils/baht.dart';
import 'package:massdrive/features/advance_booking/domain/advance_time.dart';

/// A ride booked ahead, as the board (`GET /api/driver/advance-jobs`) and
/// "งานของฉัน" (`GET /api/driver/advance-jobs/mine`) list it — the backend's
/// `advanceboard.Ride`. Every figure is the backend's; nothing is computed
/// here except comparing [rules] times with the clock.
@immutable
class AdvanceRide {
  const AdvanceRide({
    required this.id,
    required this.scheduledAt,
    this.vehicleTypeId = '',
    this.vehicleType = '',
    this.pickupLat = 0,
    this.pickupLng = 0,
    this.pickupAddress = '',
    this.pickupPointName,
    this.dropoffLat = 0,
    this.dropoffLng = 0,
    this.dropoffAddress = '',
    this.distanceKm = 0,
    this.durationMin = 0,
    this.fare = 0,
    this.advanceFee = 0,
    this.paymentMethod = '',
    this.flightNumber,
    this.distanceFromYouKm,
    this.earnings,
    this.rules,
    this.conflict = false,
    this.cashBlocked = false,
    this.note,
    this.reservedAt,
    this.contactOpensAt,
  });

  final String id;

  /// Pickup time (UTC).
  final DateTime scheduledAt;
  final String vehicleTypeId;

  /// The vehicle type's display name ("รถยนต์ 4 ที่นั่ง").
  final String vehicleType;
  final double pickupLat;
  final double pickupLng;
  final String pickupAddress;

  /// A venue pickup point's name ("ประตู 3", BE v1.6.28); null outside a
  /// venue.
  final String? pickupPointName;
  final double dropoffLat;
  final double dropoffLng;
  final String dropoffAddress;

  /// The trip, pickup → drop-off.
  final double distanceKm;
  final double durationMin;
  final double fare;
  final double advanceFee;

  /// `CASH`, `PROMPTPAY`, …
  final String paymentMethod;

  /// `policy.flight_number`: an airport pickup's arriving flight (shown, not
  /// tracked). Null for other rides.
  final String? flightNumber;

  /// Straight line from the driver to the pickup; only on the board, and
  /// only when the app sent lat/lng.
  final double? distanceFromYouKm;
  final AdvanceEarnings? earnings;
  final AdvanceRules? rules;

  /// It overlaps a ride the driver already holds: shown greyed, not
  /// claimable.
  final bool conflict;

  /// A cash ride while the driver's wallet is below the cash-job floor
  /// (BE v1.6.26): the board shows it greyed, a claim is refused
  /// (CASH_JOBS_BLOCKED), and a held one goes to another driver at
  /// set_off_by, free, unless the driver tops up.
  final bool cashBlocked;

  /// The customer's note to the driver (where to meet, luggage…), up to 200
  /// characters; null when there is none. Plain text.
  final String? note;

  /// When the driver claimed it (mine).
  final DateTime? reservedAt;

  /// From when the driver holding it may chat with and call the customer
  /// before setting off (mine, BE v1.6.29: scheduled_at less the office's
  /// advance_contact_open_minutes). A time already past means open now.
  /// Null when pre-ride contact is off: chat and calls open at "กำลังไป".
  final DateTime? contactOpensAt;

  bool get isAirport => flightNumber != null;

  factory AdvanceRide.fromJson(Map<String, dynamic> j) {
    final policy = j['policy'];
    final flight = policy is Map ? _str(policy['flight_number']) : null;
    final earnings = j['estimated_earnings'];
    final rules = j['rules'];
    return AdvanceRide(
      id: _str(j['id']) ?? '',
      scheduledAt:
          parseAdvanceTime(j['scheduled_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      vehicleTypeId: _str(j['vehicle_type_id']) ?? '',
      vehicleType: _str(j['vehicle_type']) ?? '',
      pickupLat: _num(j['pickup_lat']),
      pickupLng: _num(j['pickup_lng']),
      pickupAddress: _str(j['pickup_address']) ?? '',
      pickupPointName: _str(j['pickup_point_name']),
      dropoffLat: _num(j['dropoff_lat']),
      dropoffLng: _num(j['dropoff_lng']),
      dropoffAddress: _str(j['dropoff_address']) ?? '',
      distanceKm: _num(j['distance_km']),
      durationMin: _num(j['duration_min']),
      fare: _num(j['fare']),
      advanceFee: _num(j['advance_booking_fee']),
      paymentMethod: _str(j['payment_method']) ?? '',
      flightNumber: flight,
      distanceFromYouKm: j['distance_from_you_km'] == null
          ? null
          : _num(j['distance_from_you_km']),
      earnings: earnings is Map
          ? AdvanceEarnings.fromJson(Map<String, dynamic>.from(earnings))
          : null,
      rules: rules is Map
          ? AdvanceRules.fromJson(Map<String, dynamic>.from(rules))
          : null,
      conflict: j['conflict'] == true,
      cashBlocked: j['cash_blocked'] == true,
      note: _str(j['note']),
      reservedAt: parseAdvanceTime(j['reserved_at']),
      contactOpensAt: parseAdvanceTime(j['contact_opens_at']),
    );
  }

  /// A list response; anything that isn't a ride object is skipped.
  static List<AdvanceRide> listFrom(Object? data) => [
    for (final r in (data is List ? data : const []))
      if (r is Map) AdvanceRide.fromJson(Map<String, dynamic>.from(r)),
  ];
}

/// `estimated_earnings`: the fare less this driver's commission plus their
/// share of the advance booking fee — an estimate (waiting and tolls come on
/// top).
@immutable
class AdvanceEarnings {
  const AdvanceEarnings({this.net = 0, this.feeShare = 0, this.commission = 0});

  final double net;
  final double feeShare;
  final double commission;

  factory AdvanceEarnings.fromJson(Map<String, dynamic> j) => AdvanceEarnings(
    net: _num(j['net']),
    feeShare: _num(j['advance_fee_share']),
    commission: _num(j['commission']),
  );
}

/// `rules`: the claim's rules in the driver's words.
@immutable
class AdvanceRules {
  const AdvanceRules({
    this.freeReleaseUntil,
    this.lateReleaseFee = 0,
    this.setOffFrom,
    this.setOffBy,
    this.waitMinutes = 0,
    this.claimGraceMinutes = 0,
  });

  /// Giving the ride back is free until then.
  final DateTime? freeReleaseUntil;

  /// Taken from the wallet for a release after [freeReleaseUntil].
  final double lateReleaseFee;

  /// "กำลังไป" opens then…
  final DateTime? setOffFrom;

  /// …and must be pressed by then, or the ride goes to another driver with
  /// the late fee.
  final DateTime? setOffBy;

  /// How long to wait at the pickup before "ลูกค้าไม่มา" (45 at airports).
  final int waitMinutes;

  /// A ride claimed from the board may be given back free for this long
  /// after the claim (BE v1.6.26, default 5; 0: none). On a held ride
  /// [freeReleaseUntil] already includes it; on a board ride it doesn't.
  final int claimGraceMinutes;

  factory AdvanceRules.fromJson(Map<String, dynamic> j) => AdvanceRules(
    freeReleaseUntil: parseAdvanceTime(j['free_release_until']),
    lateReleaseFee: _num(j['late_release_fee']),
    setOffFrom: parseAdvanceTime(j['set_off_from']),
    setOffBy: parseAdvanceTime(j['set_off_by']),
    waitMinutes: _num(j['wait_minutes']).round(),
    claimGraceMinutes: _num(j['claim_grace_minutes']).round(),
  );
}

/// `POST …/:id/release` → `{free, penalty, back_on_board}`.
@immutable
class AdvanceReleaseResult {
  const AdvanceReleaseResult({
    required this.free,
    this.penalty = 0,
    this.backOnBoard = false,
  });

  final bool free;
  final double penalty;

  /// Offered on the board again; otherwise searched for in real time.
  final bool backOnBoard;

  factory AdvanceReleaseResult.fromJson(Map<String, dynamic> j) =>
      AdvanceReleaseResult(
        free: j['free'] == true,
        penalty: _num(j['penalty']),
        backOnBoard: j['back_on_board'] == true,
      );

  /// The snackbar after giving a ride back.
  String get message {
    final fee = !free && penalty > 0
        ? 'คืนงานแล้ว หักค่าปรับ ${formatBaht(penalty)} จากกระเป๋าเงินแล้ว'
        : 'คืนงานแล้ว ไม่มีค่าปรับ';
    final where = backOnBoard
        ? 'งานกลับไปอยู่บนบอร์ดให้คนขับคนอื่น'
        : 'ระบบกำลังหาคนขับคนอื่นให้ลูกค้า';
    return '$fee · $where';
  }
}

// ── Release: what the confirm sheet says ────────────────────────────────

/// What giving [rules]' ride back costs at [now], from the rules alone (the
/// server decides; this only words the confirmation).
@immutable
class ReleaseTerms {
  const ReleaseTerms({required this.free, required this.fee, this.freeUntil});

  /// Still inside the free-release window.
  final bool free;

  /// `rules.late_release_fee`: always sent, 0 when the vehicle type sets
  /// none — then a late release costs nothing.
  final double fee;
  final DateTime? freeUntil;

  /// A release now takes money from the wallet (at once, as a negative
  /// ADVANCE_CANCEL_PENALTY row).
  bool get chargesFee => !free && fee > 0;

  /// The sheet's main line.
  String get headline {
    if (free) {
      return freeUntil == null
          ? 'คืนงานตอนนี้ไม่มีค่าปรับ'
          : 'คืนฟรีถึง ${formatBangkokDateTime(freeUntil!)}';
    }
    return chargesFee
        ? 'คืนตอนนี้มีค่าปรับ ${formatBaht(fee)}'
        : 'คืนตอนนี้ไม่มีค่าปรับ';
  }

  /// The line under it.
  String get detail {
    if (free) return 'คืนตอนนี้ไม่มีค่าปรับ งานจะกลับไปให้คนขับคนอื่น';
    final since = freeUntil == null
        ? 'เลยเวลาคืนฟรีแล้ว'
        : 'เลยเวลาคืนฟรี (${formatBangkokDateTime(freeUntil!)}) แล้ว';
    // A release past the free time counts towards a suspension even
    // without a fee (the backend records it either way).
    return chargesFee
        ? '$since หักค่าปรับ ${formatBaht(fee)} จากกระเป๋าเงินทันที '
              'และนับเป็นการคืนงานช้า'
        : '$since ไม่มีค่าปรับ แต่นับเป็นการคืนงานช้า';
  }

  /// The confirm button.
  String get confirmLabel =>
      chargesFee ? 'คืนงาน (ค่าปรับ ${formatBaht(fee)})' : 'คืนงาน';
}

/// The release line under a ride (design 2A / 4A). [held]: the driver's
/// own ride ("งานของฉัน"); otherwise a board ride not claimed yet, where a
/// free time already past means "once claimed, giving it back costs".
String releaseLine(AdvanceRules rules, DateTime now, {required bool held}) {
  final t = releaseTermsAt(rules, now);
  if (t.free) {
    if (t.freeUntil == null) return 'คืนงานได้ฟรี';
    return 'คืนฟรีถึง ${formatBangkokDateTime(t.freeUntil!)}'
        '${t.fee > 0 ? ' · หลังจากนั้นค่าปรับ ${formatBaht(t.fee)}' : ''}';
  }
  if (held) {
    return t.chargesFee
        ? 'คืนตอนนี้มีค่าปรับ ${formatBaht(t.fee)}'
        : 'คืนตอนนี้ไม่มีค่าปรับ แต่นับเป็นการคืนงานช้า';
  }
  final grace = rules.claimGraceMinutes;
  if (grace > 0) {
    return 'คืนฟรีได้ภายใน $grace นาทีหลังรับ · หลังจากนั้น'
        '${t.chargesFee ? 'ค่าปรับ ${formatBaht(t.fee)}' : 'นับเป็นการคืนงานช้า'}';
  }
  return t.chargesFee
      ? 'รับแล้วคืนไม่ได้ฟรี · คืนมีค่าปรับ ${formatBaht(t.fee)}'
      : 'รับแล้วคืนไม่ได้ฟรี · คืนแล้วนับเป็นการคืนงานช้า';
}

/// The claim dialog's warning when the free-release time has already
/// passed (design 3A, wording from BE v1.6.26); null while a claim could
/// still be given back free. With rules.claim_grace_minutes the first
/// minutes after the claim stay free.
String? claimLateNote(AdvanceRules? rules, DateTime now) {
  final t = releaseTermsAt(rules, now);
  if (t.free) return null;
  final grace = rules?.claimGraceMinutes ?? 0;
  final cost = t.chargesFee
      ? 'เสียค่าปรับ ${formatBaht(t.fee)} และนับเป็นการคืนงานช้า'
      : 'นับเป็นการคืนงานช้า (ไม่มีค่าปรับ)';
  return grace > 0
      ? 'งานนี้ใกล้เวลารับแล้ว คืนงานได้ฟรีภายใน $grace นาทีหลังรับ '
            'หลังจากนั้น$cost'
      : 'งานนี้ใกล้เวลารับแล้ว ถ้ารับแล้วคืนงานจะ$cost';
}

ReleaseTerms releaseTermsAt(AdvanceRules? rules, DateTime now) {
  final until = rules?.freeReleaseUntil;
  final free = until == null || now.isBefore(until);
  return ReleaseTerms(
    free: free,
    fee: rules?.lateReleaseFee ?? 0,
    freeUntil: until,
  );
}

// ── Start ("กำลังไป") ────────────────────────────────────────────────────

enum StartWindow {
  /// Before rules.set_off_from: the button waits.
  notYet,

  /// Between set_off_from and set_off_by.
  open,

  /// Past set_off_by: still pressable (the server decides — the ride may
  /// already have gone to another driver).
  late,
}

StartWindow startWindowAt(AdvanceRules? rules, DateTime now) {
  final from = rules?.setOffFrom;
  final by = rules?.setOffBy;
  if (from != null && now.isBefore(from)) return StartWindow.notYet;
  if (by != null && now.isAfter(by)) return StartWindow.late;
  return StartWindow.open;
}

/// The "กำลังไป" button: before the window it names the time it opens
/// ("กำลังไป 08:00").
String startButtonLabel(AdvanceRules? rules, DateTime now) {
  final from = rules?.setOffFrom;
  if (startWindowAt(rules, now) == StartWindow.notYet && from != null) {
    return 'กำลังไป ${formatBangkokTime(from).replaceAll(' น.', '')}';
  }
  return 'กำลังไป';
}

/// The line under a claimed ride's "กำลังไป" button.
String startHint(AdvanceRules? rules, DateTime now) {
  final from = rules?.setOffFrom;
  final by = rules?.setOffBy;
  return switch (startWindowAt(rules, now)) {
    StartWindow.notYet =>
      'กด "กำลังไป" ได้ตั้งแต่ ${formatBangkokDateTime(from!)}'
          '${by == null ? '' : ' · ต้องกดภายใน ${formatBangkokTime(by)}'}',
    StartWindow.open =>
      by == null
          ? 'กด "กำลังไป" ได้แล้ว'
          : 'กด "กำลังไป" ได้แล้ว · ต้องกดภายใน ${formatBangkokTime(by)}',
    StartWindow.late =>
      'เลยเวลากด "กำลังไป" (${formatBangkokTime(by!)}) แล้ว'
          ' งานอาจถูกส่งต่อให้คนขับคนอื่น',
  };
}

String? _str(Object? v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
