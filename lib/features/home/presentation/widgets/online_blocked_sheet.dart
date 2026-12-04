import 'package:dio/dio.dart';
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

/// Why POST /api/driver/online refused: the body's `code`
/// (`documents_not_verified`, `vehicle_details_missing`, …) and, for the
/// vehicle, its `missing_profile` fields. Null code for anything else.
({String? code, Set<String> missing}) onlineRefusalOf(Object error) {
  if (error is DioException && error.response?.statusCode == 403) {
    final data = error.response?.data;
    if (data is Map) {
      final missing = data['missing_profile'];
      return (
        code: data['code'] as String?,
        missing: {for (final f in missing is List ? missing : const []) '$f'},
      );
    }
  }
  return (code: null, missing: const {});
}

/// `vehicle_details_missing`: open the ข้อมูลรถ form with [missing]
/// highlighted, and once it is saved try going online again. A second
/// refusal is handled the same way (documents → the sheet).
Future<void> fixVehicleThenGoOnline(
  BuildContext context,
  Set<String> missing, {
  required Future<void> Function() goOnline,
}) async {
  final saved = await openVehicleDetailsFix(
    GoRouter.of(context),
    missing: missing,
  );
  if (!saved || !context.mounted) return;
  try {
    await goOnline();
  } catch (e) {
    if (!context.mounted) return;
    final refusal = onlineRefusalOf(e);
    if (refusal.code == 'vehicle_details_missing') {
      return fixVehicleThenGoOnline(
        context,
        refusal.missing,
        goOnline: goOnline,
      );
    }
    if (refusal.code == 'documents_not_verified') {
      await showOnlineBlockedSheet(context);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('ไม่สามารถเปิดรับงานได้ กรุณาลองใหม่อีกครั้ง'),
      ),
    );
  }
}

/// What the driver must still do before going online, from
/// registration/status: send a document that is missing or sent back, wait
/// for one under review, fill in the vehicle (plate, province, colour).
///
/// Shown when POST /api/driver/online answers 403 `documents_not_verified`
/// (verified or not: the office can switch a document on later), and from
/// home's "อัปเดตข้อมูลก่อนรับงาน" ([update]). The old sheet only said
/// "ยังไม่ได้รับการอนุมัติ" and a verified food rider had no way on.
Future<void> showOnlineBlockedSheet(
  BuildContext context, {
  Future<ServerChecklist> Function()? load,
  bool update = false,
}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => OnlineBlockedSheet(
      update: update,
      load:
          load ??
          () => getIt<DocumentRegistrationRepository>().fetchServerChecklist(),
    ),
  );
}

class OnlineBlockedSheet extends StatefulWidget {
  const OnlineBlockedSheet({
    super.key,
    required this.load,
    this.update = false,
  });

  final Future<ServerChecklist> Function() load;

  /// Opened from home before any refusal: says "update", not "refused".
  final bool update;

  @override
  State<OnlineBlockedSheet> createState() => _OnlineBlockedSheetState();
}

class _OnlineBlockedSheetState extends State<OnlineBlockedSheet> {
  late final Future<ServerChecklist> _checklist = widget.load();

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
      child: FutureBuilder<ServerChecklist>(
        future: _checklist,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          // Status unreadable: fall back to the checklist.
          if (snap.hasError || snap.data == null) return const _Fallback();
          final checklist = snap.data!;
          final docs = checklist.blockers;
          final vehicle = checklist.missingVehicleFields;
          if (docs.isEmpty && vehicle.isEmpty) {
            return widget.update ? const _AllDone() : const _NoWorkType();
          }
          return _Blockers(docs: docs, vehicle: vehicle, update: widget.update);
        },
      ),
    );
  }
}

class _Blockers extends StatelessWidget {
  const _Blockers({
    required this.docs,
    required this.vehicle,
    required this.update,
  });

  final List<GateDoc> docs;
  final Set<String> vehicle;
  final bool update;

