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
