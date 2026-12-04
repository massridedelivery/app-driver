import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/document_registration/domain/models/vehicle_info.dart';
import 'package:massdrive/features/document_registration/presentation/controllers/registration_controller.dart';
import 'package:massdrive/features/document_registration/presentation/screens/vehicle_info_form_screen.dart';
import 'package:massdrive/features/document_registration/presentation/states/registration_state.dart';
import 'package:massdrive/features/home/presentation/widgets/online_blocked_sheet.dart';
import 'package:massdrive/features/home/presentation/widgets/reupload_banner.dart';

/// A verified food rider on prod tapped "เริ่มรับงาน", got 403
/// `documents_not_verified` and a sheet that only said "ยังไม่ได้รับการอนุมัติ".
/// The sheet now lists what the server's rule still needs.
Map<String, dynamic> doc(
  String type, {
  bool required = true,
  bool uploaded = true,
  String? status,
  String? reason,
  String label = '',
}) => {
  'type': type,
  'label': label,
  'required': required,
  'uploaded': uploaded,
  if (status != null) 'status': status,
  if (reason != null) 'rejection_reason': reason,
};

void main() {
  group('onlineBlockers', () {
    test('lists required documents that are not approved', () {
      final list = onlineBlockers({
        'documents': [
          doc('id_card', status: 'approved'),
          doc('driver_license', status: 'pending'),
          doc('vehicle_registration', uploaded: false),
          doc(
            'public_transport_license',
            status: 'rejected',
            reason: 'ภาพไม่ชัด',
          ),
          doc('insurance', required: false, uploaded: false),
          doc('selfie', required: false, status: 'pending'),
          doc('tax_sticker', uploaded: false, label: 'ป้ายภาษี'),
        ],
      });

      expect(
        [for (final d in list) d.apiType],
        [
          'driver_license',
          'vehicle_registration',
          'public_transport_license',
          'tax_sticker',
        ],
      );
      expect(list[0].state, GateDocState.pending);
      expect(list[1].state, GateDocState.missing);
      expect(list[1].type, DocumentType.vehicleRegistration);
      expect(list[1].label, 'ข้อมูลรถ และ สมุดคู่มือ');
      expect(list[2].state, GateDocState.rejected);
      expect(list[2].reason, 'ภาพไม่ชัด');
      // A type this app doesn't know: listed by the server's label, no type.
      expect(list[3].type, isNull);
      expect(list[3].label, 'ป้ายภาษี');
    });

    test('food book switched off: the book is not asked for', () {
      final list = onlineBlockers({
        'documents': [
          doc('id_card', status: 'approved'),
          doc('driver_license', status: 'approved'),
          doc('vehicle_registration', required: false, uploaded: false),
          doc('insurance', required: false, uploaded: false),
        ],
      });
      expect(list, isEmpty);
    });

    test('a malformed answer lists nothing', () {
      expect(onlineBlockers({}), isEmpty);
      expect(onlineBlockers({'documents': 'x'}), isEmpty);
    });
  });

  group('OnlineBlockedSheet', () {
    late List<({String path, Object? extra})> pushed;

    ServerChecklist status(
      List<Map<String, dynamic>> docs, {
      List<String> missingProfile = const [],
    }) => ServerChecklist.fromJson({
      'is_verified': true,
      'documents': docs,
      'missing_profile': missingProfile,
    });

    Future<void> open(
      WidgetTester t,
      Future<ServerChecklist> Function() load, {
      bool update = false,
    }) async {
      pushed = [];
      GoRoute stub(String path) => GoRoute(
        path: path,
        builder: (_, state) {
          pushed.add((path: path, extra: state.extra));
          return const Scaffold(body: Text('upload'));
        },
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showOnlineBlockedSheet(
                    context,
                    load: load,
                    update: update,
                  ),
                  child: const Text('go online'),
                ),
              ),
            ),
          ),
          stub('/document-registration/vehicle-info'),
          stub('/document-registration/upload-document'),
          stub('/document-registration/bank-account'),
          stub('/document-registration'),
        ],
      );
      await t.pumpWidget(MaterialApp.router(routerConfig: router));
      await t.tap(find.text('go online'));
      await t.pumpAndSettle();
    }

    testWidgets('one pending, one missing: both listed, each its own action', (
      t,
    ) async {
      await open(
        t,
        () async => status([
          doc('driver_license', status: 'pending'),
          doc('vehicle_registration', uploaded: false),
        ]),
      );

      expect(find.text('ยังเริ่มรับงานไม่ได้ ข้อมูลยังไม่ครบ'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('online-blocker-driver_license')),
        findsOneWidget,
      );
      expect(find.text('ส่งแล้ว รอเจ้าหน้าที่ตรวจ'), findsOneWidget);
      expect(find.text('ยังไม่ได้ส่ง'), findsOneWidget);
      // Pending: wait, no action. Missing: send it.
      expect(
        find.byKey(const ValueKey('online-blocker-send-driver_license')),
        findsNothing,
      );
      await t.tap(
        find.byKey(const ValueKey('online-blocker-send-vehicle_registration')),
      );
      await t.pumpAndSettle();
      expect(pushed.single.path, '/document-registration/vehicle-info');
    });

    testWidgets('only pending: says to wait', (t) async {
      await open(
        t,
        () async => status([doc('vehicle_registration', status: 'pending')]),
      );
      expect(find.text('รอเจ้าหน้าที่ตรวจเอกสาร'), findsOneWidget);
      expect(find.text('ส่งเอกสาร'), findsNothing);
    });

    testWidgets('rejected shows the reason and opens the upload', (t) async {
      await open(
        t,
        () async =>
            status([doc('id_card', status: 'rejected', reason: 'หมดอายุ')]),
      );
      expect(find.text('ถูกส่งกลับ'), findsOneWidget);
      expect(find.text('เหตุผล: หมดอายุ'), findsOneWidget);
      await t.tap(find.text('ส่งเอกสาร'));
      await t.pumpAndSettle();
      expect(pushed.single.path, '/document-registration/upload-document');
      expect((pushed.single.extra as Map)['apiType'], isNull);
    });

    testWidgets('a type the app does not know: its label, the generic upload', (
      t,
    ) async {
      await open(
        t,
        () async =>
            status([doc('tax_sticker', uploaded: false, label: 'ป้ายภาษี')]),
      );
      expect(find.text('ป้ายภาษี'), findsOneWidget);
      await t.tap(find.text('ส่งเอกสาร'));
      await t.pumpAndSettle();
      expect(pushed.single.path, '/document-registration/upload-document');
      final extra = pushed.single.extra as Map;
      expect(extra['apiType'], 'tax_sticker');
      expect(extra['title'], 'ป้ายภาษี');
    });

    testWidgets('the vehicle: what is empty, and the form to fill it in', (
      t,
    ) async {
      await open(
        t,
        () async => status(
          const [],
          missingProfile: ['vehicle_color', 'date_of_birth'],
        ),
      );
      expect(find.text('ข้อมูลรถ'), findsOneWidget);
      expect(find.text('ยังไม่ได้กรอก: สีรถ'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('online-blocker-fill-vehicle')));
      await t.pumpAndSettle();
      expect(pushed.single.path, '/document-registration/vehicle-info');
      final extra = pushed.single.extra as Map;
      expect(extra['fix'], isTrue);
      expect(extra['missing'], {'vehicle_color'});
    });

    testWidgets('from home: "อัปเดตข้อมูลก่อนรับงาน"', (t) async {
      await open(
        t,
        () async => status([doc('insurance', uploaded: false)]),
        update: true,
      );
      expect(find.text('อัปเดตข้อมูลก่อนรับงาน'), findsOneWidget);
    });

    testWidgets('from home, nothing left: says so', (t) async {
      await open(t, () async => status(const []), update: true);
      expect(find.text('ข้อมูลครบแล้ว'), findsOneWidget);
      expect(find.text('ยังไม่มีประเภทงานที่เปิดใช้'), findsNothing);
    });

    testWidgets('nothing missing: no work type, no loop to the checklist', (
      t,
    ) async {
      await open(t, () async => status(const []));
      expect(find.text('ยังไม่มีประเภทงานที่เปิดใช้'), findsOneWidget);
      expect(find.text('ส่งเอกสาร'), findsNothing);
      expect(
        find.byKey(const ValueKey('online-blocker-checklist')),
        findsNothing,
      );
      await t.tap(find.byKey(const ValueKey('online-blocker-close')));
      await t.pumpAndSettle();
      expect(find.text('ยังไม่มีประเภทงานที่เปิดใช้'), findsNothing);
    });

    testWidgets('status unreadable: the old sheet, with the checklist', (
      t,
    ) async {
      await open(t, () async => throw Exception('offline'));
      expect(find.text('เอกสารของคุณยังไม่ได้รับการอนุมัติ'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('online-blocker-checklist')));
      await t.pumpAndSettle();
      expect(pushed.single.path, '/document-registration');
    });
  });

  group('home banner "อัปเดตข้อมูลก่อนรับงาน"', () {
    ServerChecklist verified({
      List<String> docs = const [],
      List<String> profile = const [],
      bool isVerified = true,
    }) => ServerChecklist.fromJson({
      'is_verified': isVerified,
      'missing_documents': docs,
      'missing_profile': profile,
    });

    test('a vehicle field and a document missing: shown', () {
      final a = documentAlertOf(
        const [],
        server: verified(docs: ['insurance'], profile: ['vehicle_province']),
      );
      expect(a.alert, DocumentAlert.update);
      expect(a.count, 2);
    });

    test('only the birth date missing: not shown', () {
      expect(
        documentAlertOf(
          const [],
          server: verified(profile: ['date_of_birth']),
        ).alert,
        DocumentAlert.none,
      );
    });

    test('not verified yet: the sign-up checklist says it, not home', () {
      expect(
        documentAlertOf(
          const [],
          server: verified(docs: ['insurance'], isVerified: false),
        ).alert,
        DocumentAlert.none,
      );
    });
  });

  test('onlineRefusalOf reads the code and the vehicle fields', () {
    final e = DioException(
      requestOptions: RequestOptions(path: '/api/driver/online'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/driver/online'),
        statusCode: 403,
        data: {
          'code': 'vehicle_details_missing',
          'missing_profile': ['vehicle_color'],
        },
      ),
    );
    final r = onlineRefusalOf(e);
    expect(r.code, 'vehicle_details_missing');
    expect(r.missing, {'vehicle_color'});
    expect(onlineRefusalOf(Exception('x')).code, isNull);
  });

  group('vehicle_details_missing', () {
    testWidgets(
      'the form opens with the colour highlighted; saving sends only the vehicle; going online is retried',
      (t) async {
        final fake = _FakeRegistration();
        var tries = 0;
        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, _) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => fixVehicleThenGoOnline(context, {
                      'vehicle_color',
                    }, goOnline: () async => tries++),
                    child: const Text('go online'),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: '/document-registration/vehicle-info',
              builder: (_, state) {
                final extra = state.extra as Map;
                return VehicleInfoFormScreen(
                  fix: extra['fix'] == true,
                  missing: extra['missing'] as Set<String>,
                );
              },
            ),
          ],
        );
        await t.pumpWidget(
          ProviderScope(
            overrides: [
              registrationControllerProvider.overrideWith(() => fake),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await t.tap(find.text('go online'));
        await t.pumpAndSettle();

        // Filled in from the profile; only the colour is flagged.
        expect(find.text('กรุณาเลือกสีรถ'), findsOneWidget);
        expect(find.text('กรุณาเลือกจังหวัด'), findsNothing);
        expect(find.text('1กข 1234'), findsOneWidget);
        // No book in this form: it is a document of its own.
        expect(find.text('รูปถ่ายหน้าสมุดคู่มือจดทะเบียนรถ'), findsNothing);

        final red = find.byKey(const Key('vehicle-color-แดง'));
        await t.ensureVisible(red);
        await t.tap(red);
        await t.pumpAndSettle();
        await t.tap(find.text('บันทึก'));
        await t.pumpAndSettle();

        expect(fake.saved?.color, 'แดง');
        expect(fake.saved?.toDetailsFix(fake.before), {
          'vehicle_plate': '1กข 1234',
          'vehicle_province': 'เชียงใหม่',
          'vehicle_color': 'แดง',
        });
        expect(tries, 1);
        expect(find.text('go online'), findsOneWidget);
      },
    );

    Future<void> saveColour(
      WidgetTester t, {
      required Future<void> Function() goOnline,
      required Future<void> Function() onOnline,
    }) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => fixVehicleThenGoOnline(
                    context,
                    {'vehicle_color'},
                    goOnline: goOnline,
                    onOnline: onOnline,
                  ),
                  child: const Text('go online'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/document-registration/vehicle-info',
            builder: (_, state) {
              final extra = state.extra as Map;
              return VehicleInfoFormScreen(
                fix: extra['fix'] == true,
                missing: extra['missing'] as Set<String>,
              );
            },
          ),
        ],
      );
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            registrationControllerProvider.overrideWith(
              () => _FakeRegistration(),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await t.tap(find.text('go online'));
      await t.pumpAndSettle();
      final red = find.byKey(const Key('vehicle-color-แดง'));
      await t.ensureVisible(red);
      await t.tap(red);
      await t.pumpAndSettle();
      await t.tap(find.text('บันทึก'));
      await t.pumpAndSettle();
    }

    testWidgets('online at the second try: what follows going online runs', (
      t,
    ) async {
      var after = 0;
      await saveColour(t, goOnline: () async {}, onOnline: () async => after++);
      expect(after, 1);
    });

    testWidgets('still refused: nothing that follows going online runs', (
      t,
    ) async {
      var after = 0;
      await saveColour(
        t,
        goOnline: () async => throw Exception('offline'),
        onOnline: () async => after++,
      );
      expect(after, 0);
      expect(
        find.text('ไม่สามารถเปิดรับงานได้ กรุณาลองใหม่อีกครั้ง'),
        findsOneWidget,
      );
    });
  });

  test('toDetailsFix: vehicle fields only, never a blank', () {
    final before = VehicleInfo(
      vehicleType: 'motorcycle',
      model: 'Wave',
      year: 2020,
      licensePlate: '1กข 1234',
      province: '',
      color: '',
    );
    final after = VehicleInfo(
      vehicleType: 'motorcycle',
      model: '',
      year: 0,
      licensePlate: ' 1กข 1234 ',
      province: 'เชียงใหม่',
      color: 'แดง',
    );
    expect(after.toDetailsFix(before), {
      'vehicle_plate': '1กข 1234',
      'vehicle_province': 'เชียงใหม่',
      'vehicle_color': 'แดง',
    });
  });
}

class _FakeRegistration extends RegistrationController {
  final before = VehicleInfo(
    vehicleType: 'motorcycle',
    model: 'Wave',
    year: 2020,
    licensePlate: '1กข 1234',
    province: 'เชียงใหม่',
    color: '',
  );
  VehicleInfo? saved;

  @override
  RegistrationState build() => RegistrationState(vehicleInfo: before);

  @override
  Future<bool> saveVehicleDetailsFix(VehicleInfo info) async {
    saved = info;
    return true;
  }
}
