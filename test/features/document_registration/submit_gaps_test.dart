import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/features/document_registration/domain/document_reupload.dart';
import 'package:massdrive/features/document_registration/domain/models/driver_document_model.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/document_registration/presentation/controllers/registration_controller.dart';
import 'package:massdrive/features/document_registration/presentation/screens/registration_checklist_screen.dart';
import 'package:massdrive/features/document_registration/presentation/states/registration_state.dart';
import 'package:massdrive/features/document_registration/presentation/widgets/registration_ui.dart';

/// "ดำเนินการต่อ" never stays off with nothing to tap: a document the server
/// requires always has a row, and when every row looks done the checklist
/// says what the server still misses.
ServerDoc _serverDoc(String type, {required bool required, String? label}) => (
  apiType: type,
  type: documentTypeFromApi(type),
  label: label ?? type,
  required: required,
  uploaded: false,
  status: null,
  reason: null,
);

DriverDocumentModel _sent(String type) => DriverDocumentModel(
  id: type,
  docType: type,
  imageUrl: 'x.jpg',
  status: 'pending',
);

class _FakeRegistration extends RegistrationController {
  _FakeRegistration(this._state);
  final RegistrationState _state;
  int reads = 0;

  @override
  RegistrationState build() => _state;

  @override
  Future<void> fetchStatus() async => reads++;
}

/// A food applicant with every step of their own done and sent.
RegistrationState _foodDone({ServerChecklist? server, bool bank = true}) =>
    RegistrationState(
      selectedTier: KycTier.food,
      isProfileComplete: true,
      isProfilePhotoComplete: true,
      isIdCardComplete: true,
      isDrivingLicenseComplete: true,
      isVehicleInfoComplete: true,
      isVehiclePhotoComplete: true,
      isBankAccountComplete: bank,
      remoteDocuments: {
        DocumentType.profilePhoto: _sent('selfie'),
        DocumentType.idCard: _sent('id_card'),
        DocumentType.drivingLicense: _sent('driver_license'),
        DocumentType.vehicleRegistration: _sent('vehicle_registration'),
        DocumentType.vehiclePhoto: _sent('vehicle_photo'),
        DocumentType.bankPassbook: _sent('bank_book'),
      },
      server: server,
    );

