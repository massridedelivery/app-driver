import 'package:flutter/material.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/theme/app_palette.dart';

/// Filled buttons with white text on both themes (the dark theme's default
/// on-primary is dark brown, hard to read on orange or green).
ButtonStyle advanceFilled(BuildContext context, Color background) =>
    FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: Colors.white,
      disabledBackgroundColor: context.palette.surfaceAlt,
      disabledForegroundColor: context.palette.textSecondary,
    );

/// Text colours that read on the ride cards in both themes.
abstract final class AdvanceTone {
  static bool _dark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

  /// A cost ahead: giving the ride back is no longer free.
  static Color warn(BuildContext c) =>
      _dark(c) ? AppColors.foundationOrange400 : AppColors.foundationOrange800;

  /// Good to go: free to give back, "กำลังไป" open.
  static Color ok(BuildContext c) =>
      _dark(c) ? _okOnDark : AppColors.foundationGreen700;

  /// A soft green for small text on the dark card (green 300 is too loud).
  static const _okOnDark = Color(0xFF9BE58A);

  /// Too late.
  static Color bad(BuildContext c) =>
      _dark(c) ? AppColors.foundationRed400 : AppColors.foundationRed700;
}
