import 'package:massdrive/features/document_registration/domain/models/bank_account_info.dart';
import 'package:massdrive/features/document_registration/domain/models/driver_profile_info.dart';
import 'package:massdrive/features/document_registration/domain/models/vehicle_info.dart';
import 'package:massdrive/features/document_registration/domain/models/driver_document_model.dart';

import '../../domain/models/registration_status.dart';
import '../../domain/online_gate.dart';

class RegistrationState {
  final bool isLoading;
  final String? errorMessage;

  // Step 1
  final bool isProfileComplete;

  // Step 2
  final bool isProfilePhotoComplete;

  // Step 3
  final bool isIdCardComplete;

  // Step 4
  final bool isDrivingLicenseComplete;

  final bool isPublicDrivingLicenseComplete;

  // Step 5
  final bool isVehicleInfoComplete;

  // Step 6
  final bool isVehiclePhotoComplete;

  // Step 7
  final bool isInsuranceComplete;

  // Step 8
  final bool isBankAccountComplete;

  // Step 9
  final bool isConsentGiven;

  final KycTier? selectedTier;
  final RegistrationStateStatus overallStatus;

  // Persisted Form Data
  final DriverProfileInfo? profileInfo;
  final VehicleInfo? vehicleInfo;
  final BankAccountInfo? bankAccountInfo;
  final Map<DocumentType, String> uploadedDocuments;
  final Map<DocumentType, DriverDocumentModel> remoteDocuments;

  /// Required documents never sent (GET /api/driver/registration/status
  /// `missing_documents`). Read for a verified driver, whose screen lists
  /// only what is still to do: a type with no upload has no row otherwise.
  final Set<DocumentType> missingDocuments;

  /// GET /api/driver/registration/status as last read; null until read or
  /// when it couldn't be. It says which documents this driver must give
  /// (the office's switches and the kind of work), so it, not the tier,
  /// decides which steps are required.
  final ServerChecklist? server;

  /// The server refused a change of the kind of work (409 `tier_locked`,
  /// BE v1.6.30): the application went out already (perhaps from another
  /// phone), so the pick stays as it is.
  final bool tierLockedByServer;

  /// Counts those refusals, so the screen reacts to each one (opens
  /// เพิ่มประเภทงาน) and not to a rebuild.
  final int tierLockedNotices;

  const RegistrationState({
    this.isLoading = false,
    this.errorMessage,
    this.isProfileComplete = false,
    this.isProfilePhotoComplete = false,
    this.isIdCardComplete = false,
    this.isDrivingLicenseComplete = false,
    this.isPublicDrivingLicenseComplete = false,
    this.isVehicleInfoComplete = false,
    this.isVehiclePhotoComplete = false,
    this.isInsuranceComplete = false,
    this.isBankAccountComplete = false,
    this.isConsentGiven = false,
    this.selectedTier,
    this.overallStatus = RegistrationStateStatus.pending,
    this.profileInfo,
    this.vehicleInfo,
    this.bankAccountInfo,
    this.uploadedDocuments = const {},
    this.remoteDocuments = const {},
    this.missingDocuments = const {},
    this.server,
    this.tierLockedByServer = false,
    this.tierLockedNotices = 0,
  });

  /// Whether [type] is a required step: the server's `required` once read,
  /// else what the kind of work asked for before the server said.
  ///
  /// The server leaves the public transport licence out of its list when it
  /// doesn't ask it (food riders, or the office switched it off for
  /// passengers). A licence not in a list made for this very kind of work is
  /// not required; a list made before the pick was saved there says nothing.
  bool isRequired(DocumentType type) {
    final listed = server?.requires(type);
    if (listed != null) return listed;
    if (type == DocumentType.publicDrivingLicense &&
        selectedTier != null &&
        server?.tier == selectedTier &&
        server!.documents.isNotEmpty) {
      return false;
    }
    return switch (type) {
      DocumentType.publicDrivingLicense ||
      DocumentType.insurance => selectedTier != KycTier.food,
      _ => true,
    };
  }