Future<_FakeRegistration> _pump(
  WidgetTester tester,
  RegistrationState state,
) async {
  final fake = _FakeRegistration(state);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const RegistrationChecklistScreen(),
      ),
      GoRoute(
        path: '/document-registration/vehicle-info',
        builder: (_, _) => const Text('vehicle-form'),
      ),
      GoRoute(
        path: '/document-registration/basic-profile',
        builder: (_, _) => const Text('profile-form'),
      ),
      GoRoute(
        path: '/document-registration/upload-document',
        builder: (_, s) =>
            Text('upload ${(s.extra as Map?)?['apiType'] ?? ''}'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [registrationControllerProvider.overrideWith(() => fake)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pump();
  return fake;
}

void main() {
  group('submitGaps', () {
    test('profile, vehicle, then each document, by the checklist names', () {
      final gaps = submitGaps(
        ServerChecklist(
          documents: [
            _serverDoc('police_check', required: true, label: 'ใบตรวจประวัติ'),
          ],
          missingDocuments: {'public_transport_license', 'police_check'},
          missingProfile: {'date_of_birth', 'vehicle_color', 'vehicle_plate'},
        ),
      );
      expect(gaps.map((g) => g.label), [
        'ข้อมูลส่วนตัว: วันเกิด',
        'ข้อมูลรถ: เลขทะเบียนรถ, สีรถ',
        documentTitle(DocumentType.publicDrivingLicense),
        'ใบตรวจประวัติ',
      ]);
      expect(gaps.map((g) => g.kind), [
        SubmitGapKind.profile,
        SubmitGapKind.vehicle,
        SubmitGapKind.document,
        SubmitGapKind.document,
      ]);
      expect(gaps[2].type, DocumentType.publicDrivingLicense);
      expect(gaps[3].type, isNull);
      expect(gaps[3].apiType, 'police_check');
    });

    test('nothing missing: no gaps', () {
      expect(submitGaps(const ServerChecklist()), isEmpty);
    });
  });

  group('checklistItemsFor', () {
    test('food gets the public licence row only when the server asks it', () {
      expect(
        checklistItemsFor(KycTier.food, null),
        registrationItemsFor(KycTier.food),
      );
      expect(
        checklistItemsFor(
          KycTier.food,
          ServerChecklist(
            documents: [_serverDoc('public_transport_license', required: true)],
          ),
        ),
        registrationItemsFor(KycTier.ride),
      );
    });

    test('ride keeps its own rows whatever the server says', () {
      expect(
        checklistItemsFor(
          KycTier.ride,
          ServerChecklist(
            documents: [
              _serverDoc('public_transport_license', required: false),
            ],
          ),
        ),
        registrationItemsFor(KycTier.ride),
      );
    });
  });

  test('vehicle row: fields still empty make it a step to do again', () {
    expect(vehicleRowStatus(bookStatus: 'pending', complete: true), 'pending');
    expect(vehicleRowStatus(bookStatus: null, complete: true), 'approved');
    expect(vehicleRowStatus(bookStatus: 'pending', complete: false), isNull);
    expect(
      vehicleRowStatus(bookStatus: 'rejected', complete: false),
      'rejected',
    );
  });

  group('checklist screen', () {
    testWidgets(
      'a food rider the server asks a public licence of gets its row',
      (tester) async {
        await _pump(
          tester,
          _foodDone(
            server: ServerChecklist(
              documents: [
                _serverDoc('public_transport_license', required: true),
                _serverDoc('insurance', required: false),
              ],
              missingDocuments: {'public_transport_license'},
            ),
          ),
        );
        expect(find.text('ใบขับขี่สาธารณะ'), findsOneWidget);
        // The row itself says what to do: no extra card.
        expect(find.byKey(const ValueKey('submit-gaps')), findsNothing);
      },
    );

    testWidgets('every row done, server misses the colour: says so, opens '
        'the vehicle form', (tester) async {
      await _pump(
        tester,
        _foodDone(
          server: ServerChecklist(
            documents: [_serverDoc('insurance', required: false)],
            missingProfile: {'vehicle_color'},
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('submit-gap-vehicle')),
        200,
      );
      expect(find.text('ยังส่งใบสมัครไม่ได้ ระบบยังขาด'), findsOneWidget);
      expect(find.text('ข้อมูลรถ: สีรถ'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('submit-gap-vehicle')));
      await tester.pumpAndSettle();
      expect(find.text('vehicle-form'), findsOneWidget);
    });

    testWidgets('a document the app has no step for opens the generic upload', (
      tester,
    ) async {
      await _pump(
        tester,
        _foodDone(
          server: ServerChecklist(
            documents: [
              _serverDoc('insurance', required: false),
              // Not required: no row of its own, only the gap.
              _serverDoc(
                'police_check',
                required: false,
                label: 'ใบตรวจประวัติ',
              ),
            ],
            missingDocuments: {'police_check'},
          ),
        ),
      );
      final gap = find.byKey(const ValueKey('submit-gap-police_check'));
      await tester.scrollUntilVisible(gap, 200);
      await tester.tap(gap);
      await tester.pumpAndSettle();
      expect(find.text('upload police_check'), findsOneWidget);
    });

    testWidgets('nothing the server names: asks to reload', (tester) async {
      final fake = await _pump(tester, _foodDone(bank: false));
      final reload = find.byKey(const ValueKey('submit-gaps-refresh'));
      await tester.scrollUntilVisible(reload, 200);
      expect(find.text('ข้อมูลในระบบยังไม่ครบ'), findsOneWidget);
      final before = fake.reads;
      await tester.tap(reload);
      await tester.pump();
      expect(fake.reads, before + 1);
    });

    testWidgets('steps still to do: no card', (tester) async {
      await _pump(
        tester,
        _foodDone(
          server: const ServerChecklist(),
        ).copyWith(isVehicleInfoComplete: false),
      );
      expect(find.byKey(const ValueKey('submit-gaps')), findsNothing);
    });

    testWidgets('the FOOD card offers food and parcels', (tester) async {
      await _pump(tester, const RegistrationState());
      expect(find.text('ส่งอาหารและพัสดุ (FOOD)'), findsOneWidget);
      expect(find.textContaining('ไม่ต้องมีใบขับขี่สาธารณะ'), findsOneWidget);
      expect(find.textContaining('อาหารเท่านั้น'), findsNothing);
    });
  });
}
