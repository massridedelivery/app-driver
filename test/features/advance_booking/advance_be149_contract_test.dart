import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/common/widgets/job/customer_note_box.dart';
import 'package:massdrive/features/advance_booking/domain/advance_errors.dart';
import 'package:massdrive/features/advance_booking/domain/advance_pushes.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';

/// Backend v1.6.26 (mass-delivery-api #148, #149, #150): what the board
/// answers now.

AdvanceBookingException _refusal(int status, Map<String, dynamic> body) {
  final req = RequestOptions(path: '/api/driver/advance-jobs/r1/start');
  return AdvanceBookingException.from(
    DioException(
      requestOptions: req,
      response: Response(requestOptions: req, statusCode: status, data: body),
    ),
  );
}

final _now = DateTime.utc(2026, 12, 3, 0, 30); // 07:30 Bangkok

AdvanceRules _rules({int grace = 0, double fee = 60}) => AdvanceRules(
  freeReleaseUntil: DateTime.utc(2026, 12, 2, 19), // already past
  lateReleaseFee: fee,
  claimGraceMinutes: grace,
);

void main() {
  group('A1: the note on a job (store build parsing)', () {
    test('a job with note and any unknown field still parses', () {
      final j = IncomingJobModel.fromJson({
        'id': 'J',
        'pickup_address': 'A',
        'dropoff_address': 'B',
        'pickup_lat': 13.0,
        'pickup_lng': 100.0,
        'dropoff_lat': 13.1,
        'dropoff_lng': 100.1,
        'fare': 74,
        'payment_method': 'CASH',
        'note': 'รอหน้าประตู 4 มีกระเป๋าใหญ่ 2 ใบ',
        'some_future_field': {'x': 1},
      });
      expect(j.jobId, 'J');
      expect(j.note, 'รอหน้าประตู 4 มีกระเป๋าใหญ่ 2 ใบ');
    });
  });

  group('board ride fields', () {
    test('cash_blocked, note and claim_grace_minutes are read', () {
      final r = AdvanceRide.fromJson({
        'id': 'r1',
        'scheduled_at': '2026-12-03T01:00:00Z',
        'cash_blocked': true,
        'note': 'โทรหาก่อนถึง',
        'rules': {'claim_grace_minutes': 5, 'late_release_fee': 60},
      });
      expect(r.cashBlocked, isTrue);
      expect(r.note, 'โทรหาก่อนถึง');
      expect(r.rules!.claimGraceMinutes, 5);
    });

    test('an older server: none of them', () {
      final r = AdvanceRide.fromJson({
        'id': 'r1',
        'scheduled_at': '2026-12-03T01:00:00Z',
        'rules': <String, dynamic>{},
      });
      expect(r.cashBlocked, isFalse);
      expect(r.note, isNull);
      expect(r.rules!.claimGraceMinutes, 0);
    });
  });

  group('B1: free release for 5 minutes after a claim', () {
    test('the pre-claim warning names the grace', () {
      expect(
        claimLateNote(_rules(grace: 5), _now),
        'งานนี้ใกล้เวลารับแล้ว คืนงานได้ฟรีภายใน 5 นาทีหลังรับ '
        'หลังจากนั้นเสียค่าปรับ ฿60 และนับเป็นการคืนงานช้า',
      );
    });

    test('without grace the first part is left out', () {
      expect(
        claimLateNote(_rules(), _now),
        'งานนี้ใกล้เวลารับแล้ว ถ้ารับแล้วคืนงานจะเสียค่าปรับ ฿60 '
        'และนับเป็นการคืนงานช้า',
      );
    });

    test('the board line says the first minutes are free', () {
      expect(
        releaseLine(_rules(grace: 5), _now, held: false),
        'คืนฟรีได้ภายใน 5 นาทีหลังรับ · หลังจากนั้นค่าปรับ ฿60',
      );
      // A held ride's free_release_until already includes the grace.
      expect(
        releaseLine(_rules(grace: 5), _now, held: true),
        'คืนตอนนี้มีค่าปรับ ฿60',
      );
    });
  });

  group('B2: CANNOT_START reasons', () {
    String text(String? reason) => _refusal(422, {
      'code': 'CANNOT_START',
      if (reason != null) 'reason': reason,
      'error': 'x',
    }).messageFor();

    test('each reason its own line', () {
      expect(
        text('ON_ANOTHER_JOB'),
        'จบงานที่ทำอยู่ก่อน แล้วกด "กำลังไป" อีกครั้ง',
      );
      expect(
        text('DRIVER_OFFLINE'),
        'เปิดรับงานก่อน แล้วกด "กำลังไป" อีกครั้ง',
      );
      expect(text('CASH_JOBS_BLOCKED'), 'เติมเงินเพื่อรับงานเงินสด');
      expect(text('VEHICLE_TYPE_NOT_YOURS'), 'งานนี้ไม่ตรงกับประเภทรถของคุณ');
      expect(text('ALREADY_TAKEN'), 'งานนี้ถูกส่งต่อแล้ว');
    });

    test('an unknown or missing reason: the general line', () {
      expect(text('SOMETHING_NEW'), startsWith('ยังเริ่มงานนี้ไม่ได้'));
      expect(text(null), startsWith('ยังเริ่มงานนี้ไม่ได้'));
    });
  });

  group('B3–B10: new codes', () {
    test('Thai for each', () {
      expect(
        _refusal(409, {'code': 'SETTING_OFF'}).messageFor(),
        'กำลังเริ่มงาน ลองใหม่อีกครั้ง',
      );
      expect(
        _refusal(409, {'code': 'CASH_JOBS_BLOCKED'}).messageFor(),
        'เติมเงินเพื่อรับงานเงินสด',
      );
      expect(
        _refusal(409, {'code': 'TOO_FAR'}).messageFor(),
        'งานนี้อยู่ไกลจากตำแหน่งของคุณเกินไป',
      );
    });

    test('SETTING_OFF and CASH_JOBS_BLOCKED re-read the lists', () {
      expect(_refusal(409, {'code': 'SETTING_OFF'}).staleRide, isTrue);
      expect(_refusal(409, {'code': 'CASH_JOBS_BLOCKED'}).staleRide, isTrue);
    });

    test('500 INTERNAL, or any 5xx: the generic line', () {
      const generic = 'ทำรายการไม่สำเร็จ กรุณาลองใหม่อีกครั้ง';
      expect(
        _refusal(500, {
          'code': 'INTERNAL',
          'error': 'something went wrong, please try again',
        }).messageFor(),
        generic,
      );
      expect(_refusal(502, {}).messageFor(), generic);
      expect(_refusal(409, {'code': 'BRAND_NEW'}).messageFor(), generic);
    });
  });

  group('B6: pushes that take a ride away cancel its reminders', () {
    test('released, cancelled, unassigned: that ride', () {
      for (final type in [
        'advance_job_released',
        'advance_job_cancelled',
        'advance_job_unassigned',
      ]) {
        expect(advancePushDroppedRide({'type': type, 'job_id': 'r1'}), 'r1');
      }
    });

    test('reminders and assignments keep it', () {
      for (final type in ['drv_t60', 'drv_set_off', 'advance_job_assigned']) {
        expect(advancePushDroppedRide({'type': type, 'job_id': 'r1'}), isNull);
      }
      expect(advancePushDroppedRide({'type': 'job_offer'}), isNull);
    });
  });

  group('B8: the note on screen', () {
    Future<void> pump(WidgetTester tester, String? note) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 280, child: CustomerNoteBox(note: note)),
        ),
      ),
    );

    testWidgets('plain text, wrapped', (tester) async {
      const long =
          'รอที่ประตู 4 ชั้น 2 ฝั่งผู้โดยสารขาเข้า มีกระเป๋าเดินทางใบใหญ่ 2 ใบ '
          'และรถเข็นเด็ก 1 คัน โทรหาก่อนถึงประมาณ 10 นาที https://example.com';
      await pump(tester, long);
      expect(find.byKey(const ValueKey('customer-note')), findsOneWidget);
      expect(find.textContaining('https://example.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('nothing when absent or blank', (tester) async {
      await pump(tester, null);
      expect(find.byKey(const ValueKey('customer-note')), findsNothing);
      await pump(tester, '   ');
      expect(find.byKey(const ValueKey('customer-note')), findsNothing);
    });
  });
}
