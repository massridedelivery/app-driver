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

/// Home: the next ride booked ahead that the driver holds, and when to press
/// "กำลังไป" — orange once it is open, since missing it gives the ride away
/// with the late-release fee. Nothing when the driver holds none. Tapping
/// opens "งานของฉัน" with the ride marked.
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
    final urgent = next.stage == NextRideStage.setOffOpen;
    final fg = urgent ? Colors.white : p.textPrimary;
    final sub = urgent ? Colors.white.withValues(alpha: 0.9) : p.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: const ValueKey('advance-next-ride'),
        color: urgent ? AppColors.foundationOrange700 : p.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(advanceJobsLocationFor(next.ride.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                Icon(
                  urgent ? Icons.alarm : Icons.event_available,
                  color: urgent ? Colors.white : AppColors.foundationOrange700,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        next.title,
                        style: AppTypography.caption3.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        next.subtitle,
                        style: AppTypography.caption5.copyWith(color: sub),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: sub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
