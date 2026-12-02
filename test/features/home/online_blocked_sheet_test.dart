import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/home/presentation/widgets/online_blocked_sheet.dart';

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
    late List<String> pushed;

    Future<void> open(
      WidgetTester t,
      Future<List<GateDoc>> Function() load,
    ) async {
      pushed = [];
      GoRoute stub(String path) => GoRoute(
        path: path,
        builder: (_, _) {
          pushed.add(path);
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
                  onPressed: () => showOnlineBlockedSheet(context, load: load),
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
        () async => onlineBlockers({
          'documents': [
            doc('driver_license', status: 'pending'),
            doc('vehicle_registration', uploaded: false),
          ],
        }),
      );

      expect(find.text('ยังเริ่มรับงานไม่ได้ เอกสารยังไม่ครบ'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('online-blocker-driver_license')),
        findsOneWidget,
      );
      expect(find.text('รอเจ้าหน้าที่ตรวจ'), findsOneWidget);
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
      expect(pushed, ['/document-registration/vehicle-info']);
    });

    testWidgets('only pending: says to wait', (t) async {
      await open(
        t,
        () async => onlineBlockers({
          'documents': [doc('vehicle_registration', status: 'pending')],
        }),
      );
      expect(find.text('รอเจ้าหน้าที่ตรวจเอกสาร'), findsOneWidget);
      expect(find.text('ส่งเอกสาร'), findsNothing);
    });

    testWidgets('rejected shows the reason and opens the upload', (t) async {
      await open(
        t,
        () async => onlineBlockers({
          'documents': [doc('id_card', status: 'rejected', reason: 'หมดอายุ')],
        }),
      );
      expect(find.text('ถูกส่งกลับ'), findsOneWidget);
      expect(find.text('เหตุผล: หมดอายุ'), findsOneWidget);
      await t.tap(find.text('ส่งเอกสาร'));
      await t.pumpAndSettle();
      expect(pushed, ['/document-registration/upload-document']);
    });

    testWidgets('nothing missing: no work type, no loop to the checklist', (
      t,
    ) async {
      await open(t, () async => const []);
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
      expect(pushed, ['/document-registration']);
    });
  });
}
