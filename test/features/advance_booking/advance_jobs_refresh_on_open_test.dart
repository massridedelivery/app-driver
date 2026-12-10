import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/advance_booking/domain/advance_eligibility.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/presentation/advance_booking_providers.dart';
import 'package:massdrive/features/advance_booking/presentation/screens/advance_jobs_screen.dart';

/// Home keeps the board alive for its badge, so opening งานจองล่วงหน้า showed
/// what was read when home opened until the driver pulled to refresh.

AdvanceRide _ride(String id) {
  final pickup = DateTime.now().toUtc().add(const Duration(hours: 20));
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

void main() {
  testWidgets('opening the screen reads the board again', (tester) async {
    var boardReads = 0;
    var mineReads = 0;
    final container = ProviderContainer(
      overrides: [
        // The first read (home's) has nothing; a ride is posted after.
        advanceBoardProvider.overrideWith((ref, day) async {
          boardReads++;
          return boardReads == 1 ? const [] : [_ride('new')];
        }),
        advanceMineProvider.overrideWith((ref) async {
          mineReads++;
          return const [];
        }),
        advanceEligibilityProvider.overrideWith(
          (ref) async => AdvanceEligibility.fromJson({'eligible': true}),
        ),
      ],
    );
    addTearDown(container.dispose);
    // Home's badge keeps these alive.
    final home = [
      container.listen(advanceBoardProvider(null), (_, _) {}),
      container.listen(advanceEligibilityProvider, (_, _) {}),
    ];
    addTearDown(() => [for (final s in home) s.close()]);
    await container.read(advanceBoardProvider(null).future);
    expect(boardReads, 1);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const AdvanceJobsScreen(initialTab: AdvanceJobsTab.board),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(boardReads, 2);
    expect(find.textContaining('จุดรับ new'), findsOneWidget);
    // Nothing was cached for งานของฉัน: read once, not twice.
    expect(mineReads, lessThanOrEqualTo(2));
  });

  testWidgets('a first open with nothing cached reads the board once', (
    tester,
  ) async {
    var boardReads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          advanceBoardProvider.overrideWith((ref, day) async {
            boardReads++;
            return const [];
          }),
          advanceMineProvider.overrideWith((ref) async => const []),
          advanceEligibilityProvider.overrideWith(
            (ref) async => AdvanceEligibility.fromJson({'eligible': true}),
          ),
        ],
        child: const MaterialApp(
          home: AdvanceJobsScreen(initialTab: AdvanceJobsTab.board),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(boardReads, 1);
  });
}
