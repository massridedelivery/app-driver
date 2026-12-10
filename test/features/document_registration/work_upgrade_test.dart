import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/work_upgrade.dart';
import 'package:massdrive/features/document_registration/presentation/controllers/rejected_documents_provider.dart';
import 'package:massdrive/features/document_registration/presentation/screens/work_upgrade_screen.dart';
import 'package:massdrive/features/profile/domain/profile_updates.dart';
import 'package:massdrive/features/service_type/presentation/widget/work_upgrade_card.dart';

/// A verified food rider adds passengers: the extra documents are sent from
/// the app, then the request; food work goes on until the office approves.
Map<String, dynamic> _json({
  String status = 'none',
  bool canRequest = false,
  List<Map<String, dynamic>>? documents,
  List<String> missingDocuments = const ['public_transport_license'],
  List<String> missingProfile = const [],
  String? reason,
  String? requestedAt,
}) => {
  'current_tier': 'FOOD',
  'requested_at': ?requestedAt,
  'target_tier': 'BOTH',
  'status': status,
  'can_request': canRequest,
  'rejection_reason': reason,
  'documents':
      documents ??
      [
        {
          'type': 'id_card',
          'required': true,
          'uploaded': true,
          'status': 'approved',
        },
        {
          'type': 'public_transport_license',
          'required': true,
          'uploaded': false,
        },
        {
          'type': 'insurance',
          'required': true,
          'uploaded': true,
          'status': 'pending',
        },
        {
          'type': 'vehicle_photo',
          'required': false,
          'uploaded': true,
          'status': 'approved',
        },
      ],
  'missing_documents': missingDocuments,
  'missing_profile': missingProfile,
};

WorkUpgrade _upgrade({
  String status = 'none',
  bool canRequest = false,
  List<Map<String, dynamic>>? documents,
  List<String> missingDocuments = const ['public_transport_license'],
  List<String> missingProfile = const [],
  String? reason,
  String? requestedAt,
}) => WorkUpgrade.fromJson(
  _json(
    status: status,
    canRequest: canRequest,
    documents: documents,
    missingDocuments: missingDocuments,
    missingProfile: missingProfile,
    reason: reason,
    requestedAt: requestedAt,
  ),
)!;

