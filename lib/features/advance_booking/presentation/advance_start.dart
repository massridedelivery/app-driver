import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/features/advance_booking/data/advance_reminder_scheduler.dart';
import 'package:massdrive/features/advance_booking/domain/advance_errors.dart';
import 'package:massdrive/features/advance_booking/domain/advance_reminders.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/domain/advance_time.dart';
import 'package:massdrive/features/advance_booking/presentation/advance_booking_providers.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/home/presentation/screens/home_screen.dart'
    show onlineStatusProvider;
import 'package:massdrive/features/job_live/domain/repositories/job_live_repository.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';
import 'package:massdrive/features/incoming_job/presentation/controllers/incoming_job_controller.dart';
import 'package:massdrive/router/app_routes.dart';

/// After "กำลังไป" succeeded: the backend accepted the ride for the driver
/// like an offer (job_accepted follows on the socket, which only stores the
/// job). Load it from GET /api/driver/jobs/active and open the live screen
/// the way an accepted offer does. When it can't be read yet, home shows it
/// in the active-job banner. Returns whether the live screen opened.
Future<bool> openStartedAdvanceRide(WidgetRef ref, String jobId) async {
  final jobs = ref.read(incomingJobControllerProvider.notifier);
  IncomingJobModel? held;
  for (var attempt = 0; attempt < 3; attempt++) {
    if (attempt > 0) await Future<void>.delayed(const Duration(seconds: 2));
    final fresh = await jobs.refreshActiveJob();
    if (fresh?.jobId == jobId) {
      held = fresh;
      break;
    }
  }
  if (held == null) {
    AppRouter.router.go(AppRoutes.homeNamedPage);
    return false;
  }
  jobs.resumeJob(held);
  AppRouter.router.go('/job-live');
  return true;
}

/// "กำลังไป" for [ride], from "งานของฉัน" or the home card (design 8B):
/// - another trip under way: "จบงานที่ทำอยู่ก่อน" (the backend would hand
///   this ride over on top of it);
/// - the confirm dialog (design 10A), which goes online first when the
///   driver is offline (the customer follows the driver's location);
/// - then the backend's start, and the live screen.
/// [onBusy] brackets the calls, for a loading overlay.
Future<void> startAdvanceRide(
  BuildContext context,
  WidgetRef ref,
  AdvanceRide ride, {
  void Function(bool busy)? onBusy,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  void toast(String text, {SnackBarAction? action}) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action));
  final deadline = formatBangkokTime(advanceSetOffBy(ride));

  if (await _onAnotherJob(ride.id)) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('จบงานที่ทำอยู่ก่อน'),
        content: Text(
          'ตอนนี้คุณมีงานที่ยังไม่จบ จบงานนั้นก่อนแล้วค่อยกด "กำลังไป" '
          '(กดได้ถึง $deadline)',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(d).pop(),
            style: _filled(AppColors.foundationOrange700),
            child: const Text('ตกลง'),
          ),
        ],
      ),
    );
    return;
  }
  if (!context.mounted) return;
  final offline = !ref.read(onlineStatusProvider).isOnline;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('เริ่มเดินทางไปรับลูกค้า?'),
      content: Text(
        'รับ ${formatBangkokDayTime(ride.scheduledAt, DateTime.now())}\n'
        '${ride.pickupAddress}'
        '${offline ? '\n\nตอนนี้คุณปิดรับงานอยู่ ระบบจะเปิดรับงานให้ก่อนเริ่มเดินทาง' : ''}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(d).pop(false),
          child: const Text('ยังก่อน'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(d).pop(true),
          style: _filled(AppColors.foundationGreen700),
          child: Text(offline ? 'เปิดรับงานและไปรับ' : 'กำลังไป'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  onBusy?.call(true);
  try {
    if (!ref.read(onlineStatusProvider).isOnline) {
      try {
        await ref.read(onlineStatusProvider.notifier).setStatus(true);
      } catch (_) {}
      if (!ref.read(onlineStatusProvider).isOnline) {
        toast(
          'เปิดรับงานไม่สำเร็จ เปิดรับงานที่หน้าหลักแล้วกด "กำลังไป" '
          'อีกครั้ง ก่อน $deadline',
        );
        return;
      }
    }
    await ref.read(advanceBookingApiProvider).start(ride.id);
    // The ride is live now and has left "งานของฉัน", with its reminders.
    unawaited(AdvanceReminderScheduler.cancelFor(ride.id));
    invalidateAdvanceLists(ref);
    final opened = await openStartedAdvanceRide(ref, ride.id);
    if (!opened) toast('เริ่มงานแล้ว ดูงานได้ที่หน้าหลัก');
  } catch (e) {
    // NOT_YOUR_RIDE here: the overdue release came first and the ride went
    // to another driver (the advance_job_released push says why). No retry.
    final handedOn = e is AdvanceBookingException && e.code == 'NOT_YOUR_RIDE';
    final wallet =
        e is AdvanceBookingException && e.reason == 'CASH_JOBS_BLOCKED';
    toast(
      handedOn ? rideHandedOnText : advanceErrorMessage(e, ride: ride),
      action: wallet
          ? SnackBarAction(
              label: 'เติมเงิน',
              onPressed: () =>
                  AppRouter.router.push(AppRoutes.creditWalletNamedPage),
            )
          : null,
    );
    if (handedOn) unawaited(AdvanceReminderScheduler.cancelFor(ride.id));
    if (e is AdvanceBookingException && (e.staleRide || e.boardClosed)) {
      invalidateAdvanceLists(ref);
    }
  } finally {
    onBusy?.call(false);
  }
}

/// Whether the driver is on a trip other than [rideId] (`GET
/// /api/driver/active`). Unknown counts as no: the backend decides then.
Future<bool> _onAnotherJob(String rideId) async {
  try {
    final active = await getIt<JobLiveRepository>().getActiveSummary();
    return active.any((a) => a.id != rideId);
  } catch (_) {
    return false;
  }
}

ButtonStyle _filled(Color background) => FilledButton.styleFrom(
  backgroundColor: background,
  foregroundColor: Colors.white,
);
