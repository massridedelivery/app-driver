import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:massdrive/features/document_registration/domain/tier_lock.dart';
import 'package:massdrive/core/constants/media_category.dart';
import 'package:massdrive/core/utils/friendly_error.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../dependency_injection.dart';
import '../../../profile/domain/profile_updates.dart';
import '../../../profile/presentation/controllers/profile_controller.dart';
import '../../domain/models/bank_account_info.dart';
import '../../domain/models/driver_profile_info.dart';
import '../../domain/models/profile_photo_error.dart';
import '../../domain/models/profile_update_error.dart';
import '../../domain/models/registration_status.dart';
import '../../domain/models/vehicle_info.dart';
import '../../domain/models/driver_document_model.dart';
import '../../domain/document_photo.dart';
import '../../domain/document_reupload.dart';
import '../../domain/online_gate.dart';
import 'rejected_documents_provider.dart';
import '../../domain/repositories/document_registration_repository.dart';
import '../states/registration_state.dart';

part 'registration_controller.g.dart';

@riverpod
class RegistrationController extends _$RegistrationController {
  late final DocumentRegistrationRepository _repository;

  /// The last upload failed because the backend found the file too large
  /// (`file_too_large`): the screen drops the photo so it is taken again.
  bool lastUploadTooLarge = false;

  @override
  RegistrationState build() {
    _repository = getIt<DocumentRegistrationRepository>();
    // A `work_upgrade` approval (or a document review) changed kyc_tier and
    // what registration/status asks: re-read it if it has been read.
    void reread() {
      if (ref.mounted && state.server != null) {
        unawaited(refreshServerChecklist());
      }
    }

    ProfileUpdates.instance.addListener(reread);
    ref.onDispose(() => ProfileUpdates.instance.removeListener(reread));
    return const RegistrationState();
  }

  /// The tier read back from the profile once; after that the driver's own
  /// back press (tier null) is not undone by a later fetch.
  bool _tierRestored = false;

  void setTier(KycTier? tier) {
    if (state.isTierLocked) return;
    // Only the tier changes. Everything fetched from the backend (document
    // statuses, payout, profile) still holds whichever tier the driver picks,
    // and the checklist doesn't re-fetch when the tier is switched in place.
    state = tier == null
        ? state.copyWith(clearSelectedTier: true)
        : state.copyWith(selectedTier: tier);
    // The back office shows it ("สมัครงาน") and the backend decides the
    // documents by it. Best effort here; the submit sends it again.
    // The requirements change with it: read them again once it's saved.
    if (tier != null) {
      unawaited(
        _saveTier(tier).then((saved) {
          if (saved) return refreshServerChecklist();
        }),
      );
    }
  }

  /// Re-reads registration/status alone (after the tier is saved). A failed
  /// read keeps the last one.
  Future<void> refreshServerChecklist() async {
    try {
      final server = await _repository.fetchServerChecklist();
      if (!ref.mounted) return;
      state = state.copyWith(server: server);
    } catch (e) {
      debugPrint('RegistrationController: registration status: $e');
    }
  }

  Future<bool> _saveTier(KycTier tier) async {
    try {
      await _repository.saveKycTier(tier);
      return true;
    } catch (e) {
      if (isTierLockedError(e)) {
        _onTierLocked();
        return false;
      }
      debugPrint('RegistrationController: kyc_tier not saved: $e');
      return false;
    }
  }

  /// The server keeps the kind of work the application went with: show that
  /// one again, lock the pick, and let the screen open เพิ่มประเภทงาน.
  void _onTierLocked() {
    if (!ref.mounted) return;
    final kept = state.server?.tier;
    state = state.copyWith(
      selectedTier: kept,
      tierLockedByServer: true,
      tierLockedNotices: state.tierLockedNotices + 1,
    );
    unawaited(refreshServerChecklist());
  }

  Future<void> fetchStatus() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final statusInfo = await _repository.fetchRegistrationStatus();
      final docList = await _repository.fetchDocuments();
      final activePayout = await _repository.fetchPayoutMethod();
      
      final profileNotifier = ref.read(profileControllerProvider.notifier);
      await profileNotifier.fetchProfile();
      final profile = ref.read(profileControllerProvider).profile;

