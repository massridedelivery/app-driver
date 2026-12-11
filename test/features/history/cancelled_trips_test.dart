import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/work_upgrade.dart';
import 'package:massdrive/features/history/domain/models/cancelled_trip.dart';
import 'package:massdrive/features/history/presentation/widgets/cancelled_trips_list.dart';
import 'package:massdrive/features/history/presentation/widgets/trip_status_tabs.dart';

/// BE v1.6.30: GET /api/driver/earnings/trips?status=cancelled lists rides
/// cancelled while the driver had them and rides booked ahead given back
/// late, with their money as sent.

Map<String, dynamic> _cancelled({
  String id = 'c1',
  String by = 'customer',
  double fee = 0,
  double pending = 0,
}) => {
  'id': id,
  'status': 'CANCELLED',
  'fare': 120,
  'gross_fare': null,
  'commission': null,
  'driver_net': null,
  'pickup_address': 'สยาม',
  'dropoff_address': 'สีลม',
  'cancelled_at': '2026-12-10T05:30:00Z',
  'cancelled_by': by,
  'cancel_reason': 'changed_mind',
  'is_scheduled': false,
  'cancellation_fee_to_driver': fee,
  'cancellation_fee_pending': pending,
  'late_release_fee': 0,
};

final _released = {
  'id': 'r1',
  'status': 'RELEASED',
  'fare': 0,
  'cancelled_at': '2026-12-10T02:00:00Z',
  'cancelled_by': 'driver',
  'cancel_reason': 'driver_release',
  'is_scheduled': true,
  'scheduled_at': '2026-12-11T01:00:00Z',
  'cancellation_fee_to_driver': 0,
  'cancellation_fee_pending': 0,
  'late_release_fee': -60,
};

Future<void> _card(WidgetTester tester, Map<String, dynamic> json) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CancelledTripCard(trip: CancelledTrip.fromJson(json)!),
        ),
      ),
    );

void main() {
  setUpAll(() => initializeDateFormatting('th'));

  group('CancelledTrip', () {
    test('reads cancelled and released; leaves completed trips out', () {
      final list = CancelledTrip.listFrom({
        'data': [
          _cancelled(fee: 20.5, pending: 10),
          _released,
          {'id': 'done', 'status': 'COMPLETED', 'driver_net': 90},
        ],
        'page': 1,
        'limit': 20,
      });
      expect(list.map((t) => t.id), ['c1', 'r1']);
      final c = list.first;
      expect(c.released, isFalse);
      expect(c.cancelledBy, 'customer');
      expect(c.feeToDriver, 20.5);
      expect(c.feePending, 10);
      expect(c.cancelledAt, DateTime.utc(2026, 12, 10, 5, 30));
      final r = list.last;
      expect(r.released, isTrue);
      expect(r.isScheduled, isTrue);
      expect(r.lateReleaseFee, -60);
    });

    test('who cancelled', () {
      String title(String by) =>
          CancelledTrip.fromJson(_cancelled(by: by))!.title;
      expect(title('customer'), 'ลูกค้ายกเลิก');
      expect(title('driver'), 'คุณยกเลิก');
      expect(title('admin'), 'เจ้าหน้าที่ยกเลิก');
      expect(title('system'), 'ระบบยกเลิก');
      final r = CancelledTrip.fromJson(_released)!;
      expect(r.title, 'คืนงานจองล่วงหน้า');
      expect(r.releaseReason, 'คืนงานหลังหมดเวลาคืนฟรี');
      expect(
        CancelledTrip.fromJson({
          ..._released,
          'cancel_reason': 'not_set_off',
        })!.releaseReason,
        'ไม่ได้กด "กำลังไป" ภายในเวลา',
      );
    });
  });

  group('CancelledTripCard', () {
    testWidgets('the fee paid in green, the pending share, no fare', (
      tester,
    ) async {
      await _card(tester, _cancelled(fee: 20, pending: 15));
      expect(find.text('ลูกค้ายกเลิก'), findsOneWidget);
      expect(find.text('ได้รับค่าชดเชย'), findsOneWidget);
      expect(find.text('+฿20'), findsOneWidget);
      expect(find.text('รอรับค่าชดเชย (จ่ายเมื่อลูกค้าชำระ)'), findsOneWidget);
      expect(find.text('฿15'), findsOneWidget);
      // The fare and the earnings breakdown aren't shown.
      expect(find.textContaining('120'), findsNothing);
      expect(find.textContaining('ค่าโดยสาร'), findsNothing);
      expect(find.textContaining('ค่าคอม'), findsNothing);
    });

    testWidgets('no money line when nothing moved', (tester) async {
      await _card(tester, _cancelled());
      expect(find.textContaining('฿'), findsNothing);
    });

    testWidgets('a late release: the fee once, as a deduction', (tester) async {
      await _card(tester, _released);
      expect(find.text('คืนงานจองล่วงหน้า'), findsOneWidget);
      expect(find.text('ค่าปรับคืนงานล่าช้า'), findsOneWidget);
      expect(find.text('-฿60'), findsOneWidget);
      expect(find.textContaining('--'), findsNothing);
      expect(find.textContaining('งานจองล่วงหน้า · นัดรับ'), findsOneWidget);
    });
  });

  testWidgets('the list reads pages of status=cancelled as it scrolls', (
    tester,
  ) async {
    final asked = <int>[];
    Future<List<CancelledTrip>> load(int page, int limit) async {
      asked.add(page);
      if (page > 2) return const [];
      return [
        for (var i = 0; i < limit; i++)
          CancelledTrip.fromJson(_cancelled(id: 'p$page-$i'))!,
      ];
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CancelledTripsList(load: load)),
      ),
    );
    await tester.pumpAndSettle();
    expect(asked, [1]);
    expect(find.byKey(const ValueKey('cancelled-trip-p1-0')), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    // Page 2 was full, so page 3 was read too; it was empty: the end.
    expect(asked, [1, 2, 3]);
    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(asked, [1, 2, 3]);
  });

  testWidgets('an empty cancelled list says so', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CancelledTripsList(load: (_, _) async => const []),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ยังไม่มีงานที่ถูกยกเลิก'), findsOneWidget);
  });

  testWidgets('สำเร็จ | ยกเลิก tabs', (tester) async {
    var picked = TripStatusFilter.completed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => TripStatusTabs(
              value: picked,
              onChanged: (f) => setState(() => picked = f),
            ),
          ),
        ),
      ),
    );
    expect(find.text('สำเร็จ'), findsOneWidget);
    await tester.tap(find.text('ยกเลิก'));
    await tester.pump();
    expect(picked, TripStatusFilter.cancelled);
  });

  test('work-upgrade: an earlier approved request still offers the entry', () {
    // BE v1.6.30: the office moved the driver back to FOOD after approving
    // BOTH once; target_tier follows the current tier again.
    final u = WorkUpgrade.fromJson({
      'current_tier': 'FOOD',
      'target_tier': 'BOTH',
      'status': 'approved',
    });
    expect(u, isNotNull);
    expect(u!.targetTier, KycTier.both);
    expect(u.status, WorkUpgradeStatus.none);
  });
}
