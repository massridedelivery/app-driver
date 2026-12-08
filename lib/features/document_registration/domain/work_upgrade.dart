import 'models/registration_status.dart';
import 'online_gate.dart';

/// Where a request to add a kind of work stands.
enum WorkUpgradeStatus {
  /// Not asked yet: the driver sends what is missing, then asks.
  none,

  /// Asked, waiting for the office. The work the driver already has goes on.
  pending,

  /// The office said no ([WorkUpgrade.rejectionReason]): fix and ask again.
  rejected,
}

/// GET /api/driver/work-upgrade: a verified driver adding a kind of work to
/// the one they signed up for (food and parcels → passengers too, or the
/// other way round).
///
/// The tier and the vehicle types don't change until the office approves, so
/// what the driver does today keeps working while the extra documents are
/// reviewed. [checklist] is what the target asks, in registration/status's
/// shape.
class WorkUpgrade {
  const WorkUpgrade({
    required this.currentTier,
    required this.targetTier,
    this.status = WorkUpgradeStatus.none,
    this.checklist = const ServerChecklist(),
    this.canRequest = false,
    this.rejectionReason,
    this.requestedAt,
  });

  /// Null when the answer has no target: nothing to add (already every kind
  /// of work, or not verified yet).
  static WorkUpgrade? fromJson(Map<String, dynamic> json) {
    final current = KycTier.fromApi(json['current_tier']?.toString());
    final target = KycTier.fromApi(json['target_tier']?.toString());
    if (current == null || target == null || current == target) return null;
    final reason = '${json['rejection_reason'] ?? ''}'.trim();
    return WorkUpgrade(
      currentTier: current,
      targetTier: target,
      status: switch (json['status']?.toString()) {
        'pending' => WorkUpgradeStatus.pending,
        'rejected' => WorkUpgradeStatus.rejected,
        _ => WorkUpgradeStatus.none,
      },
      checklist: ServerChecklist.fromJson(json),
      canRequest: json['can_request'] == true,
      rejectionReason: reason.isEmpty ? null : reason,
      requestedAt: DateTime.tryParse(
        '${json['requested_at'] ?? ''}',
      )?.toLocal(),
    );
  }

  final KycTier currentTier;
  final KycTier targetTier;
  final WorkUpgradeStatus status;

  /// What [targetTier] asks of this driver: `documents`, `missing_documents`
  /// and `missing_profile`.
  final ServerChecklist checklist;

  /// Everything the target asks has been sent (a document waiting for review
  /// counts): the request can go.
  final bool canRequest;
  final String? rejectionReason;

  /// When the latest request was sent (pending or rejected), local time.
  final DateTime? requestedAt;

  /// The work being added, as the app names it.
  String get title => switch (currentTier) {
    KycTier.food => 'เพิ่มงานรับส่งคน',
    KycTier.ride => 'เพิ่มงานส่งอาหารและพัสดุ',
    KycTier.both => 'เพิ่มประเภทงาน',
  };

  /// The work the driver keeps doing meanwhile.
  String get currentWork => switch (currentTier) {
    KycTier.food => 'งานส่งอาหารและพัสดุ',
    KycTier.ride => 'งานรับส่งคน',
    KycTier.both => 'งานเดิม',
  };

  /// The documents the target asks, required ones only, in the server's
  /// order.
  List<ServerDoc> get documents => [
    for (final d in checklist.documents)
      if (d.required) d,
  ];
}

/// Why POST /api/driver/work-upgrade refused, by its `code`.
enum WorkUpgradeRefusal {
  /// 400 `wrong_target`: the target changed since the last read.
  wrongTarget,

  /// 403 `not_verified`: only a verified driver can ask.
  notVerified,

  /// 409 `already_pending`: a request is already waiting.
  alreadyPending,

  /// 422 `incomplete`: something the target asks is still missing.
  incomplete;

  static WorkUpgradeRefusal? fromCode(Object? code) => switch ('$code') {
    'wrong_target' => wrongTarget,
    'not_verified' => notVerified,
    'already_pending' => alreadyPending,
    'incomplete' => incomplete,
    _ => null,
  };

  /// What the driver reads in the snack bar.
  String get message => switch (this) {
    wrongTarget => 'ข้อมูลคำขอเปลี่ยนไป ตรวจรายการแล้วกดส่งคำขออีกครั้ง',
    notVerified => 'ต้องยืนยันตัวตนให้ผ่านก่อน จึงจะขอเพิ่มประเภทงานได้',
    alreadyPending => 'ส่งคำขอไปแล้ว รอเจ้าหน้าที่ตรวจ',
    incomplete => 'ยังส่งข้อมูลไม่ครบ ส่งรายการที่เหลือแล้วกดส่งคำขออีกครั้ง',
  };
}

/// The POST was refused with one of [WorkUpgradeRefusal]'s codes.
class WorkUpgradeRefusedException implements Exception {
  const WorkUpgradeRefusedException(this.refusal);

  final WorkUpgradeRefusal refusal;

  @override
  String toString() => refusal.message;
}
