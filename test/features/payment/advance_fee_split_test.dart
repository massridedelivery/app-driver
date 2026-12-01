import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/incoming_job/domain/models/driver_earnings.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';
import 'package:massdrive/features/incoming_job/presentation/controllers/incoming_job_controller.dart';
import 'package:massdrive/features/incoming_job/presentation/states/incoming_job_state.dart';
import 'package:massdrive/features/payment/presentation/screens/payment_screen.dart';
import 'package:massdrive/features/review/data/customer_review_api.dart';

/// BE v1.6.26 (fe-driver-reply-2026-12-01 §7): a ride booked ahead with a fee
/// splits the fee by its own share. commission = rate × (fare − fee +
/// waiting) + advance_fee_commission. The % line shows the first part; the
/// fee gets "ค่าจองล่วงหน้า: คุณได้ ฿{advance_fee_share}".

class _Jobs extends IncomingJobController {
  _Jobs(this.job);
  final IncomingJobModel? job;

  @override
  IncomingJobState build() => IncomingJobState(currentJob: job);
}

/// The ride A07 showed on 2026-12-01: fare ฿93 with a ฿20 fee, the demo
/// driver at 0 %: "หักค่าคอมมิชชัน 0%  −฿10".
const _a07 = {
  'commission_rate': 0,
  'commission': 10,
  'driver_net': 83,
  'advance_fee_share': 10,
  'advance_fee_commission': 10,
};

IncomingJobModel _ride(
  Map<String, dynamic> earnings, {
  Map<String, dynamic> extra = const {},
}) => IncomingJobModel.fromJson({
  'id': 'r1',
  'pickup_address': 'a',
  'dropoff_address': 'b',
  'pickup_lat': 13.8,
  'pickup_lng': 100.4,
  'dropoff_lat': 13.9,
  'dropoff_lng': 100.5,
  'fare': 93,
  'amount_due': 93,
  'advance_booking_fee': 20,
  'payment_method': 'PROMPTPAY',
  'driver_earnings': earnings,
  ...extra,
});

void main() {
  group('DriverEarnings', () {
    test("BE's example: the % on the fare without the fee, the fee apart", () {
      final e = DriverEarnings.fromJson({
        'commission_rate': 0.2,
        'commission': 40,
        'driver_net': 100,
        'advance_fee_share': 20,
        'advance_fee_commission': 20,
      })!;
      expect(e.rateCommission, 20);
      expect(e.advanceFeeLine, 'ค่าจองล่วงหน้า: คุณได้ ฿20');
      expect(e.commissionLine, 'ค่าคอม 20% (฿20) · ค่าจองล่วงหน้า: คุณได้ ฿20');
    });

    test('the A07 ride: 0 % is ฿0, the ฿10 is the fee', () {
      final e = DriverEarnings.fromJson(_a07)!;
      expect(e.rateCommission, 0);
      expect(e.commissionLine, 'ค่าคอม 0% (฿0) · ค่าจองล่วงหน้า: คุณได้ ฿10');
    });

    test('no fee: as before', () {
      final e = DriverEarnings.fromJson({
        'commission_rate': 0.2,
        'commission': 13,
        'driver_net': 50,
      })!;
      expect(e.hasAdvanceFee, isFalse);
      expect(e.advanceFeeLine, isNull);
      expect(e.commissionLine, 'ค่าคอม 20% (฿13)');
    });

    test('the ride offer reads the split from driver_earnings', () {
      final e = _ride(_a07).earnings!;
      expect(e.advanceFeeShare, 10);
      expect(e.advanceFeeCommission, 10);
    });
  });

  group('the collect screen: two boxes (design 11A)', () {
    Future<void> open(
      WidgetTester tester,
      IncomingJobModel job, {
      double amount = 93,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            incomingJobControllerProvider.overrideWith(() => _Jobs(job)),
          ],
          child: MaterialApp(
            home: PaymentScreen(service: ReviewService.ride, amount: amount),
          ),
        ),
      );
      await tester.pump();
    }

    Finder inBox(String box, String text) => find.descendant(
      of: find.byKey(ValueKey('bill-$box')),
      matching: find.text(text),
    );

    testWidgets('the A07 ride: the fee is income, no "0% −฿10"', (
      tester,
    ) async {
      await open(tester, _ride(_a07));
      // ลูกค้าจ่าย: the fare without the fee, the fee, the total.
      expect(inBox('customer', 'ค่าโดยสาร'), findsOneWidget);
      expect(inBox('customer', '฿73'), findsOneWidget);
      expect(inBox('customer', 'ค่าจองล่วงหน้า'), findsOneWidget);
      expect(inBox('customer', '฿20'), findsOneWidget);
      expect(inBox('customer', '฿93'), findsOneWidget);
      // รายได้ของคุณ: no ฿0 commission row; the share as income; the net.
      expect(find.textContaining('หักค่าคอม'), findsNothing);
      expect(find.text('−฿10'), findsNothing);
      expect(inBox('earnings', 'ค่าจองล่วงหน้า (ส่วนของคุณ)'), findsOneWidget);
      expect(inBox('earnings', '+฿10'), findsOneWidget);
      expect(inBox('earnings', '฿83'), findsOneWidget);
    });

    testWidgets('every part: toll, parking, waiting, 20 %', (tester) async {
      await open(
        tester,
        _ride(
          {
            'commission_rate': 0.2,
            'commission': 27,
            'driver_net': 121,
            'advance_fee_share': 10,
            'advance_fee_commission': 10,
          },
          extra: {
            'amount_due': 148,
            'toll_fee': 25,
            'other_fee': 20,
            'other_fee_note': 'ค่าจอดรถ',
            'waiting_fee': 10,
          },
        ),
        amount: 148,
      );
      for (final t in [
        '฿73',
        '฿20',
        '฿25',
        'ค่าอื่นๆ (ค่าจอดรถ)',
        'ค่ารอ',
        '฿10',
        '฿148',
      ]) {
        expect(inBox('customer', t), findsWidgets, reason: t);
      }
      expect(inBox('earnings', 'ค่าโดยสาร + ค่ารอ'), findsOneWidget);
      expect(inBox('earnings', '฿83'), findsOneWidget);
      expect(inBox('earnings', 'หักค่าคอม 20%'), findsOneWidget);
      expect(inBox('earnings', '−฿17'), findsOneWidget);
      expect(inBox('earnings', '+฿10'), findsOneWidget);
      expect(inBox('earnings', '+฿25'), findsOneWidget);
      expect(inBox('earnings', '+฿20'), findsOneWidget);
      expect(inBox('earnings', 'ได้เต็ม'), findsNWidgets(2));
      expect(inBox('earnings', '฿121'), findsOneWidget);
    });

    testWidgets('a ride without a fee: no fee lines', (tester) async {
      await open(
        tester,
        _ride(
          {'commission_rate': 0.2, 'commission': 19, 'driver_net': 74},
          extra: {'advance_booking_fee': 0},
        ),
      );
      expect(inBox('customer', '฿93'), findsNWidgets(2));
      expect(find.textContaining('ค่าจองล่วงหน้า'), findsNothing);
      expect(inBox('earnings', 'หักค่าคอม 20%'), findsOneWidget);
      expect(inBox('earnings', '−฿19'), findsOneWidget);
      expect(inBox('earnings', '฿74'), findsOneWidget);
    });
  });
}
