import 'dart:io';
import 'package:massdrive/core/constants/media_category.dart';
import '../models/bank_account_info.dart';
import '../models/driver_profile_info.dart';
import '../models/registration_status.dart';
import '../models/vehicle_info.dart';
import '../models/driver_document_model.dart';
import '../online_gate.dart';

abstract class DocumentRegistrationRepository {
  Future<void> updateProfile(DriverProfileInfo info);

  /// Saves the kind of work chosen (PUT /api/driver/profile `kyc_tier`), so
  /// the back office sees it and the backend asks for the right documents.
  Future<void> saveKycTier(KycTier tier);

  /// Uploads [file] and registers it (POST /api/driver/documents). Returns
  /// the registered row — a fresh upload comes back `pending`.
  Future<DriverDocumentModel> uploadDocument(
    File file,
    DocumentType type, {
    MediaCategory category = MediaCategory.driverDoc,
    String? docNumber,
    String? docTypeOverride,
    DateTime? expiryDate,
  });
  Future<void> submitVehicleDetails(VehicleInfo info);
  Future<void> submitBankDetails(BankAccountInfo info);
  Future<void> submitBankPayoutDetails(BankAccountInfo info, File file);
  Future<BankAccountInfo?> fetchPayoutMethod();
  Future<void> submitFinalConsent(bool criminalCheckConsent);
  Future<RegistrationStatusInfo> fetchRegistrationStatus();
  Future<List<DriverDocumentModel>> fetchDocuments();

  /// Required documents the driver has never sent, as the server counts
  /// them (registration/status `missing_documents`); unknown types skipped.
  Future<Set<DocumentType>> fetchMissingDocuments();

  /// The required documents that keep the driver offline, as the server's
  /// rule counts them today (registration/status `documents`).
  Future<List<GateDoc>> fetchOnlineBlockers();
  Future<String> getTemporaryViewUrl(String fileKey);
}
