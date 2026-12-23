import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:massdrive/core/auth/session_notifier.dart';
import 'package:massdrive/core/models/socket_message_model.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/core/services/socket_service.dart';
import 'package:massdrive/core/theme/theme_controller.dart';
import 'package:massdrive/core/utils/map_marker_providers.dart';
import 'package:massdrive/features/call/presentation/controllers/call_availability.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/food_live/data/food_proof_photo.dart';
import 'package:massdrive/features/food_live/presentation/screens/food_live_screen.dart';
import 'package:massdrive/features/home/presentation/screens/home_screen.dart';
import 'package:massdrive/features/incoming_job/data/sources/food_delivery_api_service.dart';
import 'package:massdrive/features/incoming_job/presentation/controllers/incoming_job_controller.dart';
import 'package:massdrive/features/job_live/data/repositories/job_live_repository_impl.dart';
import 'package:massdrive/features/job_live/data/sources/job_live_api_service.dart';
import 'package:massdrive/features/job_live/domain/repositories/job_live_repository.dart';
import 'package:massdrive/features/job_live/presentation/widgets/job_cancel_listener.dart';
import 'package:massdrive/router/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's Thai font, for text as wide as on a phone (the test font's
/// square letters overflow the rows). Call from setUpAll.
Future<void> loadAppFonts() async {
  for (final family in const ['Ibm', 'Poppins']) {
    final loader = FontLoader(family);
    for (final weight in const ['regular', 'medium', 'bold']) {
      final bytes = File('assets/fonts/ibm_$weight.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

/// One order from GET /api/food/driver/orders/active (foodorder.Order).
Map<String, dynamic> foodOrder(String status, {String id = 'O1'}) => {
  'id': id,
  'customer_id': 'C1',
  'customer_name': 'คุณเอ',
  'restaurant_id': 'R1',
  'restaurant_name': 'ข้าวมันไก่ป้าศรี',
  'restaurant_address': 'ซอยอารีย์ 1',
  'restaurant_lat': 13.78,
  'restaurant_lng': 100.54,
  'driver_id': 'D1',
  'status': status,
  'delivery_lat': 13.75,
  'delivery_lng': 100.5,
  'delivery_address': '99/1 ถนนพหลโยธิน',
  'food_total': 120,
  'delivery_fee': 40,
  'total_amount': 160,
  'payment_method': 'CASH',
  'items': [
    {
      'name': 'ข้าวมันไก่',
      'quantity': 2,
      'unit_price': 60,
      'subtotal': 120,
      'notes': 'ไม่ใส่หนัง',
    },
  ],
};

/// The backend: scripted answers by path ending, and what was asked of it.
class FakeBackend implements HttpClientAdapter {
  /// Path ending → (status, body); null status = no answer (no signal).
  /// A list is used up one by one, its last answer staying.
  final answers = <String, List<(int?, Object?)>>{};
  final calls = <({String path, Object? body, Map<String, dynamic> query})>[];

  void on(String ending, int? status, [Object? body]) =>
      answers.putIfAbsent(ending, () => []).add((status, body));

  /// The orders the driver holds; none is the 404.
  void holds(List<Map<String, dynamic>> orders) {
    answers['/orders/active'] = [
      orders.isEmpty
          ? (404, {'message': 'food order not found'})
          : (200, {'batch': null, 'orders': orders}),
    ];
  }

  void offline(String ending) => answers[ending] = [(null, null)];

  int sent(String ending) => calls.where((c) => c.path.endsWith(ending)).length;

  Object? bodyOf(String ending) =>
      calls.lastWhere((c) => c.path.endsWith(ending)).body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((
      path: options.path,
      body: options.data,
      query: options.queryParameters,
    ));
    for (final MapEntry(:key, :value) in answers.entries) {
      if (!options.path.endsWith(key)) continue;
      final (status, body) = value.length > 1 ? value.removeAt(0) : value.first;
      if (status == null) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'no signal',
        );
      }
      return ResponseBody.fromString(
        jsonEncode(body ?? {'message': 'ok'}),
        status,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    return ResponseBody.fromString('Cannot find ${options.path}', 404);
  }

  @override
  void close({bool force = false}) {}
}

class FakeSocket implements SocketService {
  final frames = StreamController<SocketMessageModel>.broadcast();
  int disconnects = 0;

  void push(Map<String, dynamic> frame) =>
      frames.add(SocketMessageModel.fromJson(frame));

  @override
  Stream<SocketMessageModel> get messages => frames.stream;
  @override
  Stream<bool> get onConnectionStatus => const Stream.empty();
  @override
  bool get isConnected => false;
  @override
  void disconnect() => disconnects++;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class FakeOnline extends OnlineStatus {
  final set = <bool>[];
  @override
  OnlineStatusState build() => const OnlineStatusState(isOnline: true);
  @override
  Future<void> initStatus(BuildContext context) async {}
  @override
  Future<void> setStatus(
    bool isOnline, {
    bool force = false,
    bool skipApiCall = false,
  }) async => set.add(isOnline);
}

class _Calls extends CallAvailability {
  @override
  CallAvailabilityState build() => const CallAvailabilityState(enabled: true);
}

class _Maps extends GoogleMapsFlutterPlatform {
  @override
  Widget buildViewWithConfiguration(
    int creationId,
    void Function(int) onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) => const ColoredBox(color: Color(0xFFE8EAED), child: SizedBox.expand());
}

/// The app's own router with the live screen, the app-root cancel listener
/// and a scripted backend.
class FoodApp {
  FoodApp(this.tester);

  final WidgetTester tester;
  final backend = FakeBackend();
  final socket = FakeSocket();
  final online = FakeOnline();

  /// The camera: what it returns, one per opening (empty: closed without a
  /// picture), and how often it opened.
  final photos = <Uint8List?>[];
  int cameraOpened = 0;

  /// The upload's answers, one per try: a file key, or null for a failure.
  final uploads = <String?>[];
  int uploaded = 0;
  late final ProviderContainer container;

  IncomingJobController get jobs =>
      container.read(incomingJobControllerProvider.notifier);
  String get path => AppRouter.currentPath;

  Future<void> start(String location) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    dotenv.loadFromString(isOptional: true);
    GoogleMapsFlutterPlatform.instance = _Maps();
    JobCancellations.instance.debugReset();
    SessionNotifier.instance.setAuthenticated(true);

    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = backend;
    await getIt.reset();
    getIt.registerSingleton<Dio>(dio);
    getIt.registerSingleton<FoodDeliveryApiService>(
      FoodDeliveryApiServiceImpl(dio),
    );
    getIt.registerSingleton<JobLiveRepository>(
      JobLiveRepositoryImpl(JobLiveApiServiceImpl(dio)),
    );
    addTearDown(getIt.reset);

    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(dio),
        socketServiceProvider.overrideWithValue(socket),
        onlineStatusProvider.overrideWith(() => online),
        callAvailabilityProvider.overrideWith(_Calls.new),
        foodProofCameraProvider.overrideWithValue(() async {
          cameraOpened++;
          return photos.isEmpty ? null : photos.removeAt(0);
        }),
        foodProofUploadProvider.overrideWithValue((_) async {
          uploaded++;
          return uploads.removeAt(0) ?? (throw Exception('no signal'));
        }),
        restaurantMarkerProvider.overrideWith(
          (ref) async => BitmapDescriptor.defaultMarker,
        ),
        dropoffMarkerProvider.overrideWith(
          (ref) async => BitmapDescriptor.defaultMarker,
        ),
      ],
    );
    addTearDown(container.dispose);
    AppRouter.debugUseRouter(
      (key) => GoRouter(
        navigatorKey: key,
        initialLocation: location,
        routes: [
          for (final path in ['/splash', '/home', '/payment', '/job-live'])
            GoRoute(
              path: path,
              pageBuilder: (_, _) => NoTransitionPage(
                child: Scaffold(body: Center(child: Text('screen $path'))),
              ),
            ),
          GoRoute(
            path: '/food-live',
            pageBuilder: (_, state) => NoTransitionPage(
              child: FoodLiveScreen(initialStatus: state.extra as String?),
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: AppRouter.router,
          theme: appLightTheme,
          debugShowCheckedModeBanner: false,
          builder: (_, child) => JobCancelListener(child: child!),
        ),
      ),
    );
    await settle();
  }

  /// Opens the live screen on an order the backend has at [status].
  Future<void> open(String status, {String id = 'O1'}) async {
    backend.holds([foodOrder(status, id: id)]);
    await start('/home');
    // Not awaited: its requests only move on with the pumps in settle().
    unawaited(jobs.openFoodOrderFromPush(id));
    await settle();
  }

  /// Not pumpAndSettle: the timeline's progress bar never stops.
  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await settle();
  }

  /// Leaves the app and comes back to it.
  Future<void> background() async {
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
    await settle();
  }
}
