import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/document_registration/domain/document_reupload.dart';
import 'package:massdrive/features/document_registration/domain/models/driver_document_model.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/presentation/states/registration_state.dart';
import 'package:massdrive/features/document_registration/presentation/widgets/registration_ui.dart';

/// Food riders give the vehicle too (plate, province, colour and the book),
/// and a verified driver missing a required document can send it.
void main() {
  test('food: the vehicle step, no public licence, photo or insurance', () {
    final items = registrationItemsFor(KycTier.food);
    expect(items, contains(RegistrationItem.vehicle));
    expect(items, isNot(contains(RegistrationItem.publicDrivingLicense)));
    expect(items, isNot(contains(RegistrationItem.vehiclePhoto)));
    expect(items, isNot(contains(RegistrationItem.insurance)));
    // Right after the driving licence, before the bank.
    expect(
      items.indexOf(RegistrationItem.vehicle),
      items.indexOf(RegistrationItem.drivingLicense) + 1,
    );
  });

  test('food can be submitted only once the vehicle is in', () {
    const core = RegistrationState(
      selectedTier: KycTier.food,
      isProfileComplete: true,
      isProfilePhotoComplete: true,
      isIdCardComplete: true,
      isDrivingLicenseComplete: true,
      isBankAccountComplete: true,
    );
    expect(core.isAllStepsExceptConsentCompleted, isFalse);
    expect(
      core
          .copyWith(isVehicleInfoComplete: true)
          .isAllStepsExceptConsentCompleted,
      isTrue,
    );
  });

  group('a verified driver missing a document', () {
    final approved = <DocumentType, DriverDocumentModel>{
      DocumentType.idCard: DriverDocumentModel(
        id: '1',
        docType: 'id_card',
        imageUrl: 'a.jpg',
        status: 'approved',
      ),
    };

    test('gets a row for it', () {
      final rows = openReuploads(
        approved,
        missing: {DocumentType.vehicleRegistration},
      );
      expect(rows, hasLength(1));
      expect(rows.single.type, DocumentType.vehicleRegistration);
      expect(rows.single.state, ReuploadState.missing);
    });

    test('a type already sent is not doubled', () {
      final rows = openReuploads(
        {
          DocumentType.vehicleRegistration: DriverDocumentModel(
            id: '2',
            docType: 'vehicle_registration',
            imageUrl: 'b.jpg',
            status: 'pending',
          ),
        },
        missing: {DocumentType.vehicleRegistration},
      );
      expect(rows.single.state, ReuploadState.pending);
    });

    test('nothing missing: nothing listed', () {
      expect(openReuploads(approved), isEmpty);
    });
  });
}
