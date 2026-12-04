import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../domain/document_reupload.dart';
import '../../domain/models/registration_status.dart';

/// Opens where [type] is (re)uploaded: the vehicle and bank steps are forms
/// that carry their document, the rest is the plain upload screen.
void openDocumentUpload(BuildContext context, DocumentType type) =>
    openDocumentUploadWith(GoRouter.of(context), type);

/// [openDocumentUpload] with the router taken beforehand, for a caller that
/// closes its own sheet first (its context is gone by the time it pushes).
void openDocumentUploadWith(GoRouter router, DocumentType type) {
  switch (type) {
    case DocumentType.vehicleRegistration:
      router.push('/document-registration/vehicle-info');
    case DocumentType.bankPassbook:
      router.push('/document-registration/bank-account');
    default:
      router.push(
        '/document-registration/upload-document',
        extra: {
          'type': type,
          'title': type == DocumentType.insurance
              ? 'พ.ร.บ. / ประกัน'
              : documentTitle(type),
        },
      );
  }
}

/// The generic photo upload for a document type this app has no step for
/// ([apiType], shown as the server's [label]).
void openGenericDocumentUpload(
  BuildContext context, {
  required String apiType,
  required String label,
}) => openGenericDocumentUploadWith(
  GoRouter.of(context),
  apiType: apiType,
  label: label,
);

void openGenericDocumentUploadWith(
  GoRouter router, {
  required String apiType,
  required String label,
}) => router.push(
  '/document-registration/upload-document',
  extra: {
    // A placeholder: the screen sends [apiType] and caches nothing under it.
    'type': DocumentType.vehiclePhoto,
    'title': label,
    'apiType': apiType,
  },
);

/// The ข้อมูลรถ form to fill in what going online needs ([missing]: the
/// `missing_profile` vehicle fields, highlighted). Plate, province and colour
/// only; the book is a document of its own. Completes with true once saved.
Future<bool> openVehicleDetailsFix(
  GoRouter router, {
  Set<String> missing = const {},
}) async =>
    await router.push<bool>(
      '/document-registration/vehicle-info',
      extra: {'fix': true, 'missing': missing},
    ) ==
    true;
