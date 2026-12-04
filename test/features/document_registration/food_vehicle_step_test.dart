import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/document_registration/domain/document_reupload.dart';
import 'package:massdrive/features/document_registration/domain/models/driver_document_model.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/document_registration/presentation/states/registration_state.dart';
import 'package:massdrive/features/document_registration/presentation/widgets/registration_ui.dart';

/// Food riders give what passenger drivers give, minus the public licence;
/// the server's switches decide what blocks the submit. And a verified driver missing a required document can send it.
ServerDoc doc(String type, {required bool required}) => (
  apiType: type,
  type: documentTypeFromApi(type),
  label: type,
  required: required,
  uploaded: false,
  status: null,
  reason: null,
);

void main() {
  test('food: what ride gives, minus the public licence', () {
    final items = registrationItemsFor(KycTier.food);
    expect(items, [
      RegistrationItem.profile,
      RegistrationItem.profilePhoto,
      RegistrationItem.idCard,
      RegistrationItem.drivingLicense,
      RegistrationItem.vehicle,
      RegistrationItem.vehiclePhoto,
      RegistrationItem.insurance,
      RegistrationItem.bank,
    ]);
    expect(
      registrationItemsFor(KycTier.ride),
      [...items]..insert(4, RegistrationItem.publicDrivingLicense),
    );
  });

  group('food submit follows the server', () {
    const core = RegistrationState(
      selectedTier: KycTier.food,
      isProfileComplete: true,
      isProfilePhotoComplete: true,
      isIdCardComplete: true,
      isDrivingLicenseComplete: true,
      isBankAccountComplete: true,
    );
    ServerChecklist server({
      required bool insurance,
      Set<String> missing = const {},
    }) => ServerChecklist(
      documents: [
        doc('vehicle_registration', required: insurance),
        doc('insurance', required: insurance),
        doc('public_transport_license', required: false),
        doc('vehicle_photo', required: false),
      ],
      missingDocuments: missing,
    );

    test('the vehicle (with its book) and its photo are always steps', () {
      final off = core.copyWith(server: server(insurance: false));
      expect(off.isAllStepsExceptConsentCompleted, isFalse);
      expect(
        off
            .copyWith(isVehicleInfoComplete: true)
            .isAllStepsExceptConsentCompleted,
        isFalse,
      );
      expect(
        off
            .copyWith(isVehicleInfoComplete: true, isVehiclePhotoComplete: true)
            .isAllStepsExceptConsentCompleted,
        isTrue,
      );
    });

    final vehicleIn = core.copyWith(
      isVehicleInfoComplete: true,
      isVehiclePhotoComplete: true,
    );

    test('book and insurance switched off: no insurance needed', () {
      final s = vehicleIn.copyWith(server: server(insurance: false));
      expect(s.isRequired(DocumentType.insurance), isFalse);
      expect(s.isAllStepsExceptConsentCompleted, isTrue);
    });

    test('switched on: waits for the insurance', () {
      final s = vehicleIn.copyWith(
        server: server(insurance: true, missing: {'insurance'}),
      );
      expect(s.isRequired(DocumentType.insurance), isTrue);
      expect(s.isAllStepsExceptConsentCompleted, isFalse);
      expect(
        s
            .copyWith(
              isInsuranceComplete: true,
              server: server(insurance: true),
            )
            .isAllStepsExceptConsentCompleted,
        isTrue,
      );
    });

    test('the server still missing something blocks it', () {
      final s = vehicleIn.copyWith(
        server: const ServerChecklist(missingProfile: {'vehicle_color'}),
      );
      expect(s.isAllStepsExceptConsentCompleted, isFalse);
    });

    test('status unread: insurance optional for food, as before', () {
      expect(vehicleIn.isAllStepsExceptConsentCompleted, isTrue);
      expect(
        vehicleIn
            .copyWith(selectedTier: KycTier.ride)
            .isRequired(DocumentType.insurance),
        isTrue,
      );
    });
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
