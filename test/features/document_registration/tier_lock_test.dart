import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/document_registration/domain/repositories/document_registration_repository.dart';
import 'package:massdrive/features/document_registration/presentation/controllers/registration_controller.dart';
import 'package:massdrive/features/document_registration/presentation/screens/registration_checklist_screen.dart';
import 'package:massdrive/features/document_registration/presentation/states/registration_state.dart';
import 'package:massdrive/features/document_registration/presentation/widgets/registration_ui.dart';

/// Once the application is sent, the kind of work it is reviewed by stays:
/// back leaves the checklist instead of opening the picker. Before that the
/// picker shows the kind of work saved on the server.

/// setTier never touches the repository; it only has to exist for build().
class _UnusedRepository implements DocumentRegistrationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeRegistration extends RegistrationController {
  _FakeRegistration(this._state);
  final RegistrationState _state;

  @override
  RegistrationState build() => _state;

  @override
  Future<void> fetchStatus() async {}
}

final _sentAt = DateTime.utc(2026, 12, 8, 14, 5);

Future<void> _pump(WidgetTester tester, RegistrationState state) async {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => const Text('home')),
      GoRoute(
        path: '/document-registration',
        builder: (_, _) => const RegistrationChecklistScreen(),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        registrationControllerProvider.overrideWith(
          () => _FakeRegistration(state),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  router.push('/document-registration');
  await tester.pumpAndSettle();
}

String? _selectedCard(WidgetTester tester) {
  final cards = tester
      .widgetList<RegistrationOptionCard>(find.byType(RegistrationOptionCard))
      .where((c) => c.selected);
  return cards.isEmpty ? null : cards.single.title;
}

void main() {
  test('registration/status submitted_at is read', () {
    final c = ServerChecklist.fromJson({
      'submitted_at': '2026-12-08T14:05:00Z',
      'kyc_tier': 'FOOD',
    });
    expect(c.submittedAt, _sentAt);
    expect(ServerChecklist.fromJson(const {}).submittedAt, isNull);
  });

  group('setTier', () {
    setUp(() {
      getIt.registerSingleton<DocumentRegistrationRepository>(
        _UnusedRepository(),
      );
    });
    tearDown(() => getIt.reset());

    test('does nothing once the application is sent', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(registrationControllerProvider.notifier);
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      notifier.state = RegistrationState(
        selectedTier: KycTier.food,
        server: ServerChecklist(tier: KycTier.food, submittedAt: _sentAt),
      );

      notifier.setTier(null);
      expect(
        container.read(registrationControllerProvider).selectedTier,
        KycTier.food,
      );
    });

    test('a sent application with no kind of work saved can still pick', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(registrationControllerProvider.notifier);
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      notifier.state = RegistrationState(
        server: ServerChecklist(submittedAt: _sentAt),
      );

      expect(
        container.read(registrationControllerProvider).isTierLocked,
        isFalse,
      );
    });
  });

  testWidgets('sent: back leaves the checklist, not to the picker', (
    tester,
  ) async {
    await _pump(
      tester,
      RegistrationState(
        selectedTier: KycTier.food,
        overallStatus: RegistrationStateStatus.inReview,
        server: ServerChecklist(tier: KycTier.food, submittedAt: _sentAt),
      ),
    );
    expect(find.text('ลงทะเบียนเอกสาร'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    expect(find.text('เลือกประเภทการขับขี่'), findsNothing);
  });

  testWidgets('not sent: back opens the picker on the saved kind of work', (
    tester,
  ) async {
    await _pump(
      tester,
      const RegistrationState(
        selectedTier: KycTier.ride,
        server: ServerChecklist(tier: KycTier.ride),
      ),
    );

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('เลือกประเภทการขับขี่'), findsOneWidget);
    expect(_selectedCard(tester), 'รับส่งคน (RIDE)');
  });
}
