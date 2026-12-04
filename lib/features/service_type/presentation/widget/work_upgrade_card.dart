import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/brand_colors.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/work_upgrade.dart';

/// Under the driver's vehicle types: the kind of work they can still add
/// ("เพิ่มงานรับส่งคน"), where the request stands, and the way in.
class WorkUpgradeCard extends StatelessWidget {
  const WorkUpgradeCard({super.key, required this.upgrade});

  final WorkUpgrade upgrade;

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final (String line, Color color) = switch (upgrade.status) {
      WorkUpgradeStatus.pending => (
        'ส่งคำขอแล้ว รอเจ้าหน้าที่ตรวจ',
        brand.wait,
      ),
      WorkUpgradeStatus.rejected => (
        'คำขอไม่ผ่าน${upgrade.rejectionReason == null ? '' : ': ${upgrade.rejectionReason}'} · แตะเพื่อแก้ไข',
        brand.bad,
      ),
      WorkUpgradeStatus.none => (
        upgrade.currentTier == KycTier.food
            ? 'ส่งใบขับขี่สาธารณะและเอกสารเพิ่ม เพื่อรับงานรับส่งผู้โดยสาร'
            : 'ขอเปิดรับงานส่งอาหารและพัสดุเพิ่ม',
        brand.text2,
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: brand.fill,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: const ValueKey('work-upgrade-card'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push(AppRoutes.workUpgradeNamedPage),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.add_circle_outline_rounded, color: brand.red),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        upgrade.title,
                        style: AppTypography.label1.copyWith(
                          color: brand.text1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        line,
                        style: AppTypography.body2.copyWith(color: color),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: brand.text2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
