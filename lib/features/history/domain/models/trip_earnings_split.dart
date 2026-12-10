/// A settled ride booked ahead, as the driver reads it: the fare, their share
/// of the advance booking fee, the commission at the trip's rate, and the net.
///
/// The backend's figures put the whole booking fee inside `gross_fare` and
/// the platform's part of it inside `commission`, so the card read "ค่าโดยสาร
/// ฿33, หักค่าคอมมิชชัน 0% -฿5": the 33 is what the customer paid, and the 5
/// is no commission. Split here by the backend's own parts
/// (`advance_fee_share` + `advance_fee_commission` = the fee); it still adds
/// up exactly: [fare] + [advanceFeeShare] − [commission] == [net].
class TripEarningsSplit {
  const TripEarningsSplit({
    required this.fare,
    required this.advanceFeeShare,
    required this.commission,
    required this.net,
  });

  /// `gross_fare` without the booking fee (toll and waiting fee stay in).
  final int fare;

  /// The driver's share of the booking fee (`advance_fee_share`).
  final int advanceFeeShare;

  /// Charged at `commission_rate`: `commission − advance_fee_commission`.
  /// 0 when nothing was taken (the line is then left out).
  final int commission;

  /// `driver_net`.
  final int net;
}

/// The split of a settled trip with an advance booking fee; null for a trip
/// not settled yet or without the fee, which keep their usual lines.
TripEarningsSplit? advanceEarningsSplit({
  required int? grossFare,
  required int? commission,
  required int? driverNet,
  required int? advanceFeeShare,
  required int? advanceFeeCommission,
}) {
  if (grossFare == null || commission == null || driverNet == null) {
    return null;
  }
  final share = advanceFeeShare ?? 0;
  final platform = advanceFeeCommission ?? 0;
  if (share <= 0 && platform <= 0) return null;
  final atRate = commission - platform;
  return TripEarningsSplit(
    fare: grossFare - share - platform,
    advanceFeeShare: share,
    commission: atRate < 0 ? 0 : atRate,
    net: driverNet,
  );
}