      // One row per doc_type: the backend returns only each type's newest
      // upload, so this is a lookup by type — nothing to group or pick.
      final Map<DocumentType, DriverDocumentModel> remoteDocs = {};
      for (final doc in docList) {
        final type = documentTypeFromApi(doc.docType);
        if (type != null) {
          remoteDocs[type] = doc;
        }
      }

      // Step 1 = first name + last name + date of birth (mirrors the backend's
      // registration/status `missing_profile`; submit stays blocked until all
      // three are set). Read the fields directly — no splitting full_name.
      final profileInfo = profile == null
          ? null
          : DriverProfileInfo(
              firstName: profile.firstName ?? '',
              lastName: profile.lastName ?? '',
              dateOfBirth: DriverProfileInfo.parseApiDate(profile.dateOfBirth),
              email: profile.email ?? '',
            );
      final isProfileComplete = profileInfo?.isComplete ?? false;

      final isProfilePhotoComplete = remoteDocs[DocumentType.profilePhoto]?.status == 'approved' ||
          remoteDocs[DocumentType.profilePhoto]?.status == 'pending';

      final isIdCardComplete = remoteDocs[DocumentType.idCard]?.status == 'approved' ||
          remoteDocs[DocumentType.idCard]?.status == 'pending';

      final isDrivingLicenseComplete = remoteDocs[DocumentType.drivingLicense]?.status == 'approved' ||
          remoteDocs[DocumentType.drivingLicense]?.status == 'pending';

      final isPublicDrivingLicenseComplete = remoteDocs[DocumentType.publicDrivingLicense]?.status == 'approved' ||
          remoteDocs[DocumentType.publicDrivingLicense]?.status == 'pending';

      final isVehicleRegistrationComplete = remoteDocs[DocumentType.vehicleRegistration]?.status == 'approved' ||
          remoteDocs[DocumentType.vehicleRegistration]?.status == 'pending';

      final isInsuranceComplete = remoteDocs[DocumentType.insurance]?.status == 'approved' ||
          remoteDocs[DocumentType.insurance]?.status == 'pending';

      final isBankAccountComplete = state.isBankAccountComplete ||
          remoteDocs[DocumentType.bankPassbook]?.status == 'approved' ||
          remoteDocs[DocumentType.bankPassbook]?.status == 'pending';

      final isVehiclePhotoComplete = state.isVehiclePhotoComplete ||
          remoteDocs[DocumentType.vehiclePhoto]?.status == 'approved' ||
          remoteDocs[DocumentType.vehiclePhoto]?.status == 'pending';

      final savedVehicle = profile != null && profile.vehiclePlate != null
          ? VehicleInfo(
              vehicleType: 'motorcycle',
              model: profile.vehicleModel ?? '',
              year: profile.vehicleYear ?? 0,
              licensePlate: profile.vehiclePlate ?? '',
              province: profile.vehicleProvince ?? '',
              color: profile.vehicleColor ?? '',
            )
          : null;
      // Plate, province and colour, plus the registration book. A driver who
      // saved only a plate (older app) is asked to finish this step again.
      final isVehicleInfoComplete = isVehicleStepComplete(
        saved: savedVehicle,
        registrationBookUploaded: isVehicleRegistrationComplete,
      );

      // What the server's rule asks of this driver (the office's switches,
      // the kind of work): which steps are required, and — for a verified
      // driver, whose screen lists only what is still to do — the required
      // documents never sent, which have no row of their own.
      ServerChecklist? server;
      try {
        server = await _repository.fetchServerChecklist();
      } catch (e) {
        debugPrint('RegistrationController: registration status: $e');
      }
      final missing = <DocumentType>{
        for (final t in server?.missingDocuments ?? const <String>{})
          if (documentTypeFromApi(t) case final type?) type,
      };

      // The kind of work chosen before (this or another install): skip the
      // picker. Once only, so going back to the picker sticks.
      final savedTier = _tierRestored
          ? null
          : KycTier.fromApi(profile?.kycTier);
      _tierRestored = true;

