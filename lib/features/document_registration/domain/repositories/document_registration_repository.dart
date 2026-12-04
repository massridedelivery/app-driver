import 'dart:io';
import 'package:massdrive/core/constants/media_category.dart';
import '../models/bank_account_info.dart';
import '../models/driver_profile_info.dart';
import '../models/registration_status.dart';
import '../models/vehicle_info.dart';
import '../models/driver_document_model.dart';
import '../online_gate.dart';
import '../work_upgrade.dart';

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

  /// PUT /api/driver/profile with [fields] only (`vehicle_*`), for a driver
  /// already signed up — verified or not — who must fix the vehicle.
  Future<void> updateVehicleFields(Map<String, dynamic> fields);
  Future<void> submitBankDetails(BankAccountInfo info);
  Future<void> submitBankPayoutDetails(BankAccountInfo info, File file);
  Future<BankAccountInfo?> fetchPayoutMethod();
  Future<void> submitFinalConsent(bool criminalCheckConsent);
  Future<RegistrationStatusInfo> fetchRegistrationStatus();
  Future<List<DriverDocumentModel>> fetchDocuments();

  /// GET /api/driver/registration/status: what the server's rule asks of
  /// this driver today (documents, missing documents and profile fields).
  Future<ServerChecklist> fetchServerChecklist();
  Future<String> getTemporaryViewUrl(String fileKey);

  /// GET /api/driver/work-upgrade. Null when there is nothing to add, or the
  /// backend doesn't offer it yet.
  Future<WorkUpgrade?> fetchWorkUpgrade();

  /// POST /api/driver/work-upgrade for [target]. Returns the request as it
  /// now stands (null if the answer carried none: read it again).
  Future<WorkUpgrade?> requestWorkUpgrade(KycTier target);
}
