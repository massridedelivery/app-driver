import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:massdrive/core/constants/media_category.dart';
import '../../domain/models/bank_account_info.dart';
import '../../domain/models/driver_profile_info.dart';
import '../../domain/models/registration_status.dart';
import '../../domain/models/vehicle_info.dart';
import '../../domain/models/driver_document_model.dart';
import '../../domain/online_gate.dart';
import '../../domain/work_upgrade.dart';
import '../../domain/repositories/document_registration_repository.dart';
import '../sources/document_registration_api.dart';
import '../../../profile/data/sources/profile_api_service.dart';

@LazySingleton(as: DocumentRegistrationRepository)
class DocumentRegistrationRepositoryImpl
    implements DocumentRegistrationRepository {
  final DocumentRegistrationApi _api;
  final ProfileApiService _profileApi;

  DocumentRegistrationRepositoryImpl(this._api, this._profileApi);

  @override
  Future<void> updateProfile(DriverProfileInfo info) async {
    // Step 1 sends first/last name + date of birth; the backend composes
    // full_name itself. Email goes along only when filled. No phone or
    // emergency contact: PUT /api/driver/profile ignores both (v1.6.26) —
    // the phone changes only through OTP (/auth/phone/send + verify).
    await _profileApi.updateProfile({
      "first_name": info.firstName.trim(),
      "last_name": info.lastName.trim(),
      if (info.dateOfBirth != null)
        "date_of_birth": DriverProfileInfo.formatApiDate(info.dateOfBirth!),
      if (info.email.trim().isNotEmpty) "email": info.email.trim(),
    });
  }

  @override
  Future<DriverDocumentModel> uploadDocument(
    File file,
    DocumentType type, {
    MediaCategory category = MediaCategory.driverDoc,
    String? docNumber,
    String? docTypeOverride,
    DateTime? expiryDate,
  }) async {
    final response = await _api.uploadDocument(
      file,
      type,
      category: category,
      docNumber: docNumber,
      docTypeOverride: docTypeOverride,
      expiryDate: expiryDate,
    );
    return DriverDocumentModel.fromJson(response);
  }

  @override
  Future<List<DriverDocumentModel>> fetchDocuments() async {
    final list = await _api.fetchDocuments();
    return list
        .map((e) => DriverDocumentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ServerChecklist> fetchServerChecklist() async =>
      ServerChecklist.fromJson(await _api.fetchRegistrationChecklist());

  @override
  Future<WorkUpgrade?> fetchWorkUpgrade() async {
    final json = await _api.fetchWorkUpgrade();
    return json == null ? null : WorkUpgrade.fromJson(json);
  }

  @override
  Future<WorkUpgrade?> requestWorkUpgrade(KycTier target) async {
    final json = await _api.requestWorkUpgrade(target.api);
    return json == null ? null : WorkUpgrade.fromJson(json);
  }

  @override
  Future<String> getTemporaryViewUrl(String fileKey) async {
    return await _api.getTemporaryViewUrl(fileKey);
  }

  @override
  Future<void> saveKycTier(KycTier tier) async {
    await _profileApi.updateProfile({'kyc_tier': tier.api});
  }

  @override
  Future<void> submitVehicleDetails(VehicleInfo info) async {
    await _profileApi.updateProfile(info.toProfileUpdate());
  }

  @override
  Future<void> updateVehicleFields(Map<String, dynamic> fields) async {
    await _profileApi.updateProfile(fields);
  }

  @override
  Future<void> submitBankDetails(BankAccountInfo info) async {
    final docs = await fetchDocuments();
    final bankPassbookDoc = docs.firstWhere(
      (d) => d.docType == 'bank_passbook',
      orElse: () =>
          throw Exception('กรุณาอัปโหลดรูปภาพสมุดบัญชีธนาคารก่อนบันทึก'),
    );
    await _api.updatePayoutMethod(info, bankPassbookDoc.imageUrl);
  }

  @override
  Future<void> submitFinalConsent(bool criminalCheckConsent) async {
    // Real final-submit (SCRUM-75): the driver token identifies the driver, so
    // no id is sent. Body carries the accepted consents.
    await _api.submitRegistration({
      'consents': [if (criminalCheckConsent) 'criminal_record_check'],
    });
  }

  @override
  Future<RegistrationStatusInfo> fetchRegistrationStatus() async {
    final response = await _profileApi.getProfile();
    final data = response.data!;
    // is_verified from /api/driver/profile is the single source of truth.
    // Only return approved when the backend explicitly confirms it.
    final bool isVerified = data['is_verified'] as bool? ?? false;

    if (isVerified) {
      return RegistrationStatusInfo(
        status: RegistrationStateStatus.approved,
        rejectedReasons: [],
        missingDocuments: [],
      );
    }

    // is_verified = false → driver must go through the checklist.
    // Inspect document statuses only to pick the correct sub-state
    // so the checklist screen can render the right view (rejected / inReview / pending).
    try {
      final docList = await fetchDocuments();

      final rejectedDocs = docList
          .where((d) => d.status == 'rejected')
          .toList();
      if (rejectedDocs.isNotEmpty) {
        final reasons = rejectedDocs
            .map((d) => '${d.docType}: ${d.rejectionReason ?? "Rejected"}')
            .toList();
        return RegistrationStatusInfo(
          status: RegistrationStateStatus.rejected,
          rejectedReasons: reasons,
          missingDocuments: [],
        );
      }

      final hasPending = docList.any((d) => d.status == 'pending');
      if (hasPending) {
        return RegistrationStatusInfo(
          status: RegistrationStateStatus.inReview,
          rejectedReasons: [],
          missingDocuments: [],
        );
      }

      // Docs uploaded but none are pending/rejected — waiting for admin action.
      if (docList.isNotEmpty) {
        return RegistrationStatusInfo(
          status: RegistrationStateStatus.inReview,
          rejectedReasons: [],
          missingDocuments: [],
        );
      }
    } catch (e) {
      debugPrint('Error fetching documents status: $e');
    }

    // No documents uploaded yet.
    return RegistrationStatusInfo(
      status: RegistrationStateStatus.pending,
      rejectedReasons: [],
      missingDocuments: [],
    );
  }

  @override
  Future<void> submitBankPayoutDetails(BankAccountInfo info, File file) async {
    await _api.uploadBankPassbook(file, info);
  }

  @override
  Future<BankAccountInfo?> fetchPayoutMethod() async {
    final response = await _api.fetchPayoutMethod();
    if (response == null) return null;
    try {
      Map<String, dynamic> methodData = response;
      if (response.containsKey('method') && response['method'] is Map) {
        methodData = response['method'] as Map<String, dynamic>;
      }
      final type = methodData['type'] as String?;
      if (type != 'bank_transfer') return null;
      final details = methodData['details'] as Map<String, dynamic>?;
      if (details == null) return null;
      return BankAccountInfo(
        bankName: details['bank_name'] as String? ?? '',
        accountNumber: details['account_number'] as String? ?? '',
        accountName: details['account_name'] as String? ?? '',
        bankDisplayName:
            (details['bank_display_name'] ?? methodData['bank_display_name'])
                ?.toString(),
      );
    } catch (e) {
      debugPrint('Error parsing payout method: $e');
      return null;
    }
  }
}
