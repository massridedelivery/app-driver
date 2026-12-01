import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/features/advance_booking/data/advance_booking_api.dart';
import 'package:massdrive/features/advance_booking/domain/advance_errors.dart';
import 'package:massdrive/features/advance_booking/domain/advance_no_show.dart';
import 'package:massdrive/features/advance_booking/domain/advance_reminders.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/wallet/domain/enums/transaction_type.dart';

/// Pickup 08:00 Bangkok (01:00 UTC); "กำลังไป" 07:00–07:40.
AdvanceRide _ride(String id, {DateTime? at, double fee = 60}) {
  final pickup = at ?? DateTime.utc(2026, 12, 3, 1);
  return AdvanceRide(
    id: id,
    scheduledAt: pickup,
    pickupAddress: 'สนามบินดอนเมือง',
    dropoffAddress: 'อารีย์',
    rules: AdvanceRules(
      lateReleaseFee: fee,
      setOffFrom: pickup.subtract(const Duration(minutes: 60)),
      setOffBy: pickup.subtract(const Duration(minutes: 20)),
      waitMinutes: 10,
    ),
  );
}

/// Answers every request with [status] and [body].
class _Answer implements HttpClientAdapter {
  _Answer(this.status, this.body);

  final int status;
  final Map<String, dynamic> body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

AdvanceBookingApi _api(int status, Map<String, dynamic> body) =>
    AdvanceBookingApi(Dio()..httpClientAdapter = _Answer(status, body));

void main() {
  group('reminders on the phone', () {
    final evening = DateTime.utc(2026, 12, 2, 13); // 20:00 the day before

    test('one when "กำลังไป" opens, one before the deadline', () {
      final plan = planAdvanceReminders([_ride('r1')], evening);
      expect(plan.map((r) => r.kind), [
        AdvanceReminderKind.open,
        AdvanceReminderKind.lastCall,
      ]);
      expect(plan[0].at, DateTime.utc(2026, 12, 3, 0)); // 07:00
      expect(plan[1].at, DateTime.utc(2026, 12, 3, 0, 25)); // 07:25
      expect(plan[0].title, 'ถึงเวลากด "กำลังไป" แล้ว');
      expect(plan[0].body, contains('08:00 น.'));
      expect(plan[0].body, contains('ก่อน 07:40 น.'));
      expect(plan[1].body, contains('ค่าปรับ ฿60'));
      expect(plan[1].payload, '/advance-jobs?job=r1');
    });

    test('no fee: says it counts as a late release', () {
      final plan = planAdvanceReminders([_ride('r1', fee: 0)], evening);
      expect(plan.last.body, contains('นับเป็นการคืนงานช้า'));
    });

    test('nothing for a time already past', () {
      final at = DateTime.utc(2026, 12, 3, 0, 10); // 07:10, window open
      final plan = planAdvanceReminders([_ride('r1')], at);
      expect(plan.map((r) => r.kind), [AdvanceReminderKind.lastCall]);
      final late = DateTime.utc(2026, 12, 3, 0, 30); // 07:30
      expect(planAdvanceReminders([_ride('r1')], late), isEmpty);
    });

    test('9B: 20:00 the evening before a morning pickup', () {
      final afternoon = DateTime.utc(2026, 12, 2, 8); // 15:00 the day before
      final plan = planAdvanceReminders([_ride('r1')], afternoon);
      expect(plan.map((r) => r.kind), [
        AdvanceReminderKind.eve,
        AdvanceReminderKind.open,
        AdvanceReminderKind.lastCall,
      ]);
      expect(plan.first.at, DateTime.utc(2026, 12, 2, 13)); // 20:00 Bangkok
      expect(plan.first.title, 'พรุ่งนี้มีงานจอง 08:00 น.');
      expect(plan.first.body, startsWith('สนามบินดอนเมือง → อารีย์\n'));
      expect(plan.first.body, contains('ได้ตั้งแต่ 07:00 น.'));
      expect(plan.first.payload, '/advance-jobs?job=r1');
    });

    test('9B: none for an afternoon pickup, none once 20:00 has passed', () {
      final afternoon = DateTime.utc(2026, 12, 2, 8);
      final pickupAt14 = _ride('r2', at: DateTime.utc(2026, 12, 3, 7));
      expect(
        planAdvanceReminders([pickupAt14], afternoon).map((r) => r.kind),
        isNot(contains(AdvanceReminderKind.eve)),
      );
      final claimedLate = DateTime.utc(2026, 12, 2, 14); // 21:00
      expect(
        planAdvanceReminders([_ride('r1')], claimedLate).map((r) => r.kind),
        [AdvanceReminderKind.open, AdvanceReminderKind.lastCall],
      );
    });

    test('9B: a pickup just after midnight is reminded the evening before', () {
      final at0030 = _ride('r3', at: DateTime.utc(2026, 12, 2, 17, 30));
      final plan = planAdvanceReminders([at0030], DateTime.utc(2026, 12, 2, 5));
      expect(plan.first.kind, AdvanceReminderKind.eve);
      expect(plan.first.at, DateTime.utc(2026, 12, 2, 13)); // 20:00, 2 Dec
    });

    test('ids are stable, distinct, and in their own block', () {
      final a = advanceReminderId('ride-a', AdvanceReminderKind.open);
      expect(advanceReminderId('ride-a', AdvanceReminderKind.open), a);
      expect(
        advanceReminderId('ride-a', AdvanceReminderKind.lastCall),
        isNot(a),
      );
      expect(advanceReminderId('ride-b', AdvanceReminderKind.open), isNot(a));
      expect(
        advanceReminderId('ride-a', AdvanceReminderKind.eve),
        isNot(advanceReminderId('ride-a', AdvanceReminderKind.lastCall)),
      );
      for (final id in [
        a,
        advanceReminderId('ride-a', AdvanceReminderKind.eve),
        advanceReminderId('ride-a', AdvanceReminderKind.lastCall),
        advanceReminderId('x' * 64, AdvanceReminderKind.lastCall),
      ]) {
        expect(isAdvanceReminderId(id), isTrue);
        expect(id, lessThan(0x7FFFFFFF));
      }
      expect(isAdvanceReminderId(0x10B), isFalse);
    });
  });

  group('home: next held ride', () {
    test('the soonest ride, before "กำลังไป" opens', () {
      final later = _ride('later', at: DateTime.utc(2026, 12, 4, 1));
      final next = nextHeldRide([
        later,
        _ride('soon'),
      ], DateTime.utc(2026, 12, 2, 13))!;
      expect(next.ride.id, 'soon');
      expect(next.stage, NextRideStage.upcoming);
      expect(next.title, 'งานจองถัดไป · รับ พรุ่งนี้ 08:00 น.');
      expect(next.subtitle, 'กด "กำลังไป" ได้ตั้งแต่ 07:00 น.');
    });

    test('once open: the deadline and what missing it costs', () {
      final next = nextHeldRide([
        _ride('r1'),
      ], DateTime.utc(2026, 12, 3, 0, 5))!;
      expect(next.stage, NextRideStage.setOffOpen);
      expect(next.title, 'งานจองรับ 08:00 น. · สนามบินดอนเมือง');
      expect(
        next.subtitle,
        'กดก่อน 07:40 น. ไม่งั้นงานจะถูกส่งต่อและมีค่าปรับ ฿60',
      );
    });

    test('none past the deadline, none without rides', () {
      expect(
        nextHeldRide([_ride('r1')], DateTime.utc(2026, 12, 3, 0, 41)),
        isNull,
      );
      expect(nextHeldRide(const [], DateTime.utc(2026, 12, 3)), isNull);
    });
  });

  group('"ลูกค้าไม่มา" and the CANCELLED frame', () {
    setUp(JobCancellations.instance.debugReset);

    test('the frame that beats the reply reads as the no-show', () async {
      final events = <JobCancelEvent>[];
      final sub = JobCancellations.instance.events.listen(events.add);
      JobCancellations.instance.markOwnEnding('j1', noShowClosedMessage);
      // BE v1.6.26's frame: no cancelled_by.
      JobCancellations.instance.report(
        jobCancelFromSocket('job_status', {
          'type': 'job_status',
          'job_id': 'j1',
          'status': 'CANCELLED',
          'cancellation_fee': 50,
        }, null)!,
      );
      JobCancellations.instance.report(
        const JobCancelEvent('j1', message: noShowClosedMessage),
      );
      await Future<void>.delayed(Duration.zero);
      expect(events, hasLength(1));
      expect(events.single.message, noShowClosedMessage);
      await sub.cancel();
    });

    test('a failed no-show leaves other cancels as they were', () async {
      final events = <JobCancelEvent>[];
      final sub = JobCancellations.instance.events.listen(events.add);
      JobCancellations.instance.markOwnEnding('j2', noShowClosedMessage);
      JobCancellations.instance.clearOwnEnding('j2');
      JobCancellations.instance.report(
        const JobCancelEvent('j2', cancelledBy: 'customer'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(events.single.message, isNull);
      await sub.cancel();
    });
  });

  group('wallet rows from BE v1.6.26', () {
    test('typed, not "ปรับยอด"', () {
      expect(
        TransactionType.fromString('ADVANCE_CANCEL_PENALTY'),
        TransactionType.advanceCancelPenalty,
      );
      expect(
        TransactionType.fromString('LOAN_REPAYMENT').toApiString(),
        'LOAN_REPAYMENT',
      );
    });

    test('Thai labels, by sign where it matters', () {
      expect(
        walletRowLabel('ADVANCE_CANCEL_PENALTY', -60),
        'ค่าปรับคืนงานจองล่วงหน้า',
      );
      expect(
        walletRowLabel('ADVANCE_CANCEL_PENALTY', 60),
        'คืนค่าปรับคืนงานจองล่วงหน้า',
      );
      expect(
        walletRowLabel('CANCELLATION_COMPENSATION', 25),
        'ค่าชดเชยลูกค้ายกเลิก',
      );
      expect(walletRowLabel('LOAN_DISBURSEMENT', 5000), 'รับเงินสินเชื่อ');
      expect(walletRowLabel('LOAN_REPAYMENT', -500), 'ชำระสินเชื่อ');
      expect(walletRowLabel('LOAN_REPAYMENT', 30), 'คืนดอกเบี้ยสินเชื่อ');
      expect(walletRowLabel('FARE_PAYMENT', 100), isNull);
    });
  });

  group('CANNOT_START', () {
    const body = {'code': 'CANNOT_START', 'error': 'claim: connection reset'};

    test('kept for "กำลังไป"', () async {
      await expectLater(
        _api(422, body).start('r1'),
        throwsA(
          isA<AdvanceBookingException>().having(
            (e) => e.code,
            'code',
            'CANNOT_START',
          ),
        ),
      );
    });

    test('a claim never says "ยังเริ่มงานนี้ไม่ได้"', () async {
      try {
        await _api(422, body).claim('r1');
        fail('should throw');
      } on AdvanceBookingException catch (e) {
        expect(e.code, isNull);
        expect(e.messageFor(), 'ทำรายการไม่สำเร็จ กรุณาลองใหม่อีกครั้ง');
      }
    });

    test('known codes still come through on a claim', () async {
      try {
        await _api(409, {'code': 'ALREADY_TAKEN'}).claim('r1');
        fail('should throw');
      } on AdvanceBookingException catch (e) {
        expect(e.code, 'ALREADY_TAKEN');
      }
    });
  });
}
