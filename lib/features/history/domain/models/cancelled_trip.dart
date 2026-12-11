/// A ride the driver lost before finishing it, from
/// `GET /api/driver/earnings/trips?status=cancelled` (BE v1.6.30):
/// cancelled while they had it (`CANCELLED`), or a ride booked ahead given
/// back late / not set off for in time (`RELEASED`). Its money is the
/// backend's, shown as sent: never computed here.
class CancelledTrip {
  const CancelledTrip({
    required this.id,
    this.released = false,
    this.cancelledAt,
    this.cancelledBy,
    this.cancelReason,
    this.isScheduled = false,
    this.scheduledAt,
    this.pickupAddress,
    this.dropoffAddress,
    this.vehicleTypeName,
    this.feeToDriver = 0,
    this.feePending = 0,
    this.lateReleaseFee = 0,
  });

  final String id;

  /// `status: RELEASED`: a ride booked ahead the driver gave back.
  final bool released;
  final DateTime? cancelledAt;

  /// customer | driver | admin | system.
  final String? cancelledBy;

  /// The reason code; on a released ride driver_release or not_set_off.
  final String? cancelReason;
  final bool isScheduled;
  final DateTime? scheduledAt;
  final String? pickupAddress;
  final String? dropoffAddress;
  final String? vehicleTypeName;

  /// `cancellation_fee_to_driver`: the driver's share of the customer's
  /// cancellation / no-show fee, already in the wallet.
  final double feeToDriver;

  /// `cancellation_fee_pending`: the share still to come (on a ride booked
  /// ahead, when the customer pays the fee on their next ride).
  final double feePending;

  /// `late_release_fee`: taken from the wallet for a late release; negative
  /// as sent (nearer 0 if the office gave part back).
  final double lateReleaseFee;

  /// The entries of a trips response that are cancelled or released (a
  /// `status=all` page mixes completed trips in: those are left out).
  static List<CancelledTrip> listFrom(Object? response) {
    final list = response is Map ? response['data'] : null;
    if (list is! List) return const [];
    return [
      for (final t in list.whereType<Map>())
        if (fromJson(Map<String, dynamic>.from(t)) case final trip?) trip,
    ];
  }

  static CancelledTrip? fromJson(Map<String, dynamic> t) {
    final status = t['status']?.toString().toUpperCase();
    if (status != 'CANCELLED' && status != 'RELEASED') return null;
    final id = t['id']?.toString() ?? '';
    if (id.isEmpty) return null;
    double n(String k) => t[k] is num ? (t[k] as num).toDouble() : 0;
    String? s(Object? v) {
      final text = v?.toString().trim() ?? '';
      return text.isEmpty ? null : text;
    }

    final info = t['driver_info'];
    return CancelledTrip(
      id: id,
      released: status == 'RELEASED',
      cancelledAt: DateTime.tryParse('${t['cancelled_at'] ?? ''}'),
      cancelledBy: s(t['cancelled_by'])?.toLowerCase(),
      cancelReason: s(t['cancel_reason']),
      isScheduled: t['is_scheduled'] == true,
      scheduledAt: DateTime.tryParse('${t['scheduled_at'] ?? ''}'),
      pickupAddress: s(t['pickup_address']),
      dropoffAddress: s(t['dropoff_address']),
      vehicleTypeName: s(
        (info is Map ? info['vehicle_type_name'] : null) ??
            t['vehicle_type_name'],
      ),
      feeToDriver: n('cancellation_fee_to_driver'),
      feePending: n('cancellation_fee_pending'),
      lateReleaseFee: n('late_release_fee'),
    );
  }

  /// The card's title: who cancelled, or that it was given back.
  String get title {
    if (released) return 'คืนงานจองล่วงหน้า';
    return switch (cancelledBy) {
      'customer' => 'ลูกค้ายกเลิก',
      'driver' => 'คุณยกเลิก',
      'admin' => 'เจ้าหน้าที่ยกเลิก',
      'system' => 'ระบบยกเลิก',
      _ => 'ยกเลิก',
    };
  }

  /// Why a released ride went back; null otherwise.
  String? get releaseReason => !released
      ? null
      : switch (cancelReason) {
          'driver_release' => 'คืนงานหลังหมดเวลาคืนฟรี',
          'not_set_off' => 'ไม่ได้กด "กำลังไป" ภายในเวลา',
          _ => null,
        };
}
