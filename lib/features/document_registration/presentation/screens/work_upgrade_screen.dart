import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/common/widgets/indicator/mass_loading_m.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/brand_colors.dart';
import 'package:massdrive/core/utils/friendly_error.dart';
import 'package:massdrive/core/utils/thai_date.dart';

import '../../domain/online_gate.dart';
import '../../domain/work_upgrade.dart';
import '../controllers/rejected_documents_provider.dart';
import '../widgets/open_document_upload.dart';
import '../widgets/registration_ui.dart';

/// A verified driver adds a kind of work (GET/POST /api/driver/work-upgrade):
/// the documents the new work asks, each sent from here, then "ส่งคำขอ".
/// Nothing changes for the work they already do until the office approves.
class WorkUpgradeScreen extends ConsumerStatefulWidget {
  const WorkUpgradeScreen({super.key});

  @override
  ConsumerState<WorkUpgradeScreen> createState() => _WorkUpgradeScreenState();
}

class _WorkUpgradeScreenState extends ConsumerState<WorkUpgradeScreen> {
  AppLifecycleListener? _lifecycle;
  bool _sending = false;

  /// What the POST answered, shown until the next read lands.
  WorkUpgrade? _sent;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _sent = null);
    ref.invalidate(workUpgradeProvider);
    await ref.read(workUpgradeProvider.future);
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  Future<void> _request(WorkUpgrade upgrade) async {
    if (_sending) return;
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    final brand = context.brand;
    try {
      final sent = await ref.read(requestWorkUpgradeProvider)(
        upgrade.targetTier,
      );
      if (!mounted) return;
      setState(() => _sent = sent);
      ref.invalidate(workUpgradeProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'ส่งคำขอแล้ว รอเจ้าหน้าที่ตรวจ',
            style: AppTypography.label2.copyWith(color: brand.bg),
          ),
          backgroundColor: brand.text1,
        ),
      );
    } on WorkUpgradeRefusedException catch (e) {
      if (!mounted) return;
      // Already waiting (409), something still missing (422), the target
      // changed (400) or not verified (403): the next read shows which, so
      // the screen follows the server rather than this answer.
      setState(() => _sent = null);
      ref.invalidate(workUpgradeProvider);
      messenger.showSnackBar(
        SnackBar(
          key: ValueKey('work-upgrade-refused-${e.refusal.name}'),
          content: Text(e.refusal.message),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      // The server may have refused because something is missing after all:
      // read what it asks again.
      ref.invalidate(workUpgradeProvider);
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _openDoc(ServerDoc doc) {
    final type = doc.type;
    if (type != null) {
      openDocumentUpload(context, type);
    } else {
      openGenericDocumentUpload(
        context,
        apiType: doc.apiType,
        label: doc.label,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // The POST answer stands in only until the next read lands; a read after
    // it (the one the request started, or a review push) is newer.
    ref.listen(workUpgradeProvider, (_, next) {
      if (_sent != null && !next.isLoading && next.hasValue) {
        setState(() => _sent = null);
      }
    });
    final async = ref.watch(workUpgradeProvider);
    final upgrade = _sent ?? async.value;

    if (upgrade == null) {
      return RegistrationScaffold(
        icon: Icons.add_road_rounded,
        title: 'เพิ่มประเภทงาน',
        onBack: _back,
        scrollable: false,
        bottom: async.isLoading
            ? null
            : RegistrationPrimaryButton(
                label: 'ดูประเภทบริการ',
                onPressed: () => context.go('/service'),
              ),
        child: SizedBox.expand(
          child: Center(
            child: async.isLoading
                ? const MassLoadingM(size: 72)
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      // Approved since (the tier is now the target), or
                      // nothing to add.
                      'ตอนนี้ไม่มีประเภทงานที่ต้องเพิ่ม\nดูงานที่เปิดรับได้ที่ "ประเภทบริการ"',
                      key: const ValueKey('work-upgrade-none'),
                      textAlign: TextAlign.center,
                      style: AppTypography.body1.copyWith(
                        color: context.brand.text2,
                      ),
                    ),
                  ),
          ),
        ),
      );
    }

    final pending = upgrade.status == WorkUpgradeStatus.pending;
    final vehicle = upgrade.checklist.missingVehicleFields;
    final docs = upgrade.documents;
    // Name or birth date: a verified driver can't change them in the app.
    final other = upgrade.checklist.missingProfile.difference(
      vehicleProfileFields,
    );
    var number = 0;

    return RegistrationScaffold(
      icon: Icons.add_road_rounded,
      title: upgrade.title,
      subtitle: pending
          ? 'ส่งคำขอแล้ว รอเจ้าหน้าที่ตรวจ ระหว่างนี้คุณยังรับ${upgrade.currentWork}ได้ตามปกติ'
          : 'ส่งข้อมูลต่อไปนี้ให้ครบแล้วกดส่งคำขอ ระหว่างรอตรวจคุณยังรับ${upgrade.currentWork}ได้ตามปกติ',
      onBack: _back,
      onRefresh: _refresh,
      bottom: RegistrationPrimaryButton(
        key: const ValueKey('work-upgrade-request'),
        label: pending ? 'ส่งคำขอแล้ว รอเจ้าหน้าที่ตรวจ' : 'ส่งคำขอ',
        loading: _sending,
        onPressed: !pending && upgrade.canRequest
            ? () => _request(upgrade)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pending && upgrade.requestedAt != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'ส่งคำขอเมื่อ ${_when(upgrade.requestedAt!)}',
                key: const ValueKey('work-upgrade-requested-at'),
                style: AppTypography.body2.copyWith(color: context.brand.text2),
              ),
            ),
          if (upgrade.status == WorkUpgradeStatus.rejected)
            _Notice(
              key: const ValueKey('work-upgrade-rejected'),
              title: 'คำขอไม่ผ่าน',
              body:
                  '${upgrade.rejectionReason ?? 'กรุณาตรวจข้อมูลแล้วส่งคำขออีกครั้ง'}\nแก้ไขแล้วกดส่งคำขอได้อีกครั้ง',
            ),
          if (vehicle.isNotEmpty)
            RegistrationStatusRow(
              key: const ValueKey('work-upgrade-vehicle'),
              number: ++number,
              title: 'ข้อมูลรถ',
              status: RegistrationRowStatus.todo,
              statusLines: [
                'ยังไม่ได้กรอก: ${[for (final f in vehicleProfileFields)
                  if (vehicle.contains(f)) vehicleFieldLabel(f)].join(', ')}',
              ],
              onTap: () async {
                await openVehicleDetailsFix(
                  GoRouter.of(context),
                  missing: vehicle,
                );
                ref.invalidate(workUpgradeProvider);
              },
            ),
          for (final doc in docs) _docRow(doc, ++number, locked: pending),
          if (docs.isEmpty && vehicle.isEmpty && other.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'ไม่ต้องส่งเอกสารเพิ่ม กดส่งคำขอได้เลย',
                key: const ValueKey('work-upgrade-nothing-more'),
                textAlign: TextAlign.center,
                style: AppTypography.body1.copyWith(color: context.brand.text2),
              ),
            ),
          if (other.isNotEmpty)
            _Notice(
              key: const ValueKey('work-upgrade-contact'),
              title: 'ข้อมูลส่วนตัวยังไม่ครบ',
              body:
                  '${[for (final f in other) profileFieldLabel(f)].join(', ')}\nกรุณาติดต่อเจ้าหน้าที่เพื่อแก้ไข',
            ),
        ],
      ),
    );
  }

  /// "8 ธ.ค. 2569 เวลา 17:05 น.".
  static String _when(DateTime d) =>
      '${formatThaiDate(d)} เวลา ${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')} น.';

  Widget _docRow(ServerDoc doc, int number, {required bool locked}) {
    final sent = doc.uploaded && doc.status != null;
    final (status, lines, underline, canOpen) = switch (doc.status) {
      'approved' when sent => (
        RegistrationRowStatus.done,
        const ['ผ่านการอนุมัติแล้ว'],
        null,
        false,
      ),
      'pending' when sent => (
        RegistrationRowStatus.review,
        const ['ส่งแล้ว รอเจ้าหน้าที่ตรวจ'],
        null,
        false,
      ),
      'rejected' when sent => (
        RegistrationRowStatus.rejected,
        ['ถูกปฏิเสธ: ${doc.reason ?? "กรุณาส่งใหม่"}', 'แตะเพื่ออัปโหลดใหม่'],
        1,
        true,
      ),
      _ => (
        RegistrationRowStatus.todo,
        const ['ยังไม่ได้ส่ง'],
        null,
        // Asked already: the office has the request, nothing more to send
        // unless it sends something back.
        !locked,
      ),
    };
    return RegistrationStatusRow(
      key: ValueKey('work-upgrade-doc-${doc.apiType}'),
      number: number,
      title: doc.label,
      status: status,
      statusLines: lines,
      underlineLine: underline,
      onTap: canOpen ? () => _openDoc(doc) : () {},
    );
  }
}

/// A tinted note inside the list (the request was sent back, or something
/// only the office can fix).
class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: brand.badBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.label1.copyWith(color: brand.bad)),
          const SizedBox(height: 4),
          Text(body, style: AppTypography.body2.copyWith(color: brand.text1)),
        ],
      ),
    );
  }
}
