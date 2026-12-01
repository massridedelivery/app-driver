import 'package:flutter/material.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';

/// Design 1A: how many rides wait on the board, on the home menu circle.
class AdvanceCountBadge extends StatelessWidget {
  const AdvanceCountBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 18),
    height: 18,
    padding: const EdgeInsets.symmetric(horizontal: 5),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.foundationOrange700,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: context.palette.bg, width: 1.5),
    ),
    child: Text(
      count > 99 ? '99+' : '$count',
      style: AppTypography.caption5.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        height: 1,
      ),
    ),
  );
}
