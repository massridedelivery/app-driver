import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/domain/advance_time.dart';
import 'package:massdrive/features/advance_booking/presentation/widgets/scheduled_offer_band.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';

/// The copy of the chosen driver designs (1A 2A 3A 4A 5A 6B 7A).
void main() {
  // 2026-12-01 10:40 Bangkok.
  final now = DateTime.utc(2026, 12, 1, 3, 40);
  final pastFree = AdvanceRules(
    freeReleaseUntil: DateTime.utc(2026, 11, 30, 22, 27), // 05:27 BKK
    lateReleaseFee: 60,
    setOffFrom: DateTime.utc(2026, 12, 1, 3, 27), // 10:27
    setOffBy: DateTime.utc(2026, 12, 1, 4, 7), // 11:07
    waitMinutes: 10,
  );
  final stillFree = AdvanceRules(
    freeReleaseUntil: DateTime.utc(2026, 12, 1, 16, 30), // 23:30
    lateReleaseFee: 60,
    setOffFrom: DateTime.utc(2026, 12, 2, 1, 0), // พ. 08:00
    setOffBy: DateTime.utc(2026, 12, 2, 1, 40),
  );

  group('release line (2A board, 4A mine)', () {
    test('a board ride past its free time says giving it back will cost', () {
      expect(
        releaseLine(pastFree, now, held: false),
        'รับแล้วคืนไม่ได้ฟรี · คืนมีค่าปรับ ฿60',
      );
    });

    test('a held ride past its free time says giving it back costs now', () {
      expect(releaseLine(pastFree, now, held: true), 'คืนตอนนี้มีค่าปรับ ฿60');
    });

    test('a 0 fee still counts as a late release', () {
      final noFee = AdvanceRules(
        freeReleaseUntil: pastFree.freeReleaseUntil,
        lateReleaseFee: 0,
      );
      expect(
        releaseLine(noFee, now, held: false),
        'รับแล้วคืนไม่ได้ฟรี · คืนแล้วนับเป็นการคืนงานช้า',
      );
      expect(
        releaseLine(noFee, now, held: true),
        'คืนตอนนี้ไม่มีค่าปรับ แต่นับเป็นการคืนงานช้า',
      );
    });

    test('still free reads the same on both tabs', () {
      for (final held in [true, false]) {
        expect(
          releaseLine(stillFree, now, held: held),
          'คืนฟรีถึง 1 ธ.ค. 23:30 น. · หลังจากนั้นค่าปรับ ฿60',
        );
      }
    });
  });

  group('claim dialog (3A)', () {
    test('past the free time: a warning, never a time already gone', () {
      final note = claimLateNote(pastFree, now)!;
      expect(note, contains('เลยเวลาคืนฟรีแล้ว'));
      expect(note, contains('฿60'));
      expect(note, isNot(contains('05:27')));
    });

    test('still free: no warning', () {
      expect(claimLateNote(stillFree, now), isNull);
    });
  });

  group('"กำลังไป" button (4A)', () {
    test('before the window it names the opening time', () {
      expect(startButtonLabel(stillFree, now), 'กำลังไป 08:00');
    });

    test('in the window it is plain', () {
      expect(startButtonLabel(pastFree, now), 'กำลังไป');
    });
  });

  group('offer band (6B)', () {
    test('time left until the pickup', () {
      final at = now.add(const Duration(minutes: 25));
      expect(untilPickupLabel(at, now), 'อีก 25 นาที');
      expect(
        untilPickupLabel(now.add(const Duration(seconds: 30)), now),
        'อีก 1 นาที',
      );
      expect(
        untilPickupLabel(now.add(const Duration(minutes: 65)), now),
        'อีก 1 ชม. 5 นาที',
      );
      expect(
        untilPickupLabel(now.add(const Duration(hours: 2)), now),
        'อีก 2 ชม.',
      );
      expect(untilPickupLabel(now, now), 'ถึงเวลารับแล้ว');
    });

    test('scheduledPickupAt only for a ride booked ahead', () {
      Map<String, dynamic> job(bool scheduled) => {
        'id': 'J1',
        'pickup_address': 'สยาม',
        'dropoff_address': 'อโศก',
        'pickup_lat': 13.74,
        'pickup_lng': 100.53,
        'dropoff_lat': 13.73,
        'dropoff_lng': 100.56,
        'fare': 120,
        'payment_method': 'CASH',
        'is_scheduled': scheduled,
        'scheduled_at': '2026-12-01T06:50:00Z',
      };
      expect(
        IncomingJobModel.fromJson(job(true)).scheduledPickupAt,
        DateTime.utc(2026, 12, 1, 6, 50),
      );
      expect(IncomingJobModel.fromJson(job(false)).scheduledPickupAt, isNull);
    });

    testWidgets('the band shows the Bangkok pickup time and the time left', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScheduledOfferBand(
              at: DateTime.utc(2026, 12, 1, 4, 5), // 11:05 BKK
              now: now,
            ),
          ),
        ),
      );
      expect(find.text('รับ วันนี้ 11:05 น.'), findsOneWidget);
      expect(find.text('อีก 25 นาที'), findsOneWidget);
      expect(
        find.text('งานจองล่วงหน้า · ลูกค้านัดรับตามเวลานี้'),
        findsOneWidget,
      );
    });
  });
}
