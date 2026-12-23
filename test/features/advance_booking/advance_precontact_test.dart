import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/advance_booking/domain/advance_contact.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/presentation/widgets/advance_contact_bar.dart';
import 'package:massdrive/features/call/domain/call_error.dart';
import 'package:massdrive/features/call/presentation/controllers/call_availability.dart';
import 'package:massdrive/features/chat/domain/chat_access.dart';

/// Pre-ride chat and calls on a held ride booked ahead (BE v1.6.29).

AdvanceRide _ride({DateTime? opensAt}) => AdvanceRide(
  id: 'r1',
  scheduledAt: DateTime.now().toUtc().add(const Duration(hours: 3)),
  contactOpensAt: opensAt,
);

class _CallingOn extends CallAvailability {
  @override
  CallAvailabilityState build() => const CallAvailabilityState(enabled: true);
}

DioException _refused(int status, Map<String, dynamic> body) => DioException(
  requestOptions: RequestOptions(path: '/api/driver/jobs/r1/chat'),
  response: Response(
    requestOptions: RequestOptions(path: '/api/driver/jobs/r1/chat'),
    statusCode: status,
    data: body,
  ),
);

void main() {
  group('contact_opens_at', () {
    test('read from งานของฉัน; absent when pre-ride contact is off', () {
      final on = AdvanceRide.fromJson({
        'id': 'r1',
        'scheduled_at': '2026-12-11T01:00:00Z',
        'contact_opens_at': '2026-12-11T00:30:00Z',
      });
      expect(on.contactOpensAt, DateTime.utc(2026, 12, 11, 0, 30));
      final off = AdvanceRide.fromJson({
        'id': 'r1',
        'scheduled_at': '2026-12-11T01:00:00Z',
      });
      expect(off.contactOpensAt, isNull);
    });

    test('off / not yet / open', () {
      final now = DateTime.utc(2026, 12, 10, 3);
      expect(advanceContactAt(_ride(), now), AdvanceContact.off);
      expect(
        advanceContactAt(
          _ride(opensAt: now.add(const Duration(minutes: 1))),
          now,
        ),
        AdvanceContact.notYet,
      );
      // A time already past means open now.
      expect(
        advanceContactAt(
          _ride(opensAt: now.subtract(const Duration(days: 1))),
          now,
        ),
        AdvanceContact.open,
      );
      expect(advanceContactAt(_ride(opensAt: now), now), AdvanceContact.open);
    });

    test('the opening time in Bangkok, with the day when not today', () {
      final now = DateTime.utc(2026, 12, 10, 3); // 10:00 Bangkok
      expect(
        advanceContactOpensText(DateTime.utc(2026, 12, 10, 13), now),
        'แชท/โทรหาลูกค้าได้ตั้งแต่ 20:00 น.',
      );
      expect(
        advanceContactOpensText(DateTime.utc(2026, 12, 11, 0, 30), now),
        'แชท/โทรหาลูกค้าได้ตั้งแต่ พรุ่งนี้ 07:30 น.',
      );
    });
  });

  group('refusals', () {
    test('a call before contact opens says when, from the response', () {
      final e = CallError(
        status: 403,
        code: 'CONTACT_NOT_OPEN',
        opensAt: DateTime.utc(2026, 12, 10, 13),
      );
      final out = callErrorOutcome(e, now: DateTime.utc(2026, 12, 10, 3));
      expect(out.message, 'แชท/โทรหาลูกค้าได้ตั้งแต่ 20:00 น.');
      expect(out.hideButton, isFalse);
      expect(e.leftTheRide, isTrue);
    });

    test('a call on a ride given back (404) hides the button', () {
      const e = CallError(status: 404);
      expect(callErrorOutcome(e).hideButton, isTrue);
      expect(e.leftTheRide, isTrue);
      expect(
        const CallError(status: 409, code: 'CALL_BUSY').leftTheRide,
        isFalse,
      );
    });

    test(
      'chat: CONTACT_NOT_OPEN keeps its time; other 403 is a plain refusal',
      () {
        final early = chatAccessDeniedFrom(
          _refused(403, {
            'code': 'CONTACT_NOT_OPEN',
            'error': 'contact not open',
            'contact_opens_at': '2026-12-10T13:00:00Z',
          }),
        )!;
        expect(early.notOpenYet, isTrue);
        expect(early.opensAt, DateTime.utc(2026, 12, 10, 13));

        final gone = chatAccessDeniedFrom(
          _refused(403, {'error': 'forbidden'}),
        )!;
        expect(gone.notOpenYet, isFalse);
        expect(gone.opensAt, isNull);
      },
    );

    test('chat: offline and server errors keep the usual handling', () {
      expect(chatAccessDeniedFrom(_refused(500, {})), isNull);
      expect(chatAccessDeniedFrom(_refused(404, {})), isNull);
      expect(
        chatAccessDeniedFrom(
          DioException(requestOptions: RequestOptions(path: '/x')),
        ),
        isNull,
      );
      expect(chatAccessDeniedFrom(Exception('x')), isNull);
    });
  });

  group('AdvanceContactBar', () {
    Future<void> pump(WidgetTester tester, AdvanceRide ride) =>
        tester.pumpWidget(
          ProviderScope(
            overrides: [callAvailabilityProvider.overrideWith(_CallingOn.new)],
            child: MaterialApp(
              home: Scaffold(
                body: AdvanceContactBar(ride: ride, now: DateTime.now()),
              ),
            ),
          ),
        );

    ButtonStyleButton button(WidgetTester tester, String key) =>
        tester.widget<ButtonStyleButton>(find.byKey(ValueKey(key)));

    testWidgets('nothing when pre-ride contact is off', (tester) async {
      await pump(tester, _ride());
      expect(find.text('แชท'), findsNothing);
      expect(find.text('โทรฟรี'), findsNothing);
    });

    testWidgets('greyed with the time before it opens', (tester) async {
      final at = DateTime.now().toUtc().add(const Duration(hours: 2));
      await pump(tester, _ride(opensAt: at));
      expect(find.textContaining('แชท/โทรหาลูกค้าได้ตั้งแต่'), findsOneWidget);
      expect(button(tester, 'advance-contact-chat-r1').onPressed, isNull);
      expect(button(tester, 'advance-contact-call-r1').onPressed, isNull);
    });

    testWidgets('usable once open', (tester) async {
      final at = DateTime.now().toUtc().subtract(const Duration(minutes: 5));
      await pump(tester, _ride(opensAt: at));
      expect(find.textContaining('แชท/โทรหาลูกค้าได้ตั้งแต่'), findsNothing);
      expect(button(tester, 'advance-contact-chat-r1').onPressed, isNotNull);
      expect(button(tester, 'advance-contact-call-r1').onPressed, isNotNull);
    });
  });
}
