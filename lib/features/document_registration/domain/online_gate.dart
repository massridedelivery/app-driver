import 'document_reupload.dart';
import 'models/registration_status.dart';

/// Why a required document keeps the driver offline.
enum GateDocState {
  /// Never sent: the driver can send it.
  missing,

  /// Sent back by the office: the driver sends it again.
  rejected,

  /// Sent, waiting for the office: nothing to do but wait.
  pending,
}

/// A required document that isn't approved, as POST /api/driver/online counts
/// it. [type] is null for a document type this app has no screen for: it is
/// listed by the server's [label] and sent through the generic upload as
/// [apiType].
typedef GateDoc = ({
  String apiType,
  DocumentType? type,
  String label,
  GateDocState state,
  String? reason,
});

/// One entry of registration/status `documents`, in the server's order.
typedef ServerDoc = ({
  String apiType,
  DocumentType? type,
  String label,
  bool required,
  bool uploaded,
  String? status,
  String? reason,
});

/// The vehicle fields of `missing_profile`: the ข้อมูลรถ form.
const vehicleProfileFields = {
  'vehicle_plate',
  'vehicle_province',
  'vehicle_color',
};

/// GET /api/driver/registration/status, read once.
///
/// The server decides what each driver needs from the office's switches
/// (ตั้งค่าระบบ → เอกสารคนขับ) and the kind of work, so the app reads
/// `required` here instead of deciding it from the tier.
class ServerChecklist {
  const ServerChecklist({
    this.isVerified = false,
    this.tier,
    this.documents = const [],
    this.missingDocuments = const {},
    this.missingProfile = const {},
    this.submittedAt,
  });

  factory ServerChecklist.fromJson(Map<String, dynamic> json) {
    Set<String> strings(Object? v) => {
      for (final s in v is List ? v : const []) '$s',
    };
    final docs = json['documents'];
    return ServerChecklist(
      isVerified: json['is_verified'] == true,
      tier: KycTier.fromApi(json['kyc_tier']?.toString()),
      documents: [
        for (final d in docs is List ? docs : const [])
          if (d is Map && '${d['type'] ?? ''}'.isNotEmpty) _serverDoc(d),
      ],
      missingDocuments: strings(json['missing_documents']),
      missingProfile: strings(json['missing_profile']),
      submittedAt: DateTime.tryParse('${json['submitted_at'] ?? ''}'),
    );
  }

  final bool isVerified;

  /// The kind of work the server decided the documents by (`kyc_tier`); null
  /// until the driver's pick is saved there.
  final KycTier? tier;
  final List<ServerDoc> documents;

  /// Required types not sent, or sent back. A pending upload is not here,
  /// though it doesn't count for going online until approved.
  final Set<String> missingDocuments;

  /// Empty fields by JSON name (first_name, …, vehicle_plate, …).
  final Set<String> missingProfile;

  /// When the application was handed in (`submitted_at`); null until then.
  final DateTime? submittedAt;

  /// Whether the server asks [type] of this driver; null when it doesn't
  /// list the type at all.
  bool? requires(DocumentType type) {
    for (final d in documents) {
      if (d.type == type) return d.required;
    }
    return null;
  }

  /// Nothing the server needs is missing: documents, name and birth date,
  /// the vehicle. Consent and the submit itself are left out, which is
  /// `can_submit` before the consent screen sends them.
  bool get readyToSubmit => missingDocuments.isEmpty && missingProfile.isEmpty;

  /// The ข้อมูลรถ fields still empty.
  Set<String> get missingVehicleFields =>
      missingProfile.intersection(vehicleProfileFields);

  /// Something a verified driver must fill in before they're let online: a
  /// document never sent or sent back, or the vehicle. Name and birth date
  /// are not asked at go-online, so they don't count.
  bool get needsUpdate =>
      missingDocuments.isNotEmpty || missingVehicleFields.isNotEmpty;

  /// Required types this app has no step for (a document the office added
  /// later): shown by the server's label, sent through the generic upload.
  List<ServerDoc> get extraRequired => [
    for (final d in documents)
      if (d.type == null && d.required) d,
  ];

