import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/document_registration/domain/repositories/document_registration_repository.dart';
import 'package:massdrive/features/document_registration/presentation/widgets/open_document_upload.dart';

/// Shown when POST /api/driver/online answers 403 `documents_not_verified`.
///
/// Lists what the server's rule still needs, from registration/status, so a
/// driver — verified or not — knows what to do: send a document that is
/// missing or sent back, or wait for one under review. The old sheet only
/// said "ยังไม่ได้รับการอนุมัติ" and a verified food rider had no way on.
Future<void> showOnlineBlockedSheet(
  BuildContext context, {
  Future<List<GateDoc>> Function()? load,
}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => OnlineBlockedSheet(
      load:
          load ??
          () => getIt<DocumentRegistrationRepository>().fetchOnlineBlockers(),
    ),
  );
}

class OnlineBlockedSheet extends StatefulWidget {
  const OnlineBlockedSheet({super.key, required this.load});

  final Future<List<GateDoc>> Function() load;

  @override
  State<OnlineBlockedSheet> createState() => _OnlineBlockedSheetState();
}

class _OnlineBlockedSheetState extends State<OnlineBlockedSheet> {
  late final Future<List<GateDoc>> _blockers = widget.load();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: palette.sheet,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      // Reserve the system nav-bar inset so the buttons clear the Android
      // 3-button bar (viewPadding.bottom, not padding — the sheet consumes it).
      padding: EdgeInsets.fromLTRB(
        24,
        28,
        24,
        24 + MediaQuery.of(context).viewPadding.bottom,
      ),
      child: FutureBuilder<List<GateDoc>>(
        future: _blockers,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          // Status unreadable: fall back to the checklist.
          if (snap.hasError) return const _Fallback();
          final docs = snap.data ?? const [];
          if (docs.isEmpty) return const _NoWorkType();
          return _Blockers(docs: docs);
        },
      ),
    );
  }
}

class _Blockers extends StatelessWidget {
  const _Blockers({required this.docs});

  final List<GateDoc> docs;

  @override
  Widget build(BuildContext context) {
    final waitingOnly = docs.every((d) => d.state == GateDocState.pending);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          icon: waitingOnly
              ? Icons.hourglass_top_rounded
              : Icons.warning_amber_rounded,
          title: waitingOnly
              ? 'รอเจ้าหน้าที่ตรวจเอกสาร'
              : 'ยังเริ่มรับงานไม่ได้ เอกสารยังไม่ครบ',
          body: waitingOnly
              ? 'เอกสารด้านล่างส่งแล้ว เริ่มรับงานได้เมื่อเจ้าหน้าที่อนุมัติ'
              : 'ส่งเอกสารด้านล่างให้ครบ และรอเจ้าหน้าที่อนุมัติ จึงจะเริ่มรับงานได้',
        ),
        const SizedBox(height: 20),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: docs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _DocRow(doc: docs[i]),
          ),
        ),
        const SizedBox(height: 20),
        const _CloseButton(),
      ],
    );
  }
}

class _DocRow extends StatelessWidget {
  const _DocRow({required this.doc});

  final GateDoc doc;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final type = doc.type;
    final canSend = doc.state != GateDocState.pending && type != null;
    final (statusText, statusColor) = switch (doc.state) {
      GateDocState.missing => ('ยังไม่ได้ส่ง', AppColors.foundationOrange600),
      GateDocState.rejected => ('ถูกส่งกลับ', AppColors.semanticErrorFgHigh),
      GateDocState.pending => ('รอเจ้าหน้าที่ตรวจ', palette.textSecondary),
    };
    return Container(
      key: ValueKey('online-blocker-${doc.apiType}'),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: palette.sheetAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.label,
                  style: AppTypography.label2.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  statusText,
                  style: AppTypography.caption3.copyWith(color: statusColor),
                ),
                if (doc.reason case final reason?) ...[
                  const SizedBox(height: 2),
                  Text(
                    'เหตุผล: $reason',
                    style: AppTypography.caption3.copyWith(
                      color: palette.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (canSend) ...[
            const SizedBox(width: 12),
            ElevatedButton(
              key: ValueKey('online-blocker-send-${doc.apiType}'),
              onPressed: () {
                final router = GoRouter.of(context);
                Navigator.pop(context);
                openDocumentUploadWith(router, type);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.foundationOrange600,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                elevation: 0,
              ),
              child: Text(
                'ส่งเอกสาร',
                style: AppTypography.label3.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Every required document is approved, yet the gate refused: the driver has
/// no enabled vehicle type. Only the office can fix it, so don't send them
/// round the checklist.
class _NoWorkType extends StatelessWidget {
  const _NoWorkType();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          icon: Icons.support_agent_rounded,
          title: 'ยังไม่มีประเภทงานที่เปิดใช้',
          body:
              'เอกสารของคุณครบแล้ว แต่บัญชียังไม่ได้เปิดประเภทงาน กรุณาติดต่อเจ้าหน้าที่',
        ),
        SizedBox(height: 28),
        _CloseButton(),
      ],
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(
          icon: Icons.warning_amber_rounded,
          title: 'เอกสารของคุณยังไม่ได้รับการอนุมัติ',
          body:
              'กรุณาอัปโหลดเอกสารที่จำเป็นให้ครบถ้วนและรอการตรวจสอบให้เรียบร้อยเพื่อเริ่มต้นรับงาน',
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            const Expanded(child: _CloseButton()),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                key: const ValueKey('online-blocker-checklist'),
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.pop(context);
                  router.push(AppRoutes.documentRegistrationChecklistNamedPage);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.foundationOrange600,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  elevation: 0,
                ),
                child: Text(
                  'ตรวจสอบเอกสาร',
                  style: AppTypography.label2.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      children: [
        Icon(icon, color: AppColors.foundationOrange500, size: 56),
        const SizedBox(height: 14),
        Text(
          title,
          style: AppTypography.heading5.copyWith(color: palette.textPrimary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          body,
          style: AppTypography.caption3.copyWith(
            color: palette.textSecondary,
            height: 1.4,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return OutlinedButton(
      key: const ValueKey('online-blocker-close'),
      onPressed: () => Navigator.pop(context),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: palette.textTertiary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
      child: Text(
        'ปิด',
        style: AppTypography.label2.copyWith(color: palette.textSecondary),
      ),
    );
  }
}
