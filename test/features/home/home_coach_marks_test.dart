import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/home/presentation/widgets/home_coach_marks.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A stand-in home with the four tour targets, top to bottom, and the
/// "งานจองล่วงหน้า" menu when [advance] (its admin switch is on).
class _FakeHome extends StatelessWidget {
  const _FakeHome({this.advance = false});

  final bool advance;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        const Spacer(),
        SizedBox(
          key: HomeCoachMarks.onlineButton,
          width: 200,
          height: 52,
          child: const Text('online'),
        ),
        SizedBox(
          key: HomeCoachMarks.statusCard,
          width: 300,
          height: 40,
          child: const Text('status'),
        ),
        Row(
          children: [
            SizedBox(key: HomeCoachMarks.incomeMenu, width: 60, height: 60),
            SizedBox(key: HomeCoachMarks.serviceMenu, width: 60, height: 60),
            if (advance)
              SizedBox(key: HomeCoachMarks.advanceMenu, width: 60, height: 60),
          ],
        ),
        const SizedBox(height: 40),
      ],
    ),
  );
}

Future<bool> _seen() async =>
    (await SharedPreferences.getInstance()).getBool(HomeCoachMarks.seenKey) ??
    false;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('first visit: 4 steps, ถัดไป to the end, then never again', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _FakeHome()));
    final ctx = tester.element(find.byType(_FakeHome));

    HomeCoachMarks.maybeShow(ctx);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.text('กดเพื่อเริ่มรับงาน'), findsOneWidget);
    expect(find.text('1/4'), findsOneWidget);
    expect(find.text('ข้าม'), findsOneWidget);

    for (final title in ['สถานะการรับงาน', 'รายได้ของคุณ', 'ประเภทบริการ']) {
      await tester.tap(find.text('ถัดไป'));
      await tester.pump();
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('4/4'), findsOneWidget);
    expect(find.text('ข้าม'), findsNothing);

    await tester.tap(find.text('เริ่มใช้งาน'));
    await tester.pumpAndSettle();
    expect(find.byType(CoachMarksOverlay), findsNothing);
    expect(await _seen(), isTrue);

    // Seen: the next home visit stays quiet (it only waits a little for
    // the advance menu, which this home doesn't have).
    HomeCoachMarks.maybeShow(ctx);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 700));
    }
    expect(find.byType(CoachMarksOverlay), findsNothing);
  });

  testWidgets('ข้าม ends the tour and counts as seen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: _FakeHome()));
    HomeCoachMarks.show(tester.element(find.byType(_FakeHome)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ข้าม'));
    await tester.pumpAndSettle();
    expect(find.byType(CoachMarksOverlay), findsNothing);
    expect(await _seen(), isTrue);
  });

  testWidgets('replay from Settings: reset makes it show again', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({HomeCoachMarks.seenKey: true});
    await HomeCoachMarks.reset();
    await tester.pumpWidget(const MaterialApp(home: _FakeHome()));

    HomeCoachMarks.maybeShow(tester.element(find.byType(_FakeHome)));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('กดเพื่อเริ่มรับงาน'), findsOneWidget);

    // Close it so the next test doesn't start with a tour still open.
    await tester.tap(find.text('ข้าม'));
    await tester.pumpAndSettle();
  });

  testWidgets('targets that mount late (just approved) still get the tour', (
    tester,
  ) async {
    final ready = ValueNotifier(false);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<bool>(
          key: const Key('home'),
          valueListenable: ready,
          builder: (_, on, _) =>
              on ? const _FakeHome() : const Scaffold(body: SizedBox()),
        ),
      ),
    );

    HomeCoachMarks.maybeShow(tester.element(find.byKey(const Key('home'))));
    // First check: the verified sheet isn't there yet.
    await tester.pump(const Duration(milliseconds: 650));
    ready.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(find.text('กดเพื่อเริ่มรับงาน'), findsOneWidget);

    // Close it: a tour left open keeps the next test's from showing.
    await tester.tap(find.text('ข้าม'));
    await tester.pumpAndSettle();
  });

  group('งานจองล่วงหน้า', () {
    Future<void> play(WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: _FakeHome(advance: true)),
      );
      HomeCoachMarks.maybeShow(tester.element(find.byType(_FakeHome)));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
    }

    testWidgets('first visit with the menu: 5 steps, the advance one last', (
      tester,
    ) async {
      await play(tester);
      expect(find.text('1/5'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('ถัดไป'));
        await tester.pump();
      }
      expect(find.text('งานจองล่วงหน้า'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
      await tester.tap(find.text('เริ่มใช้งาน'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(HomeCoachMarks.advanceSeenKey), isTrue);
    });

    testWidgets('saw the tour before the menu: only the new step, once', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({HomeCoachMarks.seenKey: true});
      await play(tester);
      expect(find.text('งานจองล่วงหน้า'), findsOneWidget);
      expect(find.text('1/1'), findsOneWidget);
      await tester.tap(find.text('เริ่มใช้งาน'));
      await tester.pumpAndSettle();

      HomeCoachMarks.maybeShow(tester.element(find.byType(_FakeHome)));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.byType(CoachMarksOverlay), findsNothing);
    });

    testWidgets('menu off: the advance step stays out and unseen', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({HomeCoachMarks.seenKey: true});
      await tester.pumpWidget(const MaterialApp(home: _FakeHome()));
      HomeCoachMarks.maybeShow(tester.element(find.byType(_FakeHome)));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 700));
      }
      expect(find.byType(CoachMarksOverlay), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(HomeCoachMarks.advanceSeenKey), isNull);
    });
  });
}
