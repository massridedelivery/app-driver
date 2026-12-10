import 'package:massdrive/features/history/domain/models/trip_earnings_split.dart';

class HistoryDetailEntity {
  final String id;
  final DateTime dateTime;
  final String pickupAddress;
  final String dropoffAddress;
  final double distanceKm;

  /// Accepted → completed, in minutes. Null when the trip has no completion
  /// time, so the screen shows "-" instead of a made-up figure.
  final int? durationMinute;
  final double total;
  final String paymentMethod;
  final double driverNet;

  /// Settled earnings in whole baht, resolved by the backend
  /// (gross_fare − commission == driver_net). All null until the trip settles.
  final int? grossFare;
  final int? commission;
  final int? settledNet;

  /// `commission_rate` the trip settled at (0.2 = 20 %); null until then.
  final double? commissionRate;

  /// The pass-through costs inside [grossFare], as the trip row gives them:
  /// the toll, another cost (parking, a gate) with what it was, and the
  /// waiting fee. The driver keeps them in full; no commission is taken.
  final double tollFee;
  final double otherFee;
  final String? otherFeeNote;
  final double waitingFee;

  /// What the customer paid (`customer_paid`, gross − promo); null until the
  /// trip settles.
  final int? customerPaid;

  /// A ride booked ahead's booking fee split (`advance_fee_share` /
  /// `advance_fee_commission`); null without the fee or before settling.
  final int? advanceFeeShare;
  final int? advanceFeeCommission;

  /// `is_scheduled`: booked ahead (งานจองล่วงหน้า), for [scheduledAt].
  final bool isScheduled;
  final DateTime? scheduledAt;

  /// ค่าโดยสาร / ค่าจองล่วงหน้า / commission for a ride with a booking fee.
  TripEarningsSplit? get advanceSplit => advanceEarningsSplit(
    grossFare: grossFare,
    commission: commission,
    driverNet: settledNet,
    advanceFeeShare: advanceFeeShare,
    advanceFeeCommission: advanceFeeCommission,
  );

  /// The fare part of [grossFare]: gross minus the toll, other cost and
  /// waiting fee. Null without a settled gross.
  int? get baseFare {
    final g = grossFare;
    if (g == null) return null;
    final base = (g - tollFee - otherFee - waitingFee).round();
    return base < 0 ? 0 : base;
  }

  final String serviceType; // 'ride' or 'food'
  final String? restaurantName;
  final List<Map<String, dynamic>>? orderItems;

  /// Trip coordinates. Null when the backend does not supply them — the map
  /// then falls back to a default camera instead of drawing a route.
  final double? pickupLat;
  final double? pickupLng;
  final double? dropoffLat;
  final double? dropoffLng;

  HistoryDetailEntity({
    required this.id,
    required this.dateTime,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.distanceKm,
    required this.durationMinute,
    required this.total,
    required this.paymentMethod,
    required this.driverNet,
    this.grossFare,
    this.commission,
    this.settledNet,
    this.commissionRate,
    this.tollFee = 0,
    this.otherFee = 0,
    this.otherFeeNote,
    this.waitingFee = 0,
    this.customerPaid,
    this.advanceFeeShare,
    this.advanceFeeCommission,
    this.isScheduled = false,
    this.scheduledAt,
    this.serviceType = 'ride',
    this.restaurantName,
    this.orderItems,
    this.pickupLat,
    this.pickupLng,
    this.dropoffLat,
    this.dropoffLng,
  });

  bool get isFood => serviceType == 'food';

  /// True only when both endpoints of the trip are known.
  bool get hasRoute =>
      pickupLat != null &&
      pickupLng != null &&
      dropoffLat != null &&
      dropoffLng != null;
}
