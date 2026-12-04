import 'package:flutter/foundation.dart';

/// Whether a push says the driver's documents changed: a review result or a
/// request for a new copy (`document_status`), or an approved document about
/// to expire (`document_expiring`). An approved selfie becomes the driver's
/// avatar_url on the backend, and a review can flip is_verified, so the
/// profile and the document list must be read again.
bool isDocumentStatusPush(Map<String, dynamic> data) =>
    switch (data['type']?.toString()) {
      'document_status' || 'document_expiring' => true,
      _ => false,
    };

/// Whether a push says the office decided on a request to add a kind of work
/// (`work_upgrade`, `status` approved | rejected). Approved: the tier and the
/// vehicle types changed, so the profile is read again.
bool isWorkUpgradePush(Map<String, dynamic> data) =>
    data['type']?.toString() == 'work_upgrade';

/// Where a tapped `work_upgrade` push leads when it carries no `route`:
/// approved → ประเภทบริการ (the new types are there), else the request.
String workUpgradePushRoute(Map<String, dynamic> data) =>
    data['status']?.toString() == 'approved' ? '/service' : '/work-upgrade';

/// Bumped when the profile changed server-side (a `document_status` push), so
/// the profile — photo, verification — is read again without a re-login.
class ProfileUpdates extends ChangeNotifier {
  ProfileUpdates._();
  static final ProfileUpdates instance = ProfileUpdates._();

  void notifyChanged() => notifyListeners();
}
