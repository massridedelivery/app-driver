import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/features/food_live/domain/food_finish.dart';
import 'package:massdrive/features/food_live/domain/food_order.dart';

import 'food_harness.dart';

/// The driver has to be able to finish a food job in every case (BE v1.6.32).
void main() {
  setUpAll(loadAppFonts);

  Future<FoodApp> noShowReported(WidgetTester tester) async {
    final app = FoodApp(tester);
    await app.open('DRIVER_PICKED_UP');
    app.backend.on('/no-show', 200);
    await app.tap('ติดต่อลูกค้าไม่ได้');
    expect(
      find.text('ลูกค้าจะได้รับแจ้งเตือน และต้องมารับอาหารภายในเวลาที่กำหนด'),
      findsOneWidget,
    );
    await app.tap('แจ้งลูกค้า และเริ่มรอ');
    return app;
  }

  testWidgets('says how many of each dish to pick up', (tester) async {
    final app = FoodApp(tester);
    await app.open('READY_FOR_PICKUP');
    expect(find.text('2x'), findsOneWidget);
    expect(find.text('ไม่ใส่หนัง'), findsOneWidget);
  });

  group('customer not there', () {
    testWidgets('report, wait, then close as not delivered', (tester) async {
      final app = await noShowReported(tester);
      expect(app.backend.sent('/no-show'), 1);
      // Waiting: the report can't be sent twice, delivering stays possible.
      expect(find.text('รอลูกค้ามาแล้ว'), findsOneWidget);
      expect(find.text('ติดต่อลูกค้าไม่ได้'), findsNothing);
      expect(find.text('ส่งอาหารสำเร็จ'), findsOneWidget);
      expect(find.byTooltip('แชท'), findsOneWidget);

      app.backend.on('/failed', 200);
      await app.tap('ปิดงาน: ส่งไม่สำเร็จ');
      expect(app.backend.sent('/failed'), 0, reason: 'asks first');
      await app.tap('ปิดงานโดยไม่ถ่ายรูป');
      expect(app.backend.sent('/failed'), 1);
      expect(app.path, '/home');
      expect(find.text('งานถูกยกเลิก'), findsNothing);
      expect(app.online.set, [true]);
    });

    testWidgets('backing out of either question sends nothing', (tester) async {
      final app = FoodApp(tester);
      await app.open('DRIVER_PICKED_UP');
      await app.tap('ติดต่อลูกค้าไม่ได้');
      await app.tap('ยกเลิก');
      expect(app.backend.sent('/no-show'), 0);
      expect(find.text('ติดต่อลูกค้าไม่ได้'), findsOneWidget);
    });

    testWidgets('too early: says so and leaves the button', (tester) async {
      final app = await noShowReported(tester);
      app.backend.on('/failed', 409, {'message': 'grace period active'});
      app.backend.on('/failed', 200);
      await app.tap('ปิดงาน: ส่งไม่สำเร็จ');
      await app.tap('ปิดงานโดยไม่ถ่ายรูป');
      expect(find.text(foodTooEarlyMessage), findsOneWidget);
      expect(app.path, '/food-live');
      await app.tap('ปิดงาน: ส่งไม่สำเร็จ');
      await app.tap('ปิดงานโดยไม่ถ่ายรูป');
      expect(app.path, '/home');
      expect(app.backend.sent('/no-show'), 1);
    });

    testWidgets('report ran out: the driver reports again', (tester) async {
      final app = await noShowReported(tester);
      app.backend.on('/failed', 400, {'message': 'no-show not reported'});
      await app.tap('ปิดงาน: ส่งไม่สำเร็จ');
      await app.tap('ปิดงานโดยไม่ถ่ายรูป');
      expect(find.text(foodReportAgainMessage), findsOneWidget);
      expect(find.text('ติดต่อลูกค้าไม่ได้'), findsOneWidget);
      expect(find.text('ปิดงาน: ส่งไม่สำเร็จ'), findsNothing);
    });

    testWidgets('customer turns up: delivered after a report', (tester) async {
      final app = await noShowReported(tester);
      app.backend.on('/delivered', 200);
      await app.tap('ส่งอาหารสำเร็จ');
      await app.tap('ส่งโดยไม่ถ่ายรูป');
      expect(app.backend.sent('/delivered'), 1);
      expect(find.text('screen /payment'), findsOneWidget);
    });

    testWidgets('the photo goes along when closing', (tester) async {
      final app = await noShowReported(tester);
      app.backend.on('/failed', 200);
      app.photos.add(Uint8List(3));
      app.uploads.add('delivery_proof/k.jpg');
      await app.tap('ปิดงาน: ส่งไม่สำเร็จ');
      await app.tap('ถ่ายรูป แล้วปิดงาน');
      expect(app.backend.bodyOf('/failed'), {
        'proof_photo': 'delivery_proof/k.jpg',
      });
      expect(app.path, '/home');
    });

    testWidgets('the wait survives leaving the app', (tester) async {
      final app = await noShowReported(tester);
      await app.background();
      expect(find.text('รอลูกค้ามาแล้ว'), findsOneWidget);
      expect(app.path, '/food-live');
    });
  });

  group('giving the order back', () {
    Future<FoodApp> giveBack(
      WidgetTester tester,
      int? status, [
      Object? body,
      List<Map<String, dynamic>>? holdsAfter,
    ]) async {
      final app = FoodApp(tester);
      await app.open('DRIVER_ASSIGNED');
      app.backend.on('/cancel', status, body);
      if (holdsAfter != null) app.backend.holds(holdsAfter);
      await app.tap('คืนงานนี้');
      await app.tap('ยืนยันคืนงาน');
      expect(app.backend.sent('/cancel'), 0, reason: 'needs a reason');
      await app.tap('รถเสีย');
      await app.tap('ยืนยันคืนงาน');
      expect(app.backend.bodyOf('/cancel'), {'reason': 'vehicle_breakdown'});
      return app;
    }

    testWidgets('200 closes the job without a frame', (tester) async {
      final app = await giveBack(tester, 200);
      expect(app.path, '/home');
      expect(find.text('งานถูกยกเลิก'), findsNothing);
      expect(app.jobs.state.currentJob, isNull);
    });

    testWidgets('409 ORDER_PICKED_UP offers the no-show steps', (tester) async {
      final app = await giveBack(tester, 409, {'code': 'ORDER_PICKED_UP'});
      expect(find.text(foodPickedUpMessage), findsOneWidget);
      expect(find.text('คืนงานนี้'), findsNothing);
      expect(find.text('ติดต่อลูกค้าไม่ได้'), findsOneWidget);
      expect(app.path, '/food-live');
    });

    testWidgets('409 ORDER_ENDED closes', (tester) async {
      final app = await giveBack(tester, 409, {'code': 'ORDER_ENDED'});
      expect(app.path, '/home');
      expect(find.textContaining('ออเดอร์นี้จบไปแล้ว'), findsOneWidget);
    });

    testWidgets('403 closes', (tester) async {
      final app = await giveBack(tester, 403);
      expect(app.path, '/home');
      expect(find.text(foodNotYoursTitle), findsOneWidget);
    });

    testWidgets('400 reads the active order: gone closes', (tester) async {
      final app = await giveBack(tester, 400, null, []);
      expect(app.path, '/home');
      expect(find.text(foodNotYoursTitle), findsOneWidget);
    });

    testWidgets('400 reads the active order: held stays', (tester) async {
      final app = await giveBack(tester, 400, {'message': 'x'});
      expect(app.path, '/food-live');
      expect(find.text('คืนงานนี้'), findsOneWidget);
    });

    testWidgets('429 says there were too many', (tester) async {
      final app = await giveBack(tester, 429);
      expect(find.text(foodGiveBackLimitMessage), findsOneWidget);
      expect(app.path, '/food-live');
    });

    testWidgets('no answer, then no longer on it: counts as done', (t) async {
      final app = await giveBack(t, null, null, []);
      expect(app.path, '/home');
      expect(find.text(foodNotYoursTitle), findsNothing);
    });

    testWidgets('the button goes with the pick-up', (tester) async {
      final app = FoodApp(tester);
      await app.open('READY_FOR_PICKUP');
      expect(find.text('คืนงานนี้'), findsOneWidget);
      await app.tap('ถึงร้านแล้ว');
      expect(find.text('คืนงานนี้'), findsOneWidget);
      app.backend.on('/picked-up', 200);
      await app.tap('รับอาหารแล้ว');
      expect(find.text('คืนงานนี้'), findsNothing);
      expect(find.text('ติดต่อลูกค้าไม่ได้'), findsOneWidget);
    });
  });

  group('taken off by the office', () {
    for (final (reason, text) in const [
      ('reassigned', 'ผู้ดูแลระบบมอบออเดอร์นี้ให้ไรเดอร์คนอื่นแล้ว'),
      ('unassigned', 'ผู้ดูแลระบบถอนออเดอร์นี้ออกจากคุณแล้ว'),
      ('out_of_stock', 'อาหารหมด ร้านยกเลิกออเดอร์นี้'),
      ('admin_cancelled', 'ผู้ดูแลระบบยกเลิกออเดอร์นี้'),
    ]) {
      testWidgets('frame: $reason closes with its own text', (tester) async {
        final app = FoodApp(tester);
        await app.open('PREPARING');
        app.socket.push({
          'type': 'order_cancelled',
          'order_id': 'O1',
          'status': 'PREPARING',
          'reason': reason,
        });
        await app.settle();
        expect(app.path, '/home');
        expect(find.textContaining(text), findsOneWidget);
      });
    }

    testWidgets('push closes it, a second word about it is quiet', (t) async {
      final app = FoodApp(t);
      await app.open('PREPARING');
      final event = jobCancelFromPush({
        'type': 'order_cancelled',
        'order_id': 'O1',
        'reason': 'reassigned',
      })!;
      JobCancellations.instance.report(event);
      JobCancellations.instance.report(event);
      await app.settle();
      expect(app.path, '/home');
      expect(find.text(foodNotYoursTitle), findsOneWidget);
    });

    testWidgets('given back to the same driver, it can close again', (t) async {
      final app = FoodApp(t);
      await app.open('PREPARING');
      const frame = {
        'type': 'order_cancelled',
        'order_id': 'O1',
        'status': 'PREPARING',
        'reason': 'unassigned',
      };
      app.socket.push(frame);
      await app.settle();
      await app.tap('ตกลง');
      app.jobs.openFoodOrderFromPush('O1').ignore();
      await app.settle();
      expect(app.path, '/food-live');
      app.socket.push(frame);
      await app.settle();
      expect(app.path, '/home');
    });

    testWidgets('back in the app: gone closes', (tester) async {
      final app = FoodApp(tester);
      await app.open('PREPARING');
      app.backend.holds([]);
      await app.background();
      expect(app.path, '/home');
      expect(find.text(foodNotYoursTitle), findsOneWidget);
    });

    testWidgets('back in the app offline: stays', (tester) async {
      final app = FoodApp(tester);
      await app.open('PREPARING');
      app.backend.offline('/orders/active');
      await app.background();
      expect(app.path, '/food-live');
    });
  });

  group('photo of the delivery', () {
    Future<FoodApp> delivering(WidgetTester tester) async {
      final app = FoodApp(tester);
      await app.open('DRIVER_PICKED_UP');
      await app.tap('ส่งอาหารสำเร็จ');
      return app;
    }

    testWidgets('taken and sent', (tester) async {
      final app = await delivering(tester);
      app.backend.on('/delivered', 200);
      app.photos.add(Uint8List(3));
      app.uploads.add('delivery_proof/k.jpg');
      await app.tap('ถ่ายรูป');
      expect(app.backend.bodyOf('/delivered'), {
        'proof_photo': 'delivery_proof/k.jpg',
      });
      expect(find.text('screen /payment'), findsOneWidget);
    });

    testWidgets('skipped: no body', (tester) async {
      final app = await delivering(tester);
      app.backend.on('/delivered', 200);
      await app.tap('ส่งโดยไม่ถ่ายรูป');
      expect(app.backend.bodyOf('/delivered'), isNull);
      expect(app.cameraOpened, 0);
      expect(find.text('screen /payment'), findsOneWidget);
    });

    testWidgets('camera closed: still on the job', (tester) async {
      final app = await delivering(tester);
      await app.tap('ถ่ายรูป');
      expect(app.backend.sent('/delivered'), 0);
      expect(find.text('ส่งอาหารสำเร็จ'), findsOneWidget);
    });

    testWidgets('upload failed: again, then without', (tester) async {
      final app = await delivering(tester);
      app.backend.on('/delivered', 200);
      app.photos.add(Uint8List(3));
      app.uploads.addAll([null, null]);
      await app.tap('ถ่ายรูป');
      expect(find.text('ส่งรูปไม่สำเร็จ'), findsOneWidget);
      await app.tap('ลองอีกครั้ง');
      expect(app.uploaded, 2);
      expect(app.cameraOpened, 1, reason: 'the same photo');
      await app.tap('ส่งโดยไม่มีรูป');
      expect(app.backend.bodyOf('/delivered'), isNull);
      expect(find.text('screen /payment'), findsOneWidget);
    });

    testWidgets('PROOF_REQUIRED opens the camera, no skip', (tester) async {
      final app = await delivering(tester);
      app.backend.on('/delivered', 400, {'code': 'PROOF_REQUIRED'});
      app.backend.on('/delivered', 200);
      app.photos.add(Uint8List(3));
      app.uploads.addAll([null, 'delivery_proof/k.jpg']);
      await app.tap('ส่งโดยไม่ถ่ายรูป');
      expect(app.cameraOpened, 1);
      expect(find.text('ส่งรูปไม่สำเร็จ'), findsOneWidget);
      expect(find.text('ส่งโดยไม่มีรูป'), findsNothing);
      await app.tap('ลองอีกครั้ง');
      expect(app.backend.bodyOf('/delivered'), {
        'proof_photo': 'delivery_proof/k.jpg',
      });
      expect(find.text('screen /payment'), findsOneWidget);
    });

    testWidgets('INVALID_FILE_KEY uploads the photo again', (tester) async {
      final app = await delivering(tester);
      app.backend.on('/delivered', 400, {'code': 'INVALID_FILE_KEY'});
      app.backend.on('/delivered', 200);
      app.photos.add(Uint8List(3));
      app.uploads.addAll(['delivery_proof/old.jpg', 'delivery_proof/new.jpg']);
      await app.tap('ถ่ายรูป');
      expect(app.cameraOpened, 1);
      expect(app.backend.bodyOf('/delivered'), {
        'proof_photo': 'delivery_proof/new.jpg',
      });
      expect(find.text('screen /payment'), findsOneWidget);
    });

    testWidgets('no signal on the send: the photo is kept', (tester) async {
      final app = await delivering(tester);
      app.backend.on('/delivered', null);
      app.backend.on('/delivered', 200);
      app.photos.add(Uint8List(3));
      app.uploads.add('delivery_proof/k.jpg');
      await app.tap('ถ่ายรูป');
      expect(app.path, '/food-live');
      await app.tap('ส่งอาหารสำเร็จ');
      await app.tap('ส่งพร้อมรูปที่ถ่ายไว้');
      expect((app.cameraOpened, app.uploaded), (1, 1));
      expect(find.text('screen /payment'), findsOneWidget);
    });
  });
}
