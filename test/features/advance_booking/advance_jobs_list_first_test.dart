import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/advance_booking/domain/advance_eligibility.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/presentation/advance_booking_providers.dart';
import 'package:massdrive/features/advance_booking/presentation/screens/advance_jobs_screen.dart';

AdvanceRide _ride(String id, Duration untilPickup) {
  final pickup = DateTime.now().toUtc().add(untilPickup);
  return AdvanceRide(
    id: id,
    scheduledAt: pickup,
    pickupAddress: 'จุดรับ $id',
    dropoffAddress: 'จุดส่ง $id',
    rules: AdvanceRules(
      lateReleaseFee: 60,
      setOffFrom: pickup.subtract(const Duration(minutes: 60)),
      setOffBy: pickup.subtract(const Duration(minutes: 20)),
    ),
  );
}

Future<void> _pump(WidgetTester tester, {String? highlight}) async {
  final held = [
    _ride('r1', const Duration(minutes: 40)),
    _ride('r2', const Duration(hours: 20)),
  ];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        advanceMineProvider.overrideWith((ref) async => held),
        advanceBoardProvider.overrideWith((ref, day) async => const []),
        advanceEligibilityProvider.overrideWith(
          (ref) async => AdvanceEligibility.fromJson({'eligible': true}),
        ),
      ],
      child: MaterialApp(home: AdvanceJobsScreen(highlightJobId: highlight)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('from the home card (a marked ride): the list, not the page', (
    tester,
  ) async {
    await _pump(tester, highlight: 'r1');
    expect(find.text('รายละเอียดงาน'), findsNothing);
    expect(find.textContaining('จุดรับ r1'), findsOneWidget);
    expect(find.text('งานที่เลือก'), findsOneWidget);
  });

  testWidgets('งานว่าง → งานของฉัน again: still the list', (tester) async {
    await _pump(tester, highlight: 'r1');
    await tester.tap(find.text('งานว่าง'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('งานของฉัน'));
    await tester.pumpAndSettle();
    expect(find.text('รายละเอียดงาน'), findsNothing);
    expect(find.textContaining('จุดรับ r1'), findsOneWidget);
  });

  testWidgets('tapping a ride opens its page', (tester) async {
    await _pump(tester);
    await tester.tap(find.textContaining('จุดรับ r2'));
    await tester.pumpAndSettle();
    expect(find.text('รายละเอียดงาน'), findsOneWidget);
  });
}
