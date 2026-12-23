import 'dart:async';

import 'package:flutter/material.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/features/food_live/domain/food_finish.dart';
import 'package:massdrive/features/food_live/domain/food_proof_flow.dart';

/// "คืนงานนี้": the reasons to pick from, then the confirm button. Null when
/// closed without giving the order back.
Future<GiveBackReason?> showGiveBackSheet(BuildContext context) =>
    _showSheet(context, (_) => const _GiveBackSheet());

class _GiveBackSheet extends StatefulWidget {
  const _GiveBackSheet();

  @override
  State<_GiveBackSheet> createState() => _GiveBackSheetState();
}

class _GiveBackSheetState extends State<_GiveBackSheet> {
  GiveBackReason? _reason;

  @override
  Widget build(BuildContext context) => _SheetBody(
    title: 'คืนงานนี้เพราะอะไร?',
    message: 'ออเดอร์ของลูกค้าไม่ถูกยกเลิก ระบบจะหาไรเดอร์คนอื่นมารับแทน',
    children: [
      for (final (a, b) in const [
        (GiveBackReason.vehicleBreakdown, GiveBackReason.emergency),
        (GiveBackReason.longPickupTime, GiveBackReason.other),
      ]) ...[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _tile(a)),
              const SizedBox(width: 10),
              Expanded(child: _tile(b)),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 6),
      FilledButton(
        onPressed: _reason == null
            ? null
            : () => Navigator.of(context).pop(_reason),
        style: _dangerStyle,
        child: const Text('ยืนยันคืนงาน'),
      ),
      _quiet(context, 'ไม่คืน ทำงานต่อ'),
    ],
  );

  Widget _tile(GiveBackReason r) {
    final picked = _reason == r;
    return Semantics(
      button: true,
      selected: picked,
      child: Material(
        color: picked ? AppColors.foundationOrange100 : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: picked
                ? AppColors.foundationOrange600
                : const Color(0xFFD5D7DE),
            width: picked ? 2 : 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _reason = r),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 96),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    switch (r) {
                      GiveBackReason.vehicleBreakdown => Icons.build_outlined,
                      GiveBackReason.emergency => Icons.warning_amber_rounded,
                      GiveBackReason.longPickupTime => Icons.schedule,
                      GiveBackReason.other => Icons.sms_outlined,
                    },
                    size: 26,
                    color: AppColors.foundationOrange600,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    r.label,
                    textAlign: TextAlign.center,
                    style: AppTypography.label2.copyWith(
                      color: AppColors.semanticGrayNeutralFgHigh,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white sheet the steps of a food job ask their questions on.
class _SheetBody extends StatelessWidget {
  const _SheetBody({
    this.icon,
    required this.title,
    required this.message,
    required this.children,
  });

  final IconData? icon;
  final String title;
  final String message;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFC9CBD6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (icon != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.semanticSuccessBgHigh.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  icon,
                  size: 32,
                  color: AppColors.semanticSuccessBgHigh,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Text(
            title,
            style: AppTypography.heading4.copyWith(
              color: AppColors.semanticGrayNeutralFgHigh,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: AppTypography.caption4.copyWith(
              color: AppColors.semanticGrayNeutralFgMidOnWhite,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
}

Future<T?> _showSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: builder,
    );

/// The bottom way back out of a sheet: closes it with nothing chosen.
Widget _quiet(BuildContext context, String label) => TextButton(
  onPressed: () => Navigator.of(context).pop(),
  style: TextButton.styleFrom(
    foregroundColor: AppColors.semanticGrayNeutralFgHigh,
    minimumSize: const Size.fromHeight(48),
  ),
  child: Text(label),
);

ButtonStyle _filled(Color color) => FilledButton.styleFrom(
  backgroundColor: color,
  foregroundColor: Colors.white,
  minimumSize: const Size.fromHeight(56),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
);

final _outlined = OutlinedButton.styleFrom(
  foregroundColor: AppColors.semanticGrayNeutralFgHigh,
  side: const BorderSide(color: Color(0xFFB4B7C5)),
  minimumSize: const Size.fromHeight(48),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
);

final _dangerStyle = FilledButton.styleFrom(
  backgroundColor: AppColors.foundationRed700,
  foregroundColor: Colors.white,
  disabledBackgroundColor: const Color(0xFFE4E5EA),
  disabledForegroundColor: AppColors.semanticGrayNeutralFgLowOnWhite,
  minimumSize: const Size.fromHeight(56),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
);

/// "ติดต่อลูกค้าไม่ได้": says what happens next and offers one more call.
/// True when the driver wants the customer told. [callButton] wraps the
/// "call again" button, or draws nothing where the order can't be called.
Future<bool> showNoShowSheet(
  BuildContext context, {
  required Widget Function(
    Widget Function(BuildContext context, VoidCallback onCall) builder,
  )
  callButton,
}) async =>
    await _showSheet<bool>(
      context,
      (sheet) => _SheetBody(
        title: 'ติดต่อลูกค้าไม่ได้?',
        message: 'ลูกค้าจะได้รับแจ้งเตือน และต้องมารับอาหารภายในเวลาที่กำหนด',
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.of(sheet).pop(true),
            style: _filled(AppColors.foundationOrange600),
            icon: const Icon(Icons.notifications_outlined, size: 20),
            label: const Text('แจ้งลูกค้า และเริ่มรอ'),
          ),
          callButton(
            (context, onCall) => Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton.icon(
                onPressed: () {
                  onCall();
                  Navigator.of(sheet).pop(false);
                },
                style: _outlined,
                icon: const Icon(Icons.phone_outlined, size: 20),
                label: const Text('โทรหาลูกค้าอีกครั้ง'),
              ),
            ),
          ),
          _quiet(sheet, 'ยกเลิก'),
        ],
      ),
    ) ??
    false;

/// Asks for a photo of the food before "ส่งอาหารสำเร็จ" is sent. [kept]: one
/// was taken already, and goes along without the camera.
Future<ProofChoice?> showDeliveryPhotoSheet(
  BuildContext context, {
  bool kept = false,
}) => _showSheet(
      context,
      (sheet) => _SheetBody(
        icon: Icons.photo_camera_outlined,
        title: 'ถ่ายรูปยืนยันการส่ง',
        message:
            'ถ่ายให้เห็นอาหารและจุดที่ส่ง '
            'ช่วยยืนยันถ้าลูกค้าแจ้งว่าไม่ได้รับ',
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.of(sheet).pop(ProofChoice.photo),
            style: _filled(AppColors.semanticSuccessBgHigh),
            icon: const Icon(Icons.photo_camera_outlined, size: 20),
            label: Text(kept ? 'ส่งพร้อมรูปที่ถ่ายไว้' : 'ถ่ายรูป'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.of(sheet).pop(ProofChoice.skip),
            style: _outlined,
            child: Text(kept ? 'ส่งโดยไม่มีรูป' : 'ส่งโดยไม่ถ่ายรูป'),
          ),
        ],
      ),
    );

/// "ปิดงาน: ส่งไม่สำเร็จ": the driver has to mean it, and may add a photo.
Future<ProofChoice?> showCloseAsFailedSheet(
  BuildContext context, {
  bool kept = false,
}) => _showSheet(
      context,
      (sheet) => _SheetBody(
        title: 'ปิดงานว่าส่งไม่สำเร็จ?',
        message:
            'ลูกค้าจะไม่ได้รับอาหาร และไม่ได้รับเงินคืนอัตโนมัติ '
            'ปิดแล้วแก้ไขไม่ได้',
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.of(sheet).pop(ProofChoice.photo),
            style: _dangerStyle,
            icon: const Icon(Icons.photo_camera_outlined, size: 20),
            label: Text(
              kept ? 'ปิดงานพร้อมรูปที่ถ่ายไว้' : 'ถ่ายรูป แล้วปิดงาน',
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.of(sheet).pop(ProofChoice.skip),
            style: _outlined,
            child: Text(
              kept ? 'ปิดงานโดยไม่มีรูป' : 'ปิดงานโดยไม่ถ่ายรูป',
            ),
          ),
          _quiet(sheet, 'รอต่อ'),
        ],
      ),
    );

