// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:massdrive/core/utils/thai_date.dart';
import 'package:massdrive/features/incoming_job/domain/models/driver_earnings.dart';

part 'incoming_job_model.freezed.dart';
part 'incoming_job_model.g.dart';

@freezed
sealed class IncomingJobModel with _$IncomingJobModel {
  const IncomingJobModel._();

  const factory IncomingJobModel({
    @JsonKey(name: 'id') required String jobId,
    @JsonKey(name: 'pickup_address') required String pickupAddress,
    @JsonKey(name: 'dropoff_address') required String dropoffAddress,
    @JsonKey(name: 'pickup_address_detail')
    @Default('')
    String pickupAddressDetail,
    @JsonKey(name: 'dropoff_address_detail')
    @Default('')
    String dropoffAddressDetail,
    @JsonKey(name: 'pickup_distance_km') @Default(0.0) double pickupDistanceKm,
    @JsonKey(name: 'dropoff_distance_km')
    @Default(0.0)
    double dropoffDistanceKm,
    @JsonKey(name: 'distance_km') double? distanceKm,
    // A ride starting inside a venue (mall, airport): its pickup point's
    // name, e.g. "ประตู 3" (BE v1.6.28); pickup_lat/lng are the point's own.
    // Absent outside a venue.
    @JsonKey(name: 'pickup_point_name') String? pickupPointName,
    @JsonKey(name: 'pickup_lat') required double pickupLat,
    @JsonKey(name: 'pickup_lng') required double pickupLng,
    @JsonKey(name: 'dropoff_lat') required double dropoffLat,
    @JsonKey(name: 'dropoff_lng') required double dropoffLng,
    @JsonKey(name: 'encoded_polyline', readValue: readPolyline)
    String? encodedPolyline,
    @JsonKey(name: 'fare') required double netIncome,
    // Amount the driver must actually COLLECT at the end (fare + tolls + waiting
    // that accrued en route) — distinct from the display `fare`. Collecting
    // `fare` under-charges (SCRUM-86 §6). Null until BE ships it.
    @JsonKey(name: 'amount_due') double? amountDue,
    // What the driver earns (BE #191): fare − this driver's commission, whole
    // baht, toll included, promo NOT deducted. Null on older payloads — the
    // card then shows the fare as "ค่าโดยสาร", never as รายได้สุทธิ.
    @JsonKey(name: 'driver_net', readValue: readDriverNet) double? driverNet,
    // This driver's commission on the job (driver_earnings.commission).
    @JsonKey(name: 'commission', readValue: readDriverCommission)
    double? driverCommission,
    // This driver's rate on the job, a fraction (driver_earnings.commission_rate).
    @JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate)
    double? driverCommissionRate,
    // A ride booked ahead with a fee: the fee's driver / platform parts
    // (driver_earnings.advance_fee_share / advance_fee_commission, BE v1.6.26).
    @JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare)
    double? driverAdvanceFeeShare,
    @JsonKey(
      name: 'advance_fee_commission',
      readValue: readDriverAdvanceFeeCommission,
    )
    double? driverAdvanceFeeCommission,
    // What makes up amount_due (= fare + toll + waiting − discount), shown as
    // the collect screen's breakdown. From the active-job read (BE #198/#199).
    @JsonKey(name: 'toll_fee') @Default(0.0) double tollFee,
    // Another cost the driver paid for the passenger (parking, a gate) and
    // what it was — inside amount_due, paid to the driver in full (BE #66).
    @JsonKey(name: 'other_fee') @Default(0.0) double otherFee,
    @JsonKey(name: 'other_fee_note') String? otherFeeNote,
    @JsonKey(name: 'waiting_fee') @Default(0.0) double waitingFee,
    @JsonKey(name: 'discount') @Default(0.0) double discount,
    // The customer's unpaid fee from an earlier cancel (BE PR #15), already
    // inside amount_due. The company's money, not the driver's — collected on
    // its behalf. Absent → 0.
    @JsonKey(name: 'prior_cancel_fee') @Default(0.0) double priorCancelFee,
    // A ride booked ahead: the advance booking fee inside `fare` (split by
    // its own share, not the commission rate; BE v1.6.26). 0 without one.
    @JsonKey(name: 'advance_booking_fee') @Default(0.0) double advanceBookingFee,
    // "PAID" once the customer paid by QR/card — then nothing is collected.
    @JsonKey(name: 'payment_status') String? paymentStatus,
    @JsonKey(name: 'payment_method') required String paymentMethod,
    @JsonKey(name: 'points') @Default(0) int points,
    @JsonKey(name: 'service_type') @Default('มอเตอร์ไซค์') String serviceType,
    @JsonKey(name: 'passenger_name', readValue: readCustomerName)
    @Default('ผู้โดยสาร')
    String passengerName,
    @JsonKey(name: 'item_summary') @Default('') String itemSummary,
    @JsonKey(name: 'timeout_seconds') @Default(16) int timeoutSeconds,
    @JsonKey(name: 'surge_multiplier') @Default(1.0) double surgeMultiplier,
    @JsonKey(name: 'surge_active') @Default(false) bool surgeActive,
    @JsonKey(name: 'is_scheduled') @Default(false) bool isScheduled,
    @JsonKey(name: 'scheduled_at') String? scheduledAt,
    // The customer's note to the driver (BE v1.6.26): plain text, up to 200
    // characters; left out when there is none.
    @JsonKey(name: 'note') String? note,