  @override
  Widget build(BuildContext context) {
    final waitingOnly =
        vehicle.isEmpty && docs.every((d) => d.state == GateDocState.pending);
    final (icon, title, body) = waitingOnly
        ? (
            Icons.hourglass_top_rounded,
            'รอเจ้าหน้าที่ตรวจเอกสาร',
            'เอกสารด้านล่างส่งแล้ว เริ่มรับงานได้เมื่อเจ้าหน้าที่อนุมัติ',
          )
        : update
        ? (
            Icons.assignment_late_rounded,
            'อัปเดตข้อมูลก่อนรับงาน',
            'กรอกข้อมูลและส่งเอกสารด้านล่างให้ครบ เมื่อเจ้าหน้าที่อนุมัติแล้วจึงจะเริ่มรับงานได้',
          )
        : (
            Icons.warning_amber_rounded,
            'ยังเริ่มรับงานไม่ได้ ข้อมูลยังไม่ครบ',
            'กรอกข้อมูลและส่งเอกสารด้านล่างให้ครบ และรอเจ้าหน้าที่อนุมัติ จึงจะเริ่มรับงานได้',
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(icon: icon, title: title, body: body),
        const SizedBox(height: 20),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              if (vehicle.isNotEmpty) _VehicleRow(missing: vehicle),
              for (final d in docs) _DocRow(doc: d),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _CloseButton(),
      ],
    );
  }
}

/// Plate, province and colour, by the names the ข้อมูลรถ form uses.
String vehicleFieldLabel(String field) => switch (field) {
  'vehicle_plate' => 'เลขทะเบียนรถ',
  'vehicle_province' => 'จังหวัด',
  'vehicle_color' => 'สีรถ',
  _ => field,
};

class _VehicleRow extends StatelessWidget {
  const _VehicleRow({required this.missing});

  final Set<String> missing;

  @override
  Widget build(BuildContext context) {
    final fields = [
      for (final f in vehicleProfileFields)
        if (missing.contains(f)) vehicleFieldLabel(f),
    ];
    return _Row(
      rowKey: const ValueKey('online-blocker-vehicle'),
      title: 'ข้อมูลรถ',
      status: 'ยังไม่ได้กรอก: ${fields.join(', ')}',
      statusColor: AppColors.foundationOrange600,
      action: 'กรอกข้อมูล',
      actionKey: const ValueKey('online-blocker-fill-vehicle'),
      onAction: (router) => openVehicleDetailsFix(router, missing: missing),
    );
  }
}

class _DocRow extends StatelessWidget {
  const _DocRow({required this.doc});

  final GateDoc doc;

  @override
  Widget build(BuildContext context) {
    final (statusText, statusColor) = switch (doc.state) {
      GateDocState.missing => ('ยังไม่ได้ส่ง', AppColors.foundationOrange600),
      GateDocState.rejected => ('ถูกส่งกลับ', AppColors.semanticErrorFgHigh),
      GateDocState.pending => (
        'ส่งแล้ว รอเจ้าหน้าที่ตรวจ',
        context.palette.textSecondary,
      ),
    };
    final type = doc.type;
    return _Row(
      rowKey: ValueKey('online-blocker-${doc.apiType}'),
      title: doc.label,
      status: statusText,
      statusColor: statusColor,
      reason: doc.reason,
      // Pending: wait. Otherwise send it; a type this app has no screen for
      // goes through the generic photo upload.
      action: doc.state == GateDocState.pending ? null : 'ส่งเอกสาร',
      actionKey: ValueKey('online-blocker-send-${doc.apiType}'),
      onAction: (router) => type != null
          ? openDocumentUploadWith(router, type)
          : openGenericDocumentUploadWith(
              router,
              apiType: doc.apiType,
              label: doc.label,
            ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.rowKey,
    required this.title,
    required this.status,
    required this.statusColor,
    required this.action,
    required this.actionKey,
    required this.onAction,
    this.reason,
  });

  final Key rowKey;
  final String title;
  final String status;
  final Color statusColor;
  final String? reason;

  /// The button's label; null for none.
  final String? action;
  final Key actionKey;

  /// Runs after the sheet is closed, with the router taken before.
  final void Function(GoRouter router) onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      key: rowKey,
      margin: const EdgeInsets.only(bottom: 10),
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
                  title,
                  style: AppTypography.label2.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  status,
                  style: AppTypography.caption3.copyWith(color: statusColor),
                ),
                if (reason case final reason?) ...[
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
          if (action case final label?) ...[
            const SizedBox(width: 12),
            ElevatedButton(
              key: actionKey,
              onPressed: () {
                final router = GoRouter.of(context);
                Navigator.pop(context);
                onAction(router);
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
                label,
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

/// Opened from home but nothing is missing any more (sent meanwhile).
class _AllDone extends StatelessWidget {
  const _AllDone();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          icon: Icons.check_circle_rounded,
          title: 'ข้อมูลครบแล้ว',
          body: 'ไม่มีข้อมูลหรือเอกสารที่ต้องส่งเพิ่ม',
        ),
        SizedBox(height: 28),
        _CloseButton(),
      ],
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