/// The photo didn't upload. [withoutLabel] is the way on without it, null
/// when the backend wants a photo.
Future<ProofRetry?> showPhotoFailedSheet(
  BuildContext context, {
  required String? withoutLabel,
}) => _showSheet(
  context,
  (sheet) => _SheetBody(
    title: 'ส่งรูปไม่สำเร็จ',
    message: withoutLabel == null
        ? 'สัญญาณอาจไม่ดี งานนี้ต้องมีรูปยืนยัน กรุณาลองส่งรูปอีกครั้ง'
        : 'สัญญาณอาจไม่ดี ลองส่งรูปอีกครั้ง หรือไปต่อโดยไม่มีรูปก็ได้',
    children: [
      FilledButton.icon(
        onPressed: () => Navigator.of(sheet).pop(ProofRetry.again),
        style: _filled(AppColors.semanticSuccessBgHigh),
        icon: const Icon(Icons.refresh, size: 20),
        label: const Text('ลองอีกครั้ง'),
      ),
      if (withoutLabel != null) ...[
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Navigator.of(sheet).pop(ProofRetry.without),
          style: _outlined,
          child: Text(withoutLabel),
        ),
      ] else
        _quiet(sheet, 'ปิด'),
    ],
  ),
);

/// The driver reported the customer missing at [since] and is waiting: how
/// long so far, with [actions] (call, chat) beside it. The length of the wait
/// is the office's setting and isn't in the answer, so nothing counts down.
class FoodWaitingCard extends StatefulWidget {
  const FoodWaitingCard({
    super.key,
    required this.since,
    required this.actions,
  });

  final DateTime since;
  final List<Widget> actions;

  @override
  State<FoodWaitingCard> createState() => _FoodWaitingCardState();
}

class _FoodWaitingCardState extends State<FoodWaitingCard> {
  late final Timer _tick = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _tick; // Started here: `late` waits for the first use.
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final since = widget.since;
    var waited = DateTime.now().difference(since);
    if (waited.isNegative) waited = Duration.zero; // The phone's clock moved.
    final hours = waited.inHours > 0 ? '${waited.inHours}:' : '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'รอลูกค้ามาแล้ว',
                  style: AppTypography.label2.copyWith(
                    color: AppColors.foundationAmber400,
                  ),
                ),
                Text(
                  '$hours${_two(waited.inMinutes % 60)}:'
                  '${_two(waited.inSeconds % 60)}',
                  style: AppTypography.heading1.copyWith(
                    color: Colors.white,
                    fontSize: 44,
                    height: 1.25,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  'แจ้งลูกค้าเมื่อ ${_two(since.hour)}:${_two(since.minute)} น.',
                  style: AppTypography.caption4.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: widget.actions),
        ],
      ),
    );
  }
}

/// A round call / chat button on [FoodWaitingCard].
class FoodRoundButton extends StatelessWidget {
  const FoodRoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: IconButton(
      onPressed: onPressed,
      tooltip: label,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.12),
        foregroundColor: Colors.white,
        fixedSize: const Size.square(48),
      ),
    ),
  );
}

/// The quieter button under the main one on the live screen.
class FoodSecondaryButton extends StatelessWidget {
  const FoodSecondaryButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white38,
        side: const BorderSide(color: Colors.white38),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
}
