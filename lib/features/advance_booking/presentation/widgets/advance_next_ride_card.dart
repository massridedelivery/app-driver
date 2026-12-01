import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';
import 'package:massdrive/features/advance_booking/domain/advance_pushes.dart';
import 'package:massdrive/features/advance_booking/domain/advance_reminders.dart';
import 'package:massdrive/features/advance_booking/presentation/advance_booking_providers.dart';
import 'package:massdrive/features/advance_booking/presentation/advance_start.dart';

/// Home, at the top of the screen under the status bar (design 8.1B): the
/// next ride booked ahead that the driver holds, and when to press
/// "กำลังไป". Before that a quiet card that opens "งานของฉัน" with the ride
/// marked; once it is open (design 8B) an orange card with "ดูงาน" (the same
/// list) and "กำลังไป" itself, since missing it gives the ride away with the
/// late-release fee. Nothing when the driver holds none.
class AdvanceNextRideCard extends ConsumerStatefulWidget {
  const AdvanceNextRideCard({super.key});

  @override
  ConsumerState<AdvanceNextRideCard> createState() =>
      _AdvanceNextRideCardState();
}

class _AdvanceNextRideCardState extends ConsumerState<AdvanceNextRideCard>
    with WidgetsBindingObserver {
  Timer? _ticker;
  DateTime _now = DateTime.now();
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  /// Back from the background: the rides may have changed meanwhile (a
  /// missed push), and the reminders follow the fresh list.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    setState(() => _now = DateTime.now());
    ref.invalidate(advanceMineProvider);
  }

  @override
  Widget build(BuildContext context) {
    final held = ref.watch(advanceMineProvider).asData?.value ?? const [];
    final next = nextHeldRide(held, _now);
    if (next == null) return const SizedBox.shrink();
    final p = context.palette;
    final ride = next.ride;
    void open() => context.push(advanceJobsLocationFor(ride.id));
    if (next.stage == NextRideStage.setOffOpen) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          key: const ValueKey('advance-next-ride'),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: AppColors.foundationOrange700,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x38000000),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.alarm, color: Colors.white, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Lines(
                      summary: next,
                      fg: Colors.white,
                      sub: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  // Design 8B: "ดูงาน" 2 : 3 "กำลังไป".
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      onPressed: open,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white70),
                        minimumSize: const Size.fromHeight(40),
                      ),
                      child: const Text('ดูงาน', maxLines: 1, softWrap: false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: FilledButton(
                      key: const ValueKey('advance-next-ride-start'),
                      onPressed: _starting
                          ? null
                          : () => startAdvanceRide(
                              context,
                              ref,
                              ride,
                              onBusy: (busy) {
                                if (mounted) setState(() => _starting = busy);
                              },
                            ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.foundationOrange700,
                        disabledBackgroundColor: Colors.white70,
                        minimumSize: const Size.fromHeight(40),
                      ),
                      child: _starting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.foundationOrange700,
                              ),
                            )
                          : const Text(
                              'กำลังไป',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        key: const ValueKey('advance-next-ride'),
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        elevation: 6,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.event_available,
                  color: AppColors.foundationOrange700,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Lines(
                    summary: next,
                    fg: p.textPrimary,
                    sub: p.textSecondary,
                  ),
                ),
                Icon(Icons.chevron_right, color: p.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines({required this.summary, required this.fg, required this.sub});

  final NextRideSummary summary;
  final Color fg;
  final Color sub;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        summary.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.caption3.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        summary.subtitle,
        style: AppTypography.caption5.copyWith(color: sub),
      ),
    ],
  );
}
