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
/// it. [type] is null for a document type this app doesn't know: it is still
/// listed, by the server's [label], without an action.
typedef GateDoc = ({
  String apiType,
  DocumentType? type,
  String label,
  GateDocState state,
  String? reason,
});

/// The documents that keep the driver offline, read from
/// GET /api/driver/registration/status: every entry of `documents` with
/// `required: true` that isn't `approved`.
///
/// The server's switches (ตั้งค่าระบบ → เอกสารคนขับ) decide `required`, so
/// this follows them. Empty when every required document is approved: the
/// gate then refused because no vehicle type is enabled.
List<GateDoc> onlineBlockers(Map<String, dynamic> status) {
  final docs = status['documents'];
  return [
    for (final d in docs is List ? docs : const [])
      if (d is Map && d['required'] == true && d['status'] != 'approved')
        _gateDoc(d),
  ];
}

GateDoc _gateDoc(Map d) {
  final apiType = '${d['type'] ?? ''}';
  final type = documentTypeFromApi(apiType);
  final uploaded = d['uploaded'] == true;
  final status = d['status'];
  final state = !uploaded || status == null
      ? GateDocState.missing
      : status == 'pending'
      ? GateDocState.pending
      : GateDocState.rejected;
  final reason = '${d['rejection_reason'] ?? ''}'.trim();
  final label = '${d['label'] ?? ''}'.trim();
  return (
    apiType: apiType,
    type: type,
    label: type != null
        ? documentTitle(type)
        : (label.isEmpty ? apiType : label),
    state: state,
    reason: state == GateDocState.rejected && reason.isNotEmpty ? reason : null,
  );
}