  /// Every required document that isn't approved.
  List<GateDoc> get blockers => [
    for (final d in documents)
      if (d.required && d.status != 'approved') _gateDoc(d),
  ];
}

/// The documents that keep the driver offline, from a registration/status
/// answer. Empty when every required document is approved: the gate then
/// refused because no vehicle type is enabled.
List<GateDoc> onlineBlockers(Map<String, dynamic> status) =>
    ServerChecklist.fromJson(status).blockers;

/// Plate, province and colour, by the names the ข้อมูลรถ form uses.
String vehicleFieldLabel(String field) => switch (field) {
  'vehicle_plate' => 'เลขทะเบียนรถ',
  'vehicle_province' => 'จังหวัด',
  'vehicle_color' => 'สีรถ',
  _ => field,
};

/// Name and birth date, by the names the ข้อมูลส่วนตัว form uses.
String profileFieldLabel(String field) => switch (field) {
  'first_name' => 'ชื่อ',
  'last_name' => 'นามสกุล',
  'date_of_birth' => 'วันเกิด',
  _ => field,
};

/// Where a [SubmitGap] is filled in.
enum SubmitGapKind { profile, vehicle, document }

/// One thing registration/status still misses, as the checklist names it.
/// [type] is null for a document this app has no step for: it is sent
/// through the generic upload as [apiType].
typedef SubmitGap = ({
  String key,
  String label,
  SubmitGapKind kind,
  DocumentType? type,
  String? apiType,
});

/// What keeps `can_submit` false besides the consent, in the checklist's
/// words: the personal fields, the vehicle fields, then each document. Shown
/// when every row looks done but the server still says no, so the driver is
/// never left with a dead "ดำเนินการต่อ" and nothing to tap.
List<SubmitGap> submitGaps(ServerChecklist server) {
  final profile = [
    for (final f in server.missingProfile)
      if (!vehicleProfileFields.contains(f)) profileFieldLabel(f),
  ];
  final vehicle = [
    for (final f in vehicleProfileFields)
      if (server.missingProfile.contains(f)) vehicleFieldLabel(f),
  ];
  ServerDoc? listed(String apiType) {
    for (final d in server.documents) {
      if (d.apiType == apiType) return d;
    }
    return null;
  }

  return [
    if (profile.isNotEmpty)
      (
        key: 'profile',
        label: 'ข้อมูลส่วนตัว: ${profile.join(', ')}',
        kind: SubmitGapKind.profile,
        type: null,
        apiType: null,
      ),
    if (vehicle.isNotEmpty)
      (
        key: 'vehicle',
        label: 'ข้อมูลรถ: ${vehicle.join(', ')}',
        kind: SubmitGapKind.vehicle,
        type: null,
        apiType: null,
      ),
    for (final apiType in server.missingDocuments)
      (
        key: apiType,
        label:
            listed(apiType)?.label ??
            switch (documentTypeFromApi(apiType)) {
              final t? => documentTitle(t),
              null => apiType,
            },
        kind: SubmitGapKind.document,
        type: documentTypeFromApi(apiType),
        apiType: apiType,
      ),
  ];
}

ServerDoc _serverDoc(Map d) {
  final apiType = '${d['type']}';
  final type = documentTypeFromApi(apiType);
  final label = '${d['label'] ?? ''}'.trim();
  final reason = '${d['rejection_reason'] ?? ''}'.trim();
  final status = d['status'];
  return (
    apiType: apiType,
    type: type,
    label: type != null
        ? documentTitle(type)
        : (label.isEmpty ? apiType : label),
    required: d['required'] == true,
    uploaded: d['uploaded'] == true,
    status: status is String && status.isNotEmpty ? status : null,
    reason: reason.isEmpty ? null : reason,
  );
}

GateDoc _gateDoc(ServerDoc d) {
  final state = !d.uploaded || d.status == null
      ? GateDocState.missing
      : d.status == 'pending'
      ? GateDocState.pending
      : GateDocState.rejected;
  return (
    apiType: d.apiType,
    type: d.type,
    label: d.label,
    state: state,
    reason: state == GateDocState.rejected ? d.reason : null,
  );
}
