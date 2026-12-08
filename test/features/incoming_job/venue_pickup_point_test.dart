import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/presentation/widgets/advance_ride_card.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';
import 'package:massdrive/features/incoming_job/presentation/widgets/incoming_job_modal.dart';
import 'package:massdrive/features/job_live/presentation/widgets/ride_flow_widgets.dart';

/// A ride that starts inside a venue (BE v1.6.28) names its pickup point
/// ("ประตู 3"); outside a venue the field is absent and nothing shows.
Map<String, dynamic> _job({String? point}) => {
  'id': 'job-1',
  'pickup_address': 'เซ็นทรัลเวิลด์ ถนนราชดำริ',
  'dropoff_address': 'สยามพารากอน',
  'pickup_lat': 13.7466,
  'pickup_lng': 100.5393,
  'dropoff_lat': 13.7462,
  'dropoff_lng': 100.5347,
  'fare': 85,
  'payment_method': 'CASH',
  'pickup_distance_km': 1.2,
  'distance_km': 3.4,
  'pickup_point_name': ?point,
};

final _point = find.byKey(const ValueKey('pickup-point-name'));

void main() {
  group('the job', () {
    test('reads pickup_point_name; absent or blank is none', () {
      expect(
        IncomingJobModel.fromJson(_job(point: 'ประตู 3')).pickupPointLabel,
        'ประตู 3',
      );
      expect(IncomingJobModel.fromJson(_job()).pickupPointLabel, isNull);
      expect(
        IncomingJobModel.fromJson(_job(point: '  ')).pickupPointLabel,
        isNull,
      );
    });

    test('the board row reads it too', () {
      AdvanceRide ride(Map<String, dynamic> extra) => AdvanceRide.fromJson({
        'id': 'r1',
        'scheduled_at': '2026-12-09T03:00:00Z',
        ...extra,
      });
      expect(
        ride({'pickup_point_name': 'ทางออก 5'}).pickupPointName,
        'ทางออก 5',
      );
      expect(ride({}).pickupPointName, isNull);
    });
  });

  group('offer card', () {
    Future<void> pump(WidgetTester tester, Map<String, dynamic> json) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: IncomingJobModal(job: IncomingJobModel.fromJson(json)),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('shows the point name above the pickup address', (
      tester,
    ) async {
      await pump(tester, _job(point: 'ประตู 3'));
      expect(_point, findsOneWidget);
      expect(find.text('ประตู 3'), findsOneWidget);
      expect(find.text('เซ็นทรัลเวิลด์ ถนนราชดำริ'), findsOneWidget);
      // Above it, in the same stop.
      expect(
        tester.getTopLeft(_point).dy,
        lessThan(tester.getTopLeft(find.text('เซ็นทรัลเวิลด์ ถนนราชดำริ')).dy),
      );
      await tester.pumpWidget(const SizedBox());
      // Let the offer's own delayed work run out.
      await tester.pump(const Duration(minutes: 1));
    });

    testWidgets('outside a venue: nothing extra', (tester) async {
      await pump(tester, _job());
      expect(_point, findsNothing);
      expect(find.text('เซ็นทรัลเวิลด์ ถนนราชดำริ'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      // Let the offer's own delayed work run out.
      await tester.pump(const Duration(minutes: 1));
    });
  });

  group('trip screen card', () {
    Future<void> pump(WidgetTester tester, {String? point}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RideNextStopCard(
                label: 'กำลังไป · จุดรับ',
                amount: 85,
                address: 'เซ็นทรัลเวิลด์ ถนนราชดำริ',
                toDropoff: false,
                pointName: point,
              ),
            ),
          ),
        );

    testWidgets('heading to pickup: the point name, then the address', (
      tester,
    ) async {
      await pump(tester, point: 'ประตู 3');
      expect(find.text('ประตู 3'), findsOneWidget);
      expect(
        tester.getTopLeft(_point).dy,
        lessThan(tester.getTopLeft(find.text('เซ็นทรัลเวิลด์ ถนนราชดำริ')).dy),
      );
    });

    testWidgets('no point: the address alone', (tester) async {
      await pump(tester);
      expect(_point, findsNothing);
    });
  });

  testWidgets('board row shows the point name', (tester) async {
    final ride = AdvanceRide.fromJson({
      'id': 'r1',
      'scheduled_at': '2026-12-09T03:00:00Z',
      'pickup_address': 'ท่าอากาศยานสุวรรณภูมิ',
      'dropoff_address': 'สีลม',
      'pickup_point_name': 'ทางออก 5',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdvanceRideCard(
              ride: ride,
              now: DateTime.utc(2026, 12, 8, 3),
            ),
          ),
        ),
      ),
    );
    expect(find.text('ทางออก 5'), findsOneWidget);
    expect(find.text('ท่าอากาศยานสุวรรณภูมิ'), findsOneWidget);
  });
}
