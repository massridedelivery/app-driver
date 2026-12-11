import 'package:flutter/material.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';

/// Which trips a history list shows (`GET /api/driver/earnings/trips`
/// `status`, BE v1.6.30).
enum TripStatusFilter {
  /// Finished trips: the list as it always was.
  completed('สำเร็จ'),

  /// Cancelled while the driver had them, and rides booked ahead given back
  /// late.
  cancelled('ยกเลิก');

  const TripStatusFilter(this.label);
  final String label;
}

/// "สำเร็จ | ยกเลิก" above a trip history.
class TripStatusTabs extends StatelessWidget {
  const TripStatusTabs({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final TripStatusFilter value;
  final ValueChanged<TripStatusFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: [
          for (final f in TripStatusFilter.values) ...[
            if (f.index > 0) const SizedBox(width: 8),
            ChoiceChip(
              key: ValueKey('trip-status-${f.name}'),
              label: Text(f.label),
              selected: f == value,
              showCheckmark: false,
              onSelected: (_) => onChanged(f),
              selectedColor: AppColors.foundationOrange700,
              backgroundColor: p.surfaceAlt,
              side: BorderSide(
                color: f == value ? Colors.transparent : p.border,
              ),
              labelStyle: AppTypography.caption3.copyWith(
                color: f == value ? Colors.white : p.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
