import 'package:flutter/material.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/features/advance_booking/domain/advance_time.dart';

/// Design 6B: the orange band on top of an offer for a ride booked ahead
/// (scheduled_job_offer). The backend offers these up to 30 minutes before
/// the pickup, so the band says when the customer expects the driver and
/// how long that leaves.
class ScheduledOfferBand extends StatelessWidget {
  const ScheduledOfferBand({super.key, required this.at, this.now});

  /// Pickup time.
  final DateTime at;

  /// Defaults to the clock; the offer rebuilds every second.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final clock = now ?? DateTime.now();
    const white = Colors.white;
    return Container(
      key: const ValueKey('scheduled-pickup'),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.foundationOrange700,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.event_available, color: white, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'งานจองล่วงหน้า · ลูกค้านัดรับตามเวลานี้',
                  style: AppTypography.caption5.copyWith(color: white),
                ),
                Text(
                  'รับ ${formatBangkokDayTime(at, clock)}',
                  style: AppTypography.heading6.copyWith(
                    color: white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              untilPickupLabel(at, clock),
              style: AppTypography.caption4.copyWith(
                color: white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
