import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/managers/api/api_exception.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/document_registration/domain/repositories/document_registration_repository.dart';
import 'package:massdrive/features/document_registration/domain/tier_lock.dart';
import 'package:massdrive/features/document_registration/presentation/controllers/registration_controller.dart';
import 'package:massdrive/features/document_registration/presentation/screens/registration_checklist_screen.dart';
import 'package:massdrive/features/document_registration/presentation/states/registration_state.dart';

/// BE v1.6.30: PUT /api/driver/profile refuses a different kyc_tier once the
/// application is sent (409 tier_locked). The app keeps the server's kind of
/// work and opens เพิ่มประเภทงาน instead of a generic error.

const _locked = ApiException(
  409,
  message: 'kind of work is locked',
  httpStatus: 409,
  body: {'error': 'kind of work is locked', 'code': 'tier_locked'},
);

class _LockedRepository implements DocumentRegistrationRepository {
  var saves = 0;

  @override
  Future<void> saveKycTier(KycTier tier) async {
    saves++;
    throw _locked;
  }

  @override
  Future<ServerChecklist> fetchServerChecklist() async =>
      const ServerChecklist(tier: KycTier.food);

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

  void refuse() => state = state.copyWith(
    tierLockedByServer: true,
    tierLockedNotices: state.tierLockedNotices + 1,
  );
}

void main() {
  group('isTierLockedError', () {
    test('the 409 with code tier_locked', () {
      expect(isTierLockedError(_locked), isTrue);
      final dio = DioException(
        requestOptions: RequestOptions(path: '/api/driver/profile'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/driver/profile'),
          statusCode: 409,
          data: {'error': 'x', 'code': 'tier_locked'},
        ),
      );
      expect(isTierLockedError(dio), isTrue);
    });

    test('not the other 409 (name / birthday locked) or anything else', () {
      expect(
        isTierLockedError(
          const ApiException(409, httpStatus: 409, body: {'error': 'approved'}),
        ),
        isFalse,
      );
      expect(isTierLockedError(Exception('offline')), isFalse);
    });
  });

  group('setTier refused by the server', () {
    late _LockedRepository repo;
    setUp(() {
      repo = _LockedRepository();
      getIt.registerSingleton<DocumentRegistrationRepository>(repo);
    });
    tearDown(() => getIt.reset());

    test(
      'keeps the server tier, locks the pick, asks to open the upgrade',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        // Keep it alive across the save (it is auto-disposed).
        final keep = container.listen(
          registrationControllerProvider,
          (_, _) {},
        );
        addTearDown(keep.close);
        final notifier = container.read(
          registrationControllerProvider.notifier,
        );
        // Sent from another phone: this one hasn't read submitted_at yet.
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        notifier.state = const RegistrationState(
          server: ServerChecklist(tier: KycTier.food),
        );

        notifier.setTier(KycTier.both);
        await pumpEventQueue();

        final s = container.read(registrationControllerProvider);
        expect(repo.saves, 1);
        expect(s.selectedTier, KycTier.food);
        expect(s.tierLockedByServer, isTrue);
        expect(s.isTierLocked, isTrue);
        expect(s.tierLockedNotices, 1);

        // Locked now: another pick isn't even sent.
        notifier.setTier(KycTier.ride);
        await pumpEventQueue();
        expect(repo.saves, 1);
      },
    );
  });

  testWidgets('the checklist opens เพิ่มประเภทงาน on tier_locked', (
    tester,
  ) async {
    final fake = _FakeRegistration(
      const RegistrationState(
        selectedTier: KycTier.food,
        server: ServerChecklist(tier: KycTier.food),
      ),
    );
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const Text('home')),
        GoRoute(
          path: '/document-registration',
          builder: (_, _) => const RegistrationChecklistScreen(),
        ),
        GoRoute(
          path: AppRoutes.workUpgradeNamedPage,
          builder: (_, _) => const Scaffold(body: Text('work-upgrade')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [registrationControllerProvider.overrideWith(() => fake)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.push('/document-registration');
    await tester.pumpAndSettle();
    expect(find.text('work-upgrade'), findsNothing);

    fake.refuse();
    await tester.pumpAndSettle();

    expect(find.text('work-upgrade'), findsOneWidget);
    expect(
      find.text(
        'ส่งใบสมัครแล้ว เปลี่ยนประเภทงานไม่ได้ ขอเพิ่มประเภทงานได้ที่นี่',
      ),
      findsOneWidget,
    );
  });
}