      state = state.copyWith(
        isLoading: false,
        selectedTier: state.selectedTier ?? savedTier,
        missingDocuments: missing,
        server: server,
        overallStatus: statusInfo.status,
        remoteDocuments: remoteDocs,
        isProfileComplete: isProfileComplete,
        isProfilePhotoComplete: isProfilePhotoComplete,
        isIdCardComplete: isIdCardComplete,
        isDrivingLicenseComplete: isDrivingLicenseComplete,
        isPublicDrivingLicenseComplete: isPublicDrivingLicenseComplete,
        isVehicleInfoComplete: isVehicleInfoComplete,
        isVehiclePhotoComplete: isVehiclePhotoComplete,
        isInsuranceComplete: isInsuranceComplete,
        isBankAccountComplete: isBankAccountComplete,
        bankAccountInfo: activePayout ?? state.bankAccountInfo,
        profileInfo: profileInfo,
        vehicleInfo: savedVehicle,
      );
      // The home banner shows what is still sent back.
      ref.invalidate(reuploadDocumentsProvider);
      ref.invalidate(serverChecklistProvider);
      ref.invalidate(workUpgradeProvider);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: friendlyErrorMessage(e));
    }
  }

  /// Save Step 1. Returns null on success, or a [ProfileUpdateError] the form
  /// shows under the offending field (400) or as a general message (409 lock,
  /// network failure).
  Future<ProfileUpdateError?> updateProfile(DriverProfileInfo info) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repository.updateProfile(info);
      state = state.copyWith(
        isLoading: false,
        isProfileComplete: info.isComplete,
        profileInfo: info,
      );
      await fetchStatus();
      return null;
    } catch (e) {
      final error = ProfileUpdateError.from(e);
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return error;
    }
  }

  /// [docTypeOverride]: a type this app has no step for, sent as is; [type]
  /// is then only a placeholder and nothing is cached under it.
  Future<bool> uploadDocument(
    File file,
    DocumentType type, {
    String? docNumber,
    DateTime? expiryDate,
    String? docTypeOverride,
  }) async {
    lastUploadTooLarge = false;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      // Everything uploaded here is a driver verification document, including
      // the profile photo — it is registered as the `selfie` doc_type via
      // POST /api/driver/documents (SCRUM-16 §III). Its binary therefore has to
      // live in the private `driver_doc` category like every other document.
      // Sending it as `avatar` produced an `avatar/...` file_key that the
      // document endpoint rejects with 422, and capped it at the avatar
      // category's 2 MB instead of the 5 MB documents are allowed.
      const category = MediaCategory.driverDoc;

      final row = await _repository.uploadDocument(
        file,
        type,
        category: category,
        docNumber: docNumber,
        expiryDate: expiryDate,
        docTypeOverride: docTypeOverride,
      );
      if (docTypeOverride != null) {
        await fetchStatus();
        return true;
      }

      final updatedDocs = Map<DocumentType, String>.from(
        state.uploadedDocuments,
      );
      updatedDocs[type] = file.path;

      state = state.copyWith(
        uploadedDocuments: updatedDocs,
        remoteDocuments: _withRegistered(type, row),
      );

      await fetchStatus();
      return true;
    } catch (e) {
      lastUploadTooLarge = e is DocumentFileTooLargeException;
      state = state.copyWith(
        isLoading: false,
        errorMessage: type == DocumentType.profilePhoto
            ? profilePhotoUploadError(e)
            : friendlyErrorMessage(e),
      );
      return false;
    }
  }

  /// The documents with [row] — what POST /api/driver/documents returned —
  /// in place of [type]'s old row, so a re-uploaded document shows
  /// "รอตรวจสอบ" at once instead of staying red until the list is read again.
  Map<DocumentType, DriverDocumentModel> _withRegistered(
    DocumentType type,
    DriverDocumentModel row,
  ) {
    final registered = row.status.isNotEmpty
        ? row
        : DriverDocumentModel(
            id: row.id,
            docType: row.docType,
            imageUrl: row.imageUrl,
            status: 'pending',
            docNumber: row.docNumber,
            uploadedAt: row.uploadedAt,
          );
    // The home banner turns from "ต้องอัปโหลดใหม่" to "รอตรวจสอบ" now too.
    ref.invalidate(reuploadDocumentsProvider);
    ref.invalidate(serverChecklistProvider);
    ref.invalidate(workUpgradeProvider);
    return {...state.remoteDocuments, type: registered};
  }

  /// Saves only the vehicle fields going online asked for (plate, province,
  /// colour; model and year if changed). No book: it is a document of its
  /// own. Returns false and sets [RegistrationState.errorMessage] on failure.
  Future<bool> saveVehicleDetailsFix(VehicleInfo info) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final fields = info.toDetailsFix(state.vehicleInfo);
      if (fields.isNotEmpty) await _repository.updateVehicleFields(fields);
      state = state.copyWith(isLoading: false, vehicleInfo: info);
      unawaited(fetchStatus());
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: friendlyErrorMessage(e),
      );
      return false;
    }
  }

  Future<bool> submitVehicleDetails(
    VehicleInfo info,
    File? greenBookFile, {
    DateTime? registrationExpiry,
  }) async {
    lastUploadTooLarge = false;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      if (greenBookFile != null) {
        final row = await _repository.uploadDocument(
          greenBookFile,
          DocumentType.vehicleRegistration,
          category: MediaCategory.driverDoc,
          docNumber: info.licensePlate,
          expiryDate: registrationExpiry,
        );
        state = state.copyWith(
          remoteDocuments: _withRegistered(
            DocumentType.vehicleRegistration,
            row,
          ),
        );
      }
      await _repository.submitVehicleDetails(info);

      final updatedDocs = Map<DocumentType, String>.from(
        state.uploadedDocuments,
      );
      if (greenBookFile != null) {
        updatedDocs[DocumentType.vehicleRegistration] = greenBookFile.path;
      }

      state = state.copyWith(
        isVehicleInfoComplete: true,
        vehicleInfo: info,
        uploadedDocuments: updatedDocs,
      );

      await fetchStatus();
      return true;
    } catch (e) {
      lastUploadTooLarge = e is DocumentFileTooLargeException;
      state = state.copyWith(isLoading: false, errorMessage: friendlyErrorMessage(e));
      return false;
    }
  }

  Future<bool> submitBankDetails(
    BankAccountInfo info,
    File? passbookFile,
  ) async {
    lastUploadTooLarge = false;
    if (passbookFile == null) {
      final remoteDoc = state.remoteDocuments[DocumentType.bankPassbook];
      if (remoteDoc == null || remoteDoc.imageUrl.isEmpty) {
        state = state.copyWith(errorMessage: 'กรุณาอัปโหลดรูปภาพก่อนบันทึก');
        return false;
      }
    }
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      if (passbookFile != null) {
        await _repository.submitBankPayoutDetails(info, passbookFile);
      } else {
        await _repository.submitBankDetails(info);
      }

      final updatedDocs = Map<DocumentType, String>.from(
        state.uploadedDocuments,
      );
      if (passbookFile != null) {
        updatedDocs[DocumentType.bankPassbook] = passbookFile.path;
      }

      state = state.copyWith(
        isBankAccountComplete: true,
        bankAccountInfo: info,
        uploadedDocuments: updatedDocs,
      );

      await fetchStatus();
      return true;
    } catch (e) {
      lastUploadTooLarge = e is DocumentFileTooLargeException;
      state = state.copyWith(isLoading: false, errorMessage: friendlyErrorMessage(e));
      return false;
    }
  }

  Future<bool> submitApplication(bool consent) async {
    if (!state.isAllStepsExceptConsentCompleted) {
      state = state.copyWith(
        errorMessage: 'Please complete all previous steps first.',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      // The tier goes along with the application, even if saving it when
      // it was picked failed (offline).
      final tier = state.selectedTier;
      if (tier != null) await _saveTier(tier);
      await _repository.submitFinalConsent(consent);
      state = state.copyWith(
        isConsentGiven: true,
        overallStatus: RegistrationStateStatus.inReview,
      );
      await fetchStatus();
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: friendlyErrorMessage(e));
      // The server may have refused for something the checklist didn't show
      // (its list was made before the tier was saved): read it again, so the
      // checklist says what is missing.
      unawaited(refreshServerChecklist());
      return false;
    }
  }
}
