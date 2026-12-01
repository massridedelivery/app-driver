import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/presentation/advance_booking_providers.dart';
import 'package:massdrive/features/advance_booking/presentation/widgets/advance_next_ride_card.dart';

AdvanceRide _ride(Duration untilPickup) {
  final pickup = DateTime.now().toUtc().add(untilPickup);
  return AdvanceRide(
    id: 'r1',
    scheduledAt: pickup,
    pickupAddress: 'สนามบินดอนเมือง',
    rules: AdvanceRules(
      lateReleaseFee: 60,
      setOffFrom: pickup.subtract(const Duration(minutes: 60)),
      setOffBy: pickup.subtract(const Duration(minutes: 20)),
    ),
  );
}

Future<void> _pump(WidgetTester tester, List<AdvanceRide> held) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [advanceMineProvider.overrideWith((ref) async => held)],
      child: const MaterialApp(home: Scaffold(body: AdvanceNextRideCard())),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('8.1C: once "กำลังไป" is open, one orange row with the button', (
    tester,
  ) async {
    await _pump(tester, [_ride(const Duration(minutes: 40))]);
    expect(find.textContaining('สนามบินดอนเมือง'), findsOneWidget);
    expect(find.textContaining('ค่าปรับ ฿60'), findsOneWidget);
    expect(find.text('ดูงาน'), findsNothing);
    final start = find.byKey(const ValueKey('advance-next-ride-start'));
    expect(start, findsOneWidget);
    // One row: the button sits beside the lines, on one line itself.
    final card = tester.getRect(
      find.byKey(const ValueKey('advance-next-ride')),
    );
    final button = tester.getRect(start);
    expect(button.right, greaterThan(card.center.dx));
    expect(button.height, lessThan(60));
    expect(card.height, lessThan(110));
  });

  testWidgets('before it opens: a quiet card, no "กำลังไป"', (tester) async {
    await _pump(tester, [_ride(const Duration(hours: 5))]);
    expect(find.textContaining('งานจองถัดไป'), findsOneWidget);
    expect(find.byKey(const ValueKey('advance-next-ride-start')), findsNothing);
  });

  testWidgets('nothing without held rides', (tester) async {
    await _pump(tester, const []);
    expect(find.byKey(const ValueKey('advance-next-ride')), findsNothing);
  });
}
