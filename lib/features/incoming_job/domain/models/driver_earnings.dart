import 'package:massdrive/core/utils/baht.dart';

/// The backend's `driver_earnings` on a ride or parcel:
/// `{commission_rate: 0.2, commission: 13, driver_net: 50}`. Whole baht,
/// commission + driver_net == fare, worked out on the full fare (a platform
/// promo is not taken from the driver). The app never computes these itself:
/// without the block nothing is shown.
///
/// A ride booked ahead with an advance booking fee (BE v1.6.26) splits the
/// fee by its own share, not the rate: the driver keeps [advanceFeeShare]
/// (inside driver_net) and the platform [advanceFeeCommission] (inside
/// commission). So commission = rate × (fare − fee + waiting) +
/// advance_fee_commission; the % line shows only the first part
/// ([rateCommission]) and the fee gets its own line ([advanceFeeLine]).
class DriverEarnings {
  const DriverEarnings({
    required this.driverNet,
    this.commission,
    this.commissionRate,
    this.advanceFeeShare = 0,
    this.advanceFeeCommission = 0,
  });

  final double driverNet;
  final double? commission;

  /// A fraction: 0.2 is 20 %.
  final double? commissionRate;

  /// The advance booking fee's part the driver keeps; 0 without a fee.
  final double advanceFeeShare;

  /// The advance booking fee's part the platform keeps, inside [commission];
  /// 0 without a fee.
  final double advanceFeeCommission;

  bool get hasAdvanceFee => advanceFeeShare > 0 || advanceFeeCommission > 0;

  /// The commission at the driver's rate, on the fare without the advance
  /// booking fee: [commission] less [advanceFeeCommission].
  double? get rateCommission {
    final c = commission;
    if (c == null) return null;
    final r = c - advanceFeeCommission;
    return r <= 0 ? 0 : (r * 100).roundToDouble() / 100;
  }

  /// "ค่าจองล่วงหน้า: คุณได้ ฿10" (BE's wording); null without a fee.
  String? get advanceFeeLine => hasAdvanceFee
      ? 'ค่าจองล่วงหน้า: คุณได้ ${formatBaht(advanceFeeShare)}'
      : null;

  /// Null unless [raw] is a map with a numeric `driver_net`.
  static DriverEarnings? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final net = _num(raw['driver_net']);
    if (net == null) return null;
    return DriverEarnings(
      driverNet: net,
      commission: _num(raw['commission']),
      commissionRate: _num(raw['commission_rate']),
      advanceFeeShare: _num(raw['advance_fee_share']) ?? 0,
      advanceFeeCommission: _num(raw['advance_fee_commission']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'driver_net': driverNet,
    'commission': commission,
    'commission_rate': commissionRate,
    if (advanceFeeShare > 0) 'advance_fee_share': advanceFeeShare,
    if (advanceFeeCommission > 0)
      'advance_fee_commission': advanceFeeCommission,
  };

  /// "ค่าคอม 20% (฿13)", "ค่าคอม ฿13" without a rate, null without a
  /// commission. With an advance booking fee the % is on the fare without
  /// it, and the fee follows: "ค่าคอม 20% (฿13) · ค่าจองล่วงหน้า: คุณได้ ฿10".
  String? get commissionLine {
    final c = rateCommission;
    if (c == null) return null;
    final pct = commissionPercent(commissionRate);
    final line = pct == null
        ? 'ค่าคอม ${formatBaht(c)}'
        : 'ค่าคอม $pct (${formatBaht(c)})';
    final fee = advanceFeeLine;
    return fee == null ? line : '$line · $fee';
  }
}

/// 0.2 → "20%", 0.125 → "12.5%"; null for a missing or negative rate.
String? commissionPercent(double? rate) {
  if (rate == null || rate < 0) return null;
  final tenths = (rate * 1000).round();
  return tenths % 10 == 0 ? '${tenths ~/ 10}%' : '${tenths / 10}%';
}

double? _num(Object? v) =>
    v is num ? v.toDouble() : (v is String ? double.tryParse(v.trim()) : null);
