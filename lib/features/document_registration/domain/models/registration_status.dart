enum DocumentType {
  profilePhoto,
  idCard,
  drivingLicense,
  publicDrivingLicense,
  vehicleRegistration,
  vehiclePhoto,
  insurance,
  bankPassbook,
}

/// The kind of work signed up for; the backend's `kyc_tier` (FOOD, RIDE or
/// BOTH). RIDE and BOTH need the public-transport licence.
enum KycTier {
  food('FOOD'),
  ride('RIDE'),
  both('BOTH');

  const KycTier(this.api);

  /// The value PUT /api/driver/profile takes and GET returns.
  final String api;

  /// Null for a missing or unknown value.
  static KycTier? fromApi(String? v) {
    final up = v?.trim().toUpperCase();
    for (final t in values) {
      if (t.api == up) return t;
    }
    return null;
  }
}

enum RegistrationStateStatus { pending, inReview, approved, rejected }

class RegistrationStatusInfo {
  final RegistrationStateStatus status;
  final List<String> rejectedReasons;
  final List<String> missingDocuments;

  RegistrationStatusInfo({
    required this.status,
    required this.rejectedReasons,
    required this.missingDocuments,
  });

  factory RegistrationStatusInfo.fromMap(Map<String, dynamic> map) {
    return RegistrationStatusInfo(
      status: _parseStatus(map['status']),
      rejectedReasons: List<String>.from(map['rejectedReasons'] ?? []),
      missingDocuments: List<String>.from(map['missingDocuments'] ?? []),
    );
  }

  static RegistrationStateStatus _parseStatus(String? statusStr) {
    switch (statusStr) {
      case 'in_review':
        return RegistrationStateStatus.inReview;
      case 'approved':
        return RegistrationStateStatus.approved;
      case 'rejected':
        return RegistrationStateStatus.rejected;
      case 'pending':
      default:
        return RegistrationStateStatus.pending;
    }
  }
}
