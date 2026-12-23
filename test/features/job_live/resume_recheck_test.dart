import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/core/models/socket_message_model.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/core/services/socket_service.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/home/presentation/widgets/active_job_banner.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';
import 'package:massdrive/features/incoming_job/presentation/controllers/incoming_job_controller.dart';
import 'package:massdrive/features/job_live/data/repositories/job_live_repository_impl.dart';
import 'package:massdrive/features/job_live/data/sources/job_live_api_service.dart';
import 'package:massdrive/features/job_live/domain/repositories/job_live_repository.dart';
import 'package:massdrive/features/job_live/presentation/widgets/job_cancel_listener.dart';
import 'package:massdrive/router/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _active = '/api/driver/active';
const _job = '/api/driver/jobs/J1';

/// Answers by path: (status, body); no entry = no signal. A String body goes
/// out as a web page, like the login page of a public Wi-Fi.
class _Backend implements HttpClientAdapter {
  final answers = <String, (int, Object)>{};
  final asked = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked.add(options.path);
    final answer = answers[options.path];
    if (answer == null) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'no signal',
      );
    }
    final (status, body) = answer;
    return ResponseBody.fromString(
      body is String ? body : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [
          body is String ? 'text/html' : 'application/json',
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Socket implements SocketService {
  @override
  Stream<SocketMessageModel> get messages => const Stream.empty();
  @override
  Stream<bool> get onConnectionStatus => const Stream.empty();
  @override
  bool get isConnected => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Map<String, dynamic> _activeList(List<String> ids, {String type = 'RIDE'}) => {
  'active': [
    for (final id in ids)
      {'id': id, 'type': type, 'status': 'PICKED_UP', 'customer_id': 'C1'},
  ],
  'total': ids.length,
};

void main() {
  late _Backend backend;

  /// The app-root listener over a live job screen, on job J1.
  Future<void> onJob(WidgetTester tester, {bool food = false}) async {
    SharedPreferences.setMockInitialValues({});
    JobCancellations.instance.debugReset();
    backend = _Backend();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = backend;
    await getIt.reset();
    getIt.registerSingleton<Dio>(dio);
    getIt.registerSingleton<JobLiveRepository>(
      JobLiveRepositoryImpl(JobLiveApiServiceImpl(dio)),
    );
    addTearDown(getIt.reset);

    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(dio),
        socketServiceProvider.overrideWithValue(_Socket()),
      ],
    );
    addTearDown(container.dispose);

    AppRouter.debugUseRouter(
      (key) => GoRouter(
        navigatorKey: key,
        initialLocation: food ? '/food-live' : '/job-live',
        routes: [
          for (final path in ['/home', '/job-live', '/food-live'])
            GoRoute(path: path, builder: (_, _) => Scaffold(body: Text(path))),
        ],
      ),
    );
    container
        .read(incomingJobControllerProvider.notifier)
        .resumeJob(
          IncomingJobModel.fromJson({
            'id': 'J1',
            'pickup_address': 'สยาม',
            'dropoff_address': 'อโศก',
            'pickup_lat': 13.74,
            'pickup_lng': 100.53,
            'dropoff_lat': 13.73,
            'dropoff_lng': 100.56,
            'fare': 80,
            'payment_method': 'CASH',
            'service_type': food ? 'food' : 'bike',
          }),
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: AppRouter.router,
          builder: (_, child) => JobCancelListener(child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> leaveAndComeBack(WidgetTester tester) async {
    for (final s in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  void expectStillOnJob([String path = '/job-live']) {
    expect(backend.asked, contains(_active), reason: 'the check must run');
    expect(find.byType(AlertDialog), findsNothing);
    expect(AppRouter.currentPath, path);
  }

  group('back in the app and the check could not be made: the ride stays', () {
    testWidgets('no signal', (tester) async {
      await onJob(tester);
      await leaveAndComeBack(tester);
      expectStillOnJob();
    });

    testWidgets('the backend is failing', (tester) async {
      await onJob(tester);
      backend.answers[_active] = (500, {'error': 'failed to fetch'});
      await leaveAndComeBack(tester);
      expectStillOnJob();
    });

    testWidgets('a public Wi-Fi answers with its login page', (tester) async {
      await onJob(tester);
      backend.answers[_active] = (200, '<html>Please sign in</html>');
      await leaveAndComeBack(tester);
      expectStillOnJob();
    });

    testWidgets('signal lost before the ride itself was read', (tester) async {
      await onJob(tester);
      backend.answers[_active] = (200, _activeList([]));
      await leaveAndComeBack(tester);
      expect(backend.asked, contains(_job));
      expectStillOnJob();
    });

    testWidgets('the ride read fails (503, please retry)', (tester) async {
      await onJob(tester);
      backend.answers[_active] = (200, _activeList([]));
      backend.answers[_job] = (503, {'error': 'temporarily unavailable'});
      await leaveAndComeBack(tester);
      expectStillOnJob();
    });

    testWidgets('a food order, no signal', (tester) async {
      await onJob(tester, food: true);
      await leaveAndComeBack(tester);
      expect(backend.asked, isNotEmpty);
      expect(find.byType(AlertDialog), findsNothing);
      expect(AppRouter.currentPath, '/food-live');
    });
  });

  group('back in the app and the backend answered', () {
    testWidgets('still theirs: the ride stays', (tester) async {
      await onJob(tester);
      backend.answers[_active] = (200, _activeList(['J1']));
      await leaveAndComeBack(tester);
      expectStillOnJob();
    });

    testWidgets('cancelled: closes and says so', (tester) async {
      await onJob(tester);
      backend.answers[_active] = (200, _activeList([]));
      backend.answers[_job] = (200, {'id': 'J1', 'status': 'CANCELLED'});
      await leaveAndComeBack(tester);
      expect(AppRouter.currentPath, '/home');
      expect(find.text('งานถูกยกเลิก'), findsOneWidget);
    });

    testWidgets('closed by the office: says that instead', (tester) async {
      await onJob(tester);
      backend.answers[_active] = (200, _activeList([]));
      backend.answers[_job] = (200, {'id': 'J1', 'status': 'COMPLETED'});
      await leaveAndComeBack(tester);
      expect(AppRouter.currentPath, '/home');
      expect(find.text(jobClosedByAdminTitle), findsOneWidget);
    });

    testWidgets('no longer their ride (404): closes', (tester) async {
      await onJob(tester);
      backend.answers[_active] = (200, _activeList([]));
      backend.answers[_job] = (404, {'error': 'job not found'});
      await leaveAndComeBack(tester);
      expect(AppRouter.currentPath, '/home');
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('a failed check does not stop the next one', (tester) async {
      await onJob(tester);
      await leaveAndComeBack(tester);
      expectStillOnJob();
      backend.answers[_active] = (200, _activeList([]));
      backend.answers[_job] = (200, {'id': 'J1', 'status': 'CANCELLED'});
      await leaveAndComeBack(tester);
      expect(AppRouter.currentPath, '/home');
      expect(find.text('งานถูกยกเลิก'), findsOneWidget);
    });
  });

  testWidgets('the home banner copes with no signal', (tester) async {
    await onJob(tester);
    final dio = getIt<Dio>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          socketServiceProvider.overrideWithValue(_Socket()),
        ],
        child: const MaterialApp(home: Scaffold(body: ActiveJobBanner())),
      ),
    );
    await tester.pumpAndSettle();
    expect(backend.asked, contains(_active));
    expect(tester.takeException(), isNull);
    expect(find.text('งานรับส่งผู้โดยสาร'), findsNothing);
  });
}
