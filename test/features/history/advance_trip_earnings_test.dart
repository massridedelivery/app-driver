import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:massdrive/common/widgets/earnings/job_earnings_card.dart';
import 'package:massdrive/features/history/domain/models/trip_summary.dart';
import 'package:massdrive/features/history_detail/domain/entities/history_entity.dart';
import 'package:massdrive/features/history_detail/presentation/screens/widgets/your_net_income_section.dart';

/// A ride booked ahead (QA, 2026-12-10): the customer paid ฿33 with a ฿10
/// booking fee split 5/5, commission 0 %. The card read "ค่าโดยสาร +฿33,
/// หักค่าคอมมิชชัน 0% -฿5". It should read ค่าโดยสาร ฿23, ค่าจองล่วงหน้า +฿5,
/// รายได้สุทธิ ฿28, under a งานจองล่วงหน้า band.

final _pickup = DateTime(2026, 12, 10, 20, 30);

Map<String, Object?> _tripJson({bool advance = true}) => {
  'id': 'job-76e54f',
  'gross_fare': 33,
  'commission': advance ? 5 : 4,
  'commission_rate': advance ? 0 : 0.1,
  'driver_net': advance ? 28 : 29,
  'is_scheduled': advance,
  if (advance) 'scheduled_at': _pickup.toUtc().toIso8601String(),
  if (advance) 'advance_booking_fee': 10,
  if (advance) 'advance_fee_share': 5,
  if (advance) 'advance_fee_commission': 5,
};

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('th'));

  group('advanceEarningsSplit', () {
    test(
      'the fee comes out of the fare; the platform part is no commission',
      () {
        final s = advanceEarningsSplit(
          grossFare: 33,
          commission: 5,
          driverNet: 28,
          advanceFeeShare: 5,
          advanceFeeCommission: 5,
        )!;
        expect(s.fare, 23);
        expect(s.advanceFeeShare, 5);
        expect(s.commission, 0);
        expect(s.net, 28);
      },
    );

    test('a real commission stays, and the lines still add up', () {
      // ฿100 fare at 20 % (฿20) + ฿10 fee split 5/5.
      final s = advanceEarningsSplit(
        grossFare: 110,
        commission: 25,
        driverNet: 85,
        advanceFeeShare: 5,
        advanceFeeCommission: 5,
      )!;
      expect(s.fare, 100);
      expect(s.commission, 20);
      expect(s.fare + s.advanceFeeShare - s.commission, s.net);
    });

    test('no fee or not settled: none', () {
      expect(
        advanceEarningsSplit(
          grossFare: 40,
          commission: 4,
          driverNet: 36,
          advanceFeeShare: null,
          advanceFeeCommission: null,
        ),
        isNull,
      );
      expect(
        advanceEarningsSplit(
          grossFare: null,
          commission: null,
          driverNet: null,
          advanceFeeShare: 5,
          advanceFeeCommission: 5,
        ),
        isNull,
      );
    });
  });

  test('the trip list reads the booking and its fee split', () {
    final t = tripSummariesByJob({
      'data': [_tripJson()],
    })['job-76e54f']!;
    expect(t.isScheduled, isTrue);
    expect(t.scheduledAt, _pickup.toUtc());
    expect(t.advanceSplit?.fare, 23);
    expect(t.advanceSplit?.advanceFeeShare, 5);

    final plain = tripSummariesByJob({
      'data': [_tripJson(advance: false)],
    })['job-76e54f']!;
    expect(plain.isScheduled, isFalse);
    expect(plain.advanceSplit, isNull);
  });

  testWidgets('card: band, fare without the fee, the fee in green, no 0 %', (
    tester,
  ) async {
    final t = tripSummariesByJob({
      'data': [_tripJson()],
    })['job-76e54f']!;
    await _pump(
      tester,
      JobEarningsCard(
        jobId: 'job-76e54f',
        time: _pickup,
        driverNet: t.driverNet,
        advance: t.isScheduled,
        scheduledAt: t.scheduledAt,
        lines: advanceCardLines(
          t.advanceSplit!,
          commissionLabel: 'หักค่าคอมมิชชัน 0%',
        ),
      ),
    );
    expect(find.text('งานจองล่วงหน้า · นัดรับ 20:30'), findsOneWidget);
    expect(find.text('ค่าโดยสาร'), findsOneWidget);
    expect(find.text('+฿23'), findsOneWidget);
    expect(find.text('ค่าจองล่วงหน้า'), findsOneWidget);
    expect(find.text('+฿5'), findsOneWidget);
    expect(find.textContaining('หักค่าคอมมิชชัน'), findsNothing);
    expect(find.text('฿28'), findsOneWidget);
  });

  testWidgets('card: a ride not booked ahead has no band', (tester) async {
    await _pump(
      tester,
      JobEarningsCard(
        jobId: 'job-a41c2e',
        time: _pickup,
        driverNet: 36,
        lines: const [
          JobCardLine(label: 'ค่าโดยสาร', amount: 40),
          JobCardLine(label: 'หักค่าคอมมิชชัน 10%', amount: -4),
        ],
      ),
    );
    expect(find.textContaining('งานจองล่วงหน้า'), findsNothing);
    expect(find.text('-฿4'), findsOneWidget);
  });

  testWidgets('detail: ค่าโดยสาร ฿23, ค่าจองล่วงหน้า + ฿5, net ฿28', (
    tester,
  ) async {
    await _pump(
      tester,
      YourNetIncomeSection(
        data: HistoryDetailEntity(
          id: 'job-76e54f',
          dateTime: _pickup,
          pickupAddress: 'a',
          dropoffAddress: 'b',
          distanceKm: 1.55,
          durationMinute: 1,
          total: 33,
          paymentMethod: 'เงินสด',
          driverNet: 28,
          grossFare: 33,
          commission: 5,
          settledNet: 28,
          commissionRate: 0,
          advanceFeeShare: 5,
          advanceFeeCommission: 5,
          isScheduled: true,
          scheduledAt: _pickup,
        ),
      ),
    );
    expect(find.text('฿23'), findsOneWidget);
    expect(find.text('ค่าจองล่วงหน้า'), findsOneWidget);
    expect(find.text('+ ฿5'), findsOneWidget);
    expect(find.textContaining('หักค่าคอมมิชชัน'), findsNothing);
    expect(find.text('฿28'), findsOneWidget);
  });
}
