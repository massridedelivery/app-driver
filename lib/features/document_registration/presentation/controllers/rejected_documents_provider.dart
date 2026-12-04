import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/document_registration/domain/document_reupload.dart';
import 'package:massdrive/features/document_registration/domain/models/driver_document_model.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/document_registration/domain/repositories/document_registration_repository.dart';
import 'package:massdrive/features/document_registration/domain/work_upgrade.dart';
import 'package:massdrive/features/profile/domain/profile_updates.dart';

/// Documents still open after the admin sent them back — rejected, or sent
/// again and waiting for review — for the home banner. Read fresh each time
/// (never kept across sessions): on home, on resume, after an upload and on a
/// document-review push ([ProfileUpdates]). A failed read shows nothing
/// rather than an error on home.
final reuploadDocumentsProvider =
    FutureProvider.autoDispose<List<ReuploadItem>>((ref) async {
      void reload() => ref.invalidateSelf();
      ProfileUpdates.instance.addListener(reload);
      ref.onDispose(() => ProfileUpdates.instance.removeListener(reload));
      try {
        final docs = await getIt<DocumentRegistrationRepository>()
            .fetchDocuments();
        return openReuploads(documentsByType(docs));
      } catch (_) {
        return const [];
      }
    });

/// GET /api/driver/documents keyed by type. The backend returns one row per
/// doc_type (the newest upload), so this is a lookup, not a pick.
Map<DocumentType, DriverDocumentModel> documentsByType(
  Iterable<DriverDocumentModel> docs,
) => {
  for (final d in docs)
    if (documentTypeFromApi(d.docType) case final type?) type: d,
};

/// GET /api/driver/registration/status for home: what the server's rule
/// still asks of this driver, so a verified driver is told before going
/// online is refused ("อัปเดตข้อมูลก่อนรับงาน"). The office can switch a
/// document on at any time, so it is read on home, on resume and on a
/// document-review push. A failed read is null: no banner.
final serverChecklistProvider = FutureProvider.autoDispose<ServerChecklist?>((
  ref,
) async {
  void reload() => ref.invalidateSelf();
  ProfileUpdates.instance.addListener(reload);
  ref.onDispose(() => ProfileUpdates.instance.removeListener(reload));
  try {
    return await getIt<DocumentRegistrationRepository>().fetchServerChecklist();
  } catch (_) {
    return null;
  }
});

/// GET /api/driver/work-upgrade: the kind of work a verified driver can add
/// and what it asks. Read again after an upload and on a review push
/// ([ProfileUpdates]). Null (nothing offered) when there is nothing to add,
/// the backend has no such route yet, or the read failed.
final workUpgradeProvider = FutureProvider.autoDispose<WorkUpgrade?>((
  ref,
) async {
  void reload() => ref.invalidateSelf();
  ProfileUpdates.instance.addListener(reload);
  ref.onDispose(() => ProfileUpdates.instance.removeListener(reload));
  try {
    return await getIt<DocumentRegistrationRepository>().fetchWorkUpgrade();
  } catch (_) {
    return null;
  }
});

/// Sends the request (POST /api/driver/work-upgrade). A provider so a test
/// can stand in for the backend.
final requestWorkUpgradeProvider =
    Provider<Future<WorkUpgrade?> Function(KycTier target)>(
      (ref) => getIt<DocumentRegistrationRepository>().requestWorkUpgrade,
    );
