import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/core/services/push_notification_service.dart';
import 'package:massdrive/features/food_live/domain/food_push.dart';
import 'package:massdrive/router/app_routes.dart';

import 'food_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  test('which pushes open an order', () {
    for (final type in ['driver_assigned', 'order_ready']) {
      expect(foodOrderIdFromPush({'type': type, 'order_id': 'O1'}), 'O1');
      expect(
        foodOrderIdFromPush({'type': type, 'route': '/food-live/O1'}),
        'O1',
      );
      expect(foodOrderIdFromPush({'type': type}), isNull);
    }
    expect(
      foodOrderIdFromPush({'type': 'order_cancelled', 'order_id': 'O1'}),
      isNull,
    );
    expect(foodOrderIdFromRoute(foodLivePayload('O1')), 'O1');
    expect(foodOrderIdFromRoute('/food-live'), isNull);
    expect(foodOrderIdFromRoute('/wallet/O1'), isNull);
    expect(foodOrderIdFromRoute(null), isNull);
  });

  test('the order_cancelled push reads reason, else status', () {
    JobCancelEvent? read(Map<String, dynamic> d) =>
        jobCancelFromPush({'type': 'order_cancelled', ...d});
    expect(
      read({'order_id': 'O1', 'reason': 'unassigned'})?.message,
      'ผู้ดูแลระบบถอนออเดอร์นี้ออกจากคุณแล้ว',
    );
    final byStatus = read({'order_id': 'O1', 'status': 'CUSTOMER_CANCELLED'});
    expect((byStatus?.jobId, byStatus?.title), ('O1', null));
    expect(read({'reason': 'unassigned'}), isNull);
  });

  testWidgets('tap opens the order the driver holds', (tester) async {
    final app = FoodApp(tester);
    app.backend.holds([
      foodOrder('PREPARING', id: 'O0'),
      foodOrder('READY_FOR_PICKUP', id: 'O1'),
    ]);
    await app.start('/home');
    PushNotificationService.instance.openFoodOrder('O1');
    await app.settle();
    expect(app.path, '/food-live');
    expect(app.jobs.state.currentJob?.jobId, 'O1');
  });

  for (final (name, orders) in [
    ('none held', <Map<String, dynamic>>[]),
    ('another held', [foodOrder('PREPARING', id: 'O9')]),
  ]) {
    testWidgets('tap goes home: $name', (tester) async {
      final app = FoodApp(tester);
      app.backend.holds(orders);
      await app.start('/payment');
      AppRouter.router.go('/splash');
      await app.settle();
      PushNotificationService.instance.openFoodOrder('O1');
      await app.settle();
      AppRouter.router.go('/home');
      await app.settle();
      expect(app.path, '/home');
      expect(app.jobs.state.currentJob, isNull);
      expect(app.backend.sent('/orders/active'), 1);
    });
  }

  testWidgets('cold start: waits for the splash to go', (tester) async {
    final app = FoodApp(tester);
    app.backend.holds([foodOrder('READY_FOR_PICKUP')]);
    await app.start('/splash');
    PushNotificationService.instance.openFoodOrder('O1');
    for (var i = 0; i < 5; i++) {
      await app.settle();
    }
    expect(app.path, '/splash');
    AppRouter.router.go('/home');
    await app.settle();
    expect(app.path, '/food-live');
  });

  testWidgets('a push about another order leaves the job alone', (t) async {
    final app = FoodApp(t);
    await app.open('DRIVER_PICKED_UP');
    PushNotificationService.instance.openFoodOrder('O7');
    await app.settle();
    expect(app.path, '/food-live');
    expect(app.jobs.state.currentJob?.jobId, 'O1');
  });
}