  /// The application went to the office with this kind of work: the
  /// documents it is reviewed by follow it, so the driver can't pick another
  /// one here. Adding work later goes through เพิ่มประเภทงาน.
  bool get isTierLocked =>
      selectedTier != null &&
      (isConsentGiven || server?.submittedAt != null || tierLockedByServer);

  bool get isAllStepsExceptConsentCompleted {
    if (selectedTier == null) return false;

    // Core always required
    if (!isProfileComplete ||
        !isIdCardComplete ||
        !isBankAccountComplete ||
        !isProfilePhotoComplete ||
        !isDrivingLicenseComplete) {
      return false;
    }

    // Every kind of work gives the vehicle (plate, province, colour and the
    // book) and its photo, as passenger drivers always have.
    if (!isVehicleInfoComplete || !isVehiclePhotoComplete) return false;

    // The public licence (passengers only) and the insurance follow the
    // server: the office switches them per kind of work.
    if (isRequired(DocumentType.publicDrivingLicense) &&
        !isPublicDrivingLicenseComplete) {
      return false;
    }
    if (isRequired(DocumentType.insurance) && !isInsuranceComplete) {
      return false;
    }

    // And the server has nothing missing: `can_submit` before the consent
    // screen sends the consent (a document the app has no step for counts
    // here too).
    return server?.readyToSubmit ?? true;
  }

  RegistrationState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool? isProfileComplete,
    bool? isProfilePhotoComplete,
    bool? isIdCardComplete,
    bool? isDrivingLicenseComplete,
    bool? isPublicDrivingLicenseComplete,
    bool? isVehicleInfoComplete,
    bool? isVehiclePhotoComplete,
    bool? isInsuranceComplete,
    bool? isBankAccountComplete,
    bool? isConsentGiven,
    KycTier? selectedTier,
    // copyWith can't null a field through `??`, so clearing the tier (back to
    // tier selection) needs an explicit flag.
    bool clearSelectedTier = false,
    RegistrationStateStatus? overallStatus,
    DriverProfileInfo? profileInfo,
    VehicleInfo? vehicleInfo,
    BankAccountInfo? bankAccountInfo,
    Map<DocumentType, String>? uploadedDocuments,
    Map<DocumentType, DriverDocumentModel>? remoteDocuments,
    Set<DocumentType>? missingDocuments,
    ServerChecklist? server,
    bool? tierLockedByServer,
    int? tierLockedNotices,
  }) {
    return RegistrationState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage ?? this.errorMessage,
      isProfileComplete: isProfileComplete ?? this.isProfileComplete,
      isProfilePhotoComplete:
          isProfilePhotoComplete ?? this.isProfilePhotoComplete,
      isIdCardComplete: isIdCardComplete ?? this.isIdCardComplete,
      isDrivingLicenseComplete:
          isDrivingLicenseComplete ?? this.isDrivingLicenseComplete,
      isPublicDrivingLicenseComplete:
          isPublicDrivingLicenseComplete ?? this.isPublicDrivingLicenseComplete,
      isVehicleInfoComplete:
          isVehicleInfoComplete ?? this.isVehicleInfoComplete,
      isVehiclePhotoComplete:
          isVehiclePhotoComplete ?? this.isVehiclePhotoComplete,
      isInsuranceComplete: isInsuranceComplete ?? this.isInsuranceComplete,
      isBankAccountComplete:
          isBankAccountComplete ?? this.isBankAccountComplete,
      isConsentGiven: isConsentGiven ?? this.isConsentGiven,
      selectedTier: clearSelectedTier
          ? null
          : (selectedTier ?? this.selectedTier),
      overallStatus: overallStatus ?? this.overallStatus,
      profileInfo: profileInfo ?? this.profileInfo,
      vehicleInfo: vehicleInfo ?? this.vehicleInfo,
      bankAccountInfo: bankAccountInfo ?? this.bankAccountInfo,
      uploadedDocuments: uploadedDocuments ?? this.uploadedDocuments,
      remoteDocuments: remoteDocuments ?? this.remoteDocuments,
      missingDocuments: missingDocuments ?? this.missingDocuments,
      server: server ?? this.server,
      tierLockedByServer: tierLockedByServer ?? this.tierLockedByServer,
      tierLockedNotices: tierLockedNotices ?? this.tierLockedNotices,
    );
  }
}