    // Food Delivery fields
    @JsonKey(name: 'restaurant_name') String? restaurantName,
    @JsonKey(name: 'delivery_fee') @Default(0.0) double deliveryFee,
    @JsonKey(name: 'subtotal') @Default(0.0) double subtotal,
    @JsonKey(name: 'order_items')
    @Default([])
    List<Map<String, dynamic>> orderItems,
  }) = _IncomingJobModel;

  /// The venue pickup point's name ("ประตู 3"), or null outside a venue.
  String? get pickupPointLabel {
    final name = pickupPointName?.trim();
    return name == null || name.isEmpty ? null : name;
  }

  /// Whether this job is a food delivery order
  /// "ค่ายกเลิกครั้งก่อนของลูกค้า ฿X (เก็บแทนบริษัท)", or null without one.
  String? get priorCancelFeeLine => priorCancelFee > 0
      ? 'ค่ายกเลิกครั้งก่อนของลูกค้า ${_baht(priorCancelFee)} (เก็บแทนบริษัท)'
      : null;

  static String _baht(double v) => v == v.roundToDouble()
      ? '฿${v.toStringAsFixed(0)}'
      : '฿${v.toStringAsFixed(2)}';

  /// The offer's driver_earnings, or null when the backend sent none.
  DriverEarnings? get earnings => driverNet == null
      ? null
      : DriverEarnings(
          driverNet: driverNet!,
          commission: driverCommission,
          commissionRate: driverCommissionRate,
          advanceFeeShare: driverAdvanceFeeShare ?? 0,
          advanceFeeCommission: driverAdvanceFeeCommission ?? 0,
        );

  /// The pickup time of a ride booked for later (scheduled_job_offer); null
  /// for a ride now or an unreadable time.
  DateTime? get scheduledPickupAt =>
      isScheduled ? DateTime.tryParse(scheduledAt ?? '')?.toUtc() : null;

  /// "งานจองล่วงหน้า · รับ 14:30 น. 12 พ.ย. 2569" for a ride booked for later
  /// (scheduled_job_offer, BE v1.6.26), in the phone's time zone; null for a
  /// ride now or an unreadable time.
  String? get scheduledPickupLine {
    if (!isScheduled) return null;
    final at = DateTime.tryParse(scheduledAt ?? '')?.toLocal();
    if (at == null) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    return 'งานจองล่วงหน้า · รับ ${two(at.hour)}:${two(at.minute)} น. '
        '${formatThaiDate(at)}';
  }

  bool get isFood =>
      serviceType.toLowerCase().contains('food') || orderItems.isNotEmpty;

  factory IncomingJobModel.fromJson(Map<String, dynamic> json) =>
      _$IncomingJobModelFromJson(json);
}

/// A back-to-back offer (BE `job_offer_next`, and a `job_offer` re-sent after
/// a reconnect): the next ride, offered while the driver is still on a trip.
/// It carries `next_offer` {after_job_id, eta_to_dropoff_min,
/// eta_to_pickup_min}. Such an offer shows as the compact next-ride card over
/// the trip (lib/features/next_ride) and never opens the full incoming-job
/// screen: accepting it queues the ride (`queued: true`).
bool isNextRideOffer(Object? jobJson) =>
    jobJson is Map && jobJson['next_offer'] is Map;

/// The route's encoded polyline (pickup→drop-off). BE ships it under a few
/// keys across offer/active-job endpoints (SCRUM-66) — accept any so the offer
/// map draws the real road route instead of the Google-Directions fallback.
Object? readPolyline(Map json, String key) =>
    json['encoded_polyline'] ?? json['polyline'] ?? json['overview_polyline'];

/// `driver_earnings.driver_net` from the offer (BE #191).
Object? readDriverNet(Map json, String key) {
  final e = json['driver_earnings'];
  return e is Map ? e['driver_net'] : null;
}

/// `driver_earnings.commission` from the offer (BE #191).
Object? readDriverCommission(Map json, String key) {
  final e = json['driver_earnings'];
  return e is Map ? e['commission'] : null;
}

/// `driver_earnings.commission_rate` from the offer (0.2 = 20 %).
Object? readDriverCommissionRate(Map json, String key) {
  final e = json['driver_earnings'];
  return e is Map ? e['commission_rate'] : null;
}

/// `driver_earnings.advance_fee_share`: the driver's part of an advance
/// booking fee (BE v1.6.26).
Object? readDriverAdvanceFeeShare(Map json, String key) {
  final e = json['driver_earnings'];
  return e is Map ? e['advance_fee_share'] : null;
}

/// `driver_earnings.advance_fee_commission`: the platform's part of an
/// advance booking fee, inside commission (BE v1.6.26).
Object? readDriverAdvanceFeeCommission(Map json, String key) {
  final e = json['driver_earnings'];
  return e is Map ? e['advance_fee_commission'] : null;
}

/// Reads the customer name from either a flat `passenger_name` field or the
/// nested `customer_info.full_name` (JobCustomerInfo) the backend sends.
Object? readCustomerName(Map json, String key) {
  final flat = json['passenger_name'];
  if (flat != null && flat.toString().isNotEmpty) return flat;
  // The backend nests it as customer_info {full_name, phone} (JobCustomerInfo);
  // older payloads used customer.
  for (final k in const ['customer_info', 'customer']) {
    final c = json[k];
    final name = c is Map ? c['full_name']?.toString().trim() : null;
    if (name != null && name.isNotEmpty) return name;
  }
  final flatName = json['customer_name']?.toString().trim();
  return (flatName == null || flatName.isEmpty) ? null : flatName;
}
