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

IncomingJobModel _ride(Map<String, dynamic> earnings) =>
    IncomingJobModel.fromJson({
      'id': 'r1',
      'pickup_address': 'a',
      'dropoff_address': 'b',
      'pickup_lat': 13.8,
      'pickup_lng': 100.4,
      'dropoff_lat': 13.9,
      'dropoff_lng': 100.5,
      'fare': 93,
      'amount_due': 93,
      'payment_method': 'PROMPTPAY',
      'driver_earnings': earnings,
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

  group('the collect screen', () {
    Future<void> open(
      WidgetTester tester,
      Map<String, dynamic> earnings,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            incomingJobControllerProvider.overrideWith(
              () => _Jobs(_ride(earnings)),
            ),
          ],
          child: const MaterialApp(
            home: PaymentScreen(service: ReviewService.ride, amount: 93),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('the A07 ride: no "0% −฿10", the fee line instead', (
      tester,
    ) async {
      await open(tester, _a07);
      expect(find.textContaining('หักค่าคอมมิชชัน'), findsNothing);
      expect(find.text('−฿10'), findsNothing);
      expect(find.byKey(const ValueKey('payment-advance-fee')), findsOneWidget);
      expect(find.text('ค่าจองล่วงหน้า: คุณได้ ฿10'), findsOneWidget);
      expect(find.text('฿83'), findsOneWidget);
    });

    testWidgets('20 % with a fee: the % line on the fare without it', (
      tester,
    ) async {
      await open(tester, {
        'commission_rate': 0.2,
        'commission': 25,
        'driver_net': 68,
        'advance_fee_share': 10,
        'advance_fee_commission': 10,
      });
      expect(find.text('หักค่าคอมมิชชัน 20%'), findsOneWidget);
      expect(find.text('−฿15'), findsOneWidget);
      expect(find.text('ค่าจองล่วงหน้า: คุณได้ ฿10'), findsOneWidget);
    });
  });
}