Future<List<KycTier>> _pump(
  WidgetTester tester,
  WorkUpgrade? upgrade, {
  WorkUpgrade? afterRequest,
  Object? requestError,
  WorkUpgrade? Function()? reread,
}) async {
  final requested = <KycTier>[];
  var reads = 0;
  final router = GoRouter(
    initialLocation: '/work-upgrade',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => const Text('home')),
      GoRoute(path: '/service', builder: (_, _) => const Text('service')),
      GoRoute(
        path: '/work-upgrade',
        builder: (_, _) => const WorkUpgradeScreen(),
      ),
      GoRoute(
        path: '/document-registration/upload-document',
        builder: (_, s) => Text(
          'upload ${((s.extra as Map?)?['type'] as DocumentType?)?.name}',
        ),
      ),
      GoRoute(
        path: '/document-registration/vehicle-info',
        builder: (_, s) => Text('vehicle ${(s.extra as Map?)?['missing']}'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        workUpgradeProvider.overrideWith(
          (ref) async => reads++ == 0 || reread == null ? upgrade : reread(),
        ),
        requestWorkUpgradeProvider.overrideWithValue((target) async {
          requested.add(target);
          if (requestError != null) throw requestError;
          return afterRequest;
        }),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return requested;
}

void main() {
  group('WorkUpgrade.fromJson', () {
    test('food rider adding passengers', () {
      final u = _upgrade(reason: '  ');
      expect(u.currentTier, KycTier.food);
      expect(u.targetTier, KycTier.both);
      expect(u.status, WorkUpgradeStatus.none);
      expect(u.title, 'เพิ่มงานรับส่งคน');
      expect(u.currentWork, 'งานส่งอาหารและพัสดุ');
      expect(u.rejectionReason, isNull);
      // Required ones only, in the server's order.
      expect(u.documents.map((d) => d.apiType), [
        'id_card',
        'public_transport_license',
        'insurance',
      ]);
      expect(u.checklist.missingDocuments, {'public_transport_license'});
    });

    test('ride driver adding food and parcels', () {
      final u = WorkUpgrade.fromJson({
        'current_tier': 'RIDE',
        'target_tier': 'BOTH',
        'status': 'rejected',
        'rejection_reason': 'รูปไม่ชัด',
      })!;
      expect(u.title, 'เพิ่มงานส่งอาหารและพัสดุ');
      expect(u.status, WorkUpgradeStatus.rejected);
      expect(u.rejectionReason, 'รูปไม่ชัด');
      expect(u.canRequest, isFalse);
    });

    test('nothing to add: null', () {
      expect(WorkUpgrade.fromJson({'current_tier': 'BOTH'}), isNull);
      expect(
        WorkUpgrade.fromJson({'current_tier': 'BOTH', 'target_tier': 'BOTH'}),
        isNull,
      );
      expect(WorkUpgrade.fromJson(const {}), isNull);
    });
  });

  group('POST refusals by code', () {
    test('known codes map; others are not refusals', () {
      expect(
        WorkUpgradeRefusal.fromCode('wrong_target'),
        WorkUpgradeRefusal.wrongTarget,
      );
      expect(
        WorkUpgradeRefusal.fromCode('not_verified'),
        WorkUpgradeRefusal.notVerified,
      );
      expect(
        WorkUpgradeRefusal.fromCode('already_pending'),
        WorkUpgradeRefusal.alreadyPending,
      );
      expect(
        WorkUpgradeRefusal.fromCode('incomplete'),
        WorkUpgradeRefusal.incomplete,
      );
      expect(WorkUpgradeRefusal.fromCode('boom'), isNull);
      expect(WorkUpgradeRefusal.fromCode(null), isNull);
    });

    test('requested_at is read', () {
      final u = _upgrade(
        status: 'pending',
        requestedAt: '2026-12-08T10:00:00Z',
      );
      expect(u.requestedAt, DateTime.utc(2026, 12, 8, 10).toLocal());
      expect(_upgrade().requestedAt, isNull);
    });
  });

  test('work_upgrade push: approved opens ประเภทบริการ, else the request', () {
    expect(isWorkUpgradePush({'type': 'work_upgrade'}), isTrue);
    expect(isWorkUpgradePush({'type': 'document_status'}), isFalse);
    expect(workUpgradePushRoute({'status': 'approved'}), '/service');
    expect(workUpgradePushRoute({'status': 'rejected'}), '/work-upgrade');
  });

  group('screen', () {
    testWidgets('lists what the new work asks; request waits for it', (
      tester,
    ) async {
      await _pump(tester, _upgrade());
      expect(find.text('เพิ่มงานรับส่งคน'), findsOneWidget);
      expect(
        find.textContaining('ยังรับงานส่งอาหารและพัสดุได้ตามปกติ'),
        findsOneWidget,
      );
      expect(find.text('ใบขับขี่สาธารณะ'), findsOneWidget);
      expect(find.text('ยังไม่ได้ส่ง'), findsOneWidget);
      expect(find.text('ส่งแล้ว รอเจ้าหน้าที่ตรวจ'), findsOneWidget);
      expect(find.text('ผ่านการอนุมัติแล้ว'), findsOneWidget);
      final button = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(const ValueKey('work-upgrade-request')),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('a document row opens its upload', (tester) async {
      await _pump(tester, _upgrade());
      await tester.tap(
        find.byKey(const ValueKey('work-upgrade-doc-public_transport_license')),
      );
      await tester.pumpAndSettle();
      expect(find.text('upload publicDrivingLicense'), findsOneWidget);
    });

    testWidgets('vehicle fields missing: a row opens the form', (tester) async {
      await _pump(
        tester,
        _upgrade(missingProfile: ['vehicle_color'], missingDocuments: []),
      );
      expect(find.text('ยังไม่ได้กรอก: สีรถ'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('work-upgrade-vehicle')));
      await tester.pumpAndSettle();
      expect(find.text('vehicle {vehicle_color}'), findsOneWidget);
    });

    testWidgets('everything sent: asks for the target, then waits', (
      tester,
    ) async {
      final requested = await _pump(
        tester,
        _upgrade(canRequest: true, missingDocuments: []),
        afterRequest: _upgrade(status: 'pending', missingDocuments: []),
      );
      await tester.tap(find.byKey(const ValueKey('work-upgrade-request')));
      await tester.pump();
      expect(requested, [KycTier.both]);
      expect(find.text('ส่งคำขอแล้ว รอเจ้าหน้าที่ตรวจ'), findsWidgets);
    });

    testWidgets('after sending, a review push shows the new read', (
      tester,
    ) async {
      Map<String, dynamic> ptl(String status) => {
        'type': 'public_transport_license',
        'required': true,
        'uploaded': true,
        'status': status,
      };
      var approved = false;
      await _pump(
        tester,
        _upgrade(
          canRequest: true,
          missingDocuments: [],
          documents: [ptl('pending')],
        ),
        afterRequest: _upgrade(
          status: 'pending',
          missingDocuments: [],
          documents: [ptl('pending')],
        ),
        reread: () => _upgrade(
          status: 'pending',
          missingDocuments: [],
          documents: [ptl(approved ? 'approved' : 'pending')],
        ),
      );
      await tester.tap(find.byKey(const ValueKey('work-upgrade-request')));
      await tester.pumpAndSettle();
      expect(find.text('ผ่านการอนุมัติแล้ว'), findsNothing);

      // The office approves the licence: a `document_status` push makes
      // workUpgradeProvider read again (it listens to ProfileUpdates).
      approved = true;
      ProviderScope.containerOf(
        tester.element(find.byType(WorkUpgradeScreen)),
      ).invalidate(workUpgradeProvider);
      await tester.pumpAndSettle();
      expect(find.text('ผ่านการอนุมัติแล้ว'), findsOneWidget);
    });

    testWidgets('a refused request shows the error and reads again', (
      tester,
    ) async {
      final requested = await _pump(
        tester,
        _upgrade(canRequest: true, missingDocuments: []),
        requestError: Exception('boom'),
      );
      await tester.tap(find.byKey(const ValueKey('work-upgrade-request')));
      await tester.pumpAndSettle();
      expect(requested, [KycTier.both]);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('409 already_pending: shows the pending state', (tester) async {
      await _pump(
        tester,
        _upgrade(canRequest: true, missingDocuments: []),
        requestError: const WorkUpgradeRefusedException(
          WorkUpgradeRefusal.alreadyPending,
        ),
        reread: () => _upgrade(status: 'pending', missingDocuments: []),
      );
      await tester.tap(find.byKey(const ValueKey('work-upgrade-request')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('work-upgrade-refused-alreadyPending')),
        findsOneWidget,
      );
      expect(
        find.textContaining('ส่งคำขอแล้ว รอเจ้าหน้าที่ตรวจ ระหว่างนี้'),
        findsOneWidget,
      );
      final button = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(const ValueKey('work-upgrade-request')),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('422 incomplete: says so and lists what is missing again', (
      tester,
    ) async {
      await _pump(
        tester,
        _upgrade(canRequest: true, missingDocuments: []),
        requestError: const WorkUpgradeRefusedException(
          WorkUpgradeRefusal.incomplete,
        ),
        // The licence expired meanwhile: the server asks for it again.
        reread: _upgrade,
      );
      await tester.tap(find.byKey(const ValueKey('work-upgrade-request')));
      await tester.pumpAndSettle();
      expect(
        find.text('ยังส่งข้อมูลไม่ครบ ส่งรายการที่เหลือแล้วกดส่งคำขออีกครั้ง'),
        findsOneWidget,
      );
      expect(find.text('ยังไม่ได้ส่ง'), findsOneWidget);
      // The missing row leads to its upload.
      await tester.tap(
        find.byKey(const ValueKey('work-upgrade-doc-public_transport_license')),
      );
      await tester.pumpAndSettle();
      expect(find.text('upload publicDrivingLicense'), findsOneWidget);
    });

    testWidgets('pending shows when it was sent', (tester) async {
      await _pump(
        tester,
        _upgrade(status: 'pending', requestedAt: '2026-12-08T10:05:00'),
      );
      expect(
        find.text('ส่งคำขอเมื่อ 8 ธ.ค. 2569 เวลา 10:05 น.'),
        findsOneWidget,
      );
    });

    testWidgets('pending: nothing to send, button off', (tester) async {
      await _pump(tester, _upgrade(status: 'pending'));
      expect(
        find.textContaining('ส่งคำขอแล้ว รอเจ้าหน้าที่ตรวจ ระหว่างนี้'),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('work-upgrade-doc-public_transport_license')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('upload'), findsNothing);
    });

    testWidgets('rejected: says why, the sent-back document reopens', (
      tester,
    ) async {
      await _pump(
        tester,
        _upgrade(
          status: 'rejected',
          reason: 'ใบขับขี่สาธารณะหมดอายุ',
          documents: [
            {
              'type': 'public_transport_license',
              'required': true,
              'uploaded': true,
              'status': 'rejected',
              'rejection_reason': 'หมดอายุ',
            },
          ],
        ),
      );
      expect(
        find.byKey(const ValueKey('work-upgrade-rejected')),
        findsOneWidget,
      );
      expect(find.textContaining('ใบขับขี่สาธารณะหมดอายุ'), findsOneWidget);
      expect(find.text('ถูกปฏิเสธ: หมดอายุ'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('work-upgrade-doc-public_transport_license')),
      );
      await tester.pumpAndSettle();
      expect(find.text('upload publicDrivingLicense'), findsOneWidget);
    });

    testWidgets('name or birth date missing: contact the office', (
      tester,
    ) async {
      await _pump(
        tester,
        _upgrade(missingProfile: ['date_of_birth'], missingDocuments: []),
      );
      expect(
        find.byKey(const ValueKey('work-upgrade-contact')),
        findsOneWidget,
      );
      expect(find.textContaining('วันเกิด'), findsOneWidget);
    });

    testWidgets('nothing to add (or approved since): points to the services', (
      tester,
    ) async {
      await _pump(tester, null);
      expect(find.byKey(const ValueKey('work-upgrade-none')), findsOneWidget);
      await tester.tap(find.text('ดูประเภทบริการ'));
      await tester.pumpAndSettle();
      expect(find.text('service'), findsOneWidget);
    });
  });

  group('card under ประเภทบริการ', () {
    Future<void> card(WidgetTester tester, WorkUpgrade u) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(body: WorkUpgradeCard(upgrade: u)),
          ),
          GoRoute(
            path: '/work-upgrade',
            builder: (_, _) => const Text('request screen'),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pump();
    }

    testWidgets('offers passengers to a food rider and opens the request', (
      tester,
    ) async {
      await card(tester, _upgrade());
      expect(find.text('เพิ่มงานรับส่งคน'), findsOneWidget);
      expect(find.textContaining('ใบขับขี่สาธารณะ'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('work-upgrade-card')));
      await tester.pumpAndSettle();
      expect(find.text('request screen'), findsOneWidget);
    });

    testWidgets('pending and rejected say so', (tester) async {
      await card(tester, _upgrade(status: 'pending'));
      expect(find.text('ส่งคำขอแล้ว รอเจ้าหน้าที่ตรวจ'), findsOneWidget);
      await card(tester, _upgrade(status: 'rejected', reason: 'รูปไม่ชัด'));
      expect(
        find.text('คำขอไม่ผ่าน: รูปไม่ชัด · แตะเพื่อแก้ไข'),
        findsOneWidget,
      );
    });
  });
}
