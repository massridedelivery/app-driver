import 'package:flutter/material.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';

/// The customer's note to the driver (`note`, BE v1.6.26: where exactly to
/// meet, luggage…, up to 200 characters). Shown as plain text — never a
/// link or markup — wrapping long Thai text. Nothing for a missing or blank
/// note.
class CustomerNoteBox extends StatelessWidget {
  const CustomerNoteBox({super.key, required this.note, this.dense = false});

  final String? note;

  /// Smaller type, for a card in a list.
  final bool dense;

  /// [note] trimmed, or null when there is nothing to show.
  static String? textOf(String? note) {
    final t = note?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  @override
  Widget build(BuildContext context) {
    final text = textOf(note);
    if (text == null) return const SizedBox.shrink();
    final p = context.palette;
    final style = (dense ? AppTypography.caption5 : AppTypography.caption3)
        .copyWith(color: p.textPrimary);
    return Container(
      key: const ValueKey('customer-note'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.sticky_note_2_outlined,
            size: dense ? 16 : 18,
            color: p.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'โน้ตจากลูกค้า: ',
                    style: style.copyWith(
                      color: p.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(text: text),
                ],
              ),
              style: style,
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }
}
