import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/presentation/screens/advance_ride_detail_screen.dart';
import 'package:massdrive/features/job_live/presentation/widgets/ride_flow_widgets.dart';

AdvanceRide _ride({
  Duration untilPickup = const Duration(hours: 5),
  bool cashBlocked = false,
  bool conflict = false,
  String? note = 'รอหน้าล็อบบี้อาคาร B',
}) {
  final pickup = DateTime.now().toUtc().add(untilPickup);
  return AdvanceRide(
    id: 'r1',
    scheduledAt: pickup,
    pickupAddress: 'คอนโด ดิ เอ็กซ์ เซ็นทริค',
    dropoffAddress: 'ดอนเมือง อาคาร 1',
    paymentMethod: 'CASH',
    note: note,
    cashBlocked: cashBlocked,
    conflict: conflict,
    reservedAt: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
    earnings: const AdvanceEarnings(net: 232.5),
    rules: AdvanceRules(
      freeReleaseUntil: DateTime.now().toUtc().add(const Duration(hours: 2)),
      lateReleaseFee: 60,
      setOffFrom: pickup.subtract(const Duration(minutes: 60)),
      setOffBy: pickup.subtract(const Duration(minutes: 20)),
      waitMinutes: 10,
    ),
  );
}

/// Opens the page from a button and records what it popped with.
Future<List<AdvanceDetailAction?>> _open(
  WidgetTester tester,
  AdvanceRide ride, {
  required bool held,
}) async {
  final popped = <AdvanceDetailAction?>[];
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                popped.add(
                  await Navigator.of(context).push<AdvanceDetailAction>(
                    MaterialPageRoute(
                      builder: (_) => AdvanceRideDetailScreen(
                        ride: ride,
                        held: held,
                        showMap: false,
                      ),
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return popped;
}

void main() {
  group('3D: ตรวจงานก่อนรับ', () {
    testWidgets('the ride, the note, what taking it means; "รับงานนี้"', (
      tester,
    ) async {
      final popped = await _open(tester, _ride(), held: false);
      expect(find.text('ตรวจงานก่อนรับ'), findsOneWidget);
      expect(find.textContaining('ดิ เอ็กซ์ เซ็นทริค'), findsOneWidget);
      // The ride offer's pins and connector, not Material icons.
      expect(find.byType(RideStopsTimeline), findsOneWidget);
      expect(find.byIcon(Icons.location_on), findsNothing);
      expect(find.textContaining('รอหน้าล็อบบี้'), findsOneWidget);
      expect(find.text('ถ้ารับงานนี้'), findsOneWidget);
      expect(find.textContaining('คืนฟรีได้ถึง'), findsOneWidget);
      expect(find.textContaining('รอผู้โดยสารที่จุดรับได้ 10 นาที'), findsOne);
      await tester.tap(find.byKey(const ValueKey('advance-detail-claim')));
      await tester.pumpAndSettle();
      expect(popped, [AdvanceDetailAction.claim]);
    });

    testWidgets('a cash ride the wallet can\'t take: no claim', (tester) async {
      await _open(tester, _ride(cashBlocked: true), held: false);
      final button = tester.widget<FilledButton>(
        find.byKey(const ValueKey('advance-detail-claim')),
      );
      expect(button.onPressed, isNull);
      expect(find.text('เติมเงิน'), findsOneWidget);
    });
  });

  group('4.1E: a held ride\'s page', () {
    testWidgets('steps, and "กำลังไป" once it is open', (tester) async {
      final popped = await _open(
        tester,
        _ride(untilPickup: const Duration(minutes: 40)),
        held: true,
      );
      expect(find.text('รายละเอียดงาน'), findsOneWidget);
      expect(find.text('รับแล้ว'), findsOneWidget);
      expect(find.textContaining('กด "กำลังไป" ได้แล้ว'), findsOneWidget);
      expect(find.textContaining('10 นาที นับจาก'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('advance-detail-start')));
      await tester.pumpAndSettle();
      expect(popped, [AdvanceDetailAction.start]);
    });

    testWidgets('before the window: "กำลังไป" waits; "คืนงาน" pops', (
      tester,
    ) async {
      final popped = await _open(tester, _ride(), held: true);
      final start = tester.widget<FilledButton>(
        find.byKey(const ValueKey('advance-detail-start')),
      );
      expect(start.onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('advance-detail-release')));
      await tester.pumpAndSettle();
      expect(popped, [AdvanceDetailAction.release]);
    });
  });
}
