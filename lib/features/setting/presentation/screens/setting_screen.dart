import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:massdrive/features/document_registration/domain/models/vehicle_info.dart';
import 'package:massdrive/router/app_routes.dart';
import 'package:massdrive/features/home/presentation/widgets/home_coach_marks.dart';
import 'package:massdrive/core/auth/account_status_notifier.dart';
import 'package:massdrive/core/constants/qa_tools.dart';
import 'package:massdrive/core/configs/environment_config.dart';
import 'package:massdrive/common/widgets/appbar/base_appbar.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';
import 'package:massdrive/core/navigation/app_navigator.dart';
import 'package:massdrive/core/services/connectivity_monitor.dart';
import 'package:massdrive/core/utils/toast_util.dart';
import 'package:massdrive/features/auth/presentation/controllers/auth_controller.dart';
import 'package:massdrive/features/profile/domain/entities/driver_profile_entity.dart';
import 'package:massdrive/features/profile/presentation/controllers/profile_controller.dart';
import 'package:massdrive/features/review/data/customer_review_api.dart';
import 'package:massdrive/features/setting/presentation/controllers/auto_accept_controller.dart';
import 'package:massdrive/features/inbox/presentation/inbox_strings.dart';
import 'package:massdrive/features/inbox/presentation/marketing_opt_in_controller.dart';
import 'package:massdrive/features/setting/presentation/widgets/session_qa_sheet.dart';
import 'package:massdrive/features/setting/presentation/screens/dark_mode_screen.dart';
import 'package:massdrive/features/chat/presentation/screens/chat_screen.dart';

/// Real app version read from the bundle (moved here from the login footer).
/// Only the marketing version ("1.0.1"): drivers don't need the build number.
final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return info.version;
});

class SettingScreen extends ConsumerWidget {
  const SettingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restricted = AccountStatusNotifier.instance.isRestricted;
    return Scaffold(
      // Match the top bar (palette.bg) rather than the theme's pure-black
      // scaffold, so no black shows through behind the list in night mode.
      backgroundColor: context.palette.bg,
      appBar: CommonAppBar(titleText: 'การตั้งค่า', showLeftIcon: true),
      body: Container(
        color: context.palette.bg,
        child: ListView(
          // Clear the Android edge-to-edge system nav.
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewPaddingOf(context).bottom + 16,
          ),
          children: [
            // Deleted / suspended account: only logout is offered here.
            if (!restricted) ...[
              SectionHeader(
                title: "บัญชี",
                textColor: context.palette.textPrimary,
              ),

              const _AccountTile(),

              const _Divider(),

              SectionHeader(
                title: "การเชื่อมต่ออินเทอร์เน็ต",
                textColor: context.palette.textPrimary,
              ),

              const _ConnectivityCard(),
              const _Divider(),

              SectionHeader(
                title: "การตั้งค่าการให้บริการ",
                textColor: context.palette.textPrimary,
              ),

              const _AutoAcceptCard(),
              const _Divider(),

              SectionHeader(
                title: InboxStrings.of(context).notificationsSection,
                textColor: context.palette.textPrimary,
              ),

              const _MarketingOptInCard(),
              const _Divider(),

              SectionHeader(
                title: "การตั้งค่าแอป",
                textColor: context.palette.textPrimary,
              ),

              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const _LeadingIconBadge(
                  icon: Icons.brightness_6_outlined,
                ),
                title: Text(
                  "โหมดสี",
                  style: AppTypography.caption3.copyWith(
                    color: context.palette.textPrimary,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: context.palette.textTertiary,
                ),
                onTap: () => AppNavigator.push(context, const DarkModeScreen()),
              ),
              // Replays the home tour: clear the flag, go home, it plays again.
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const _LeadingIconBadge(
                  icon: Icons.tips_and_updates_outlined,
                ),
                title: Text(
                  "ดูคำแนะนำการใช้งานหน้าแรก",
                  style: AppTypography.caption3.copyWith(
                    color: context.palette.textPrimary,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: context.palette.textTertiary,
                ),
                onTap: () async {
                  await HomeCoachMarks.reset();
                  if (!context.mounted) return;
                  context.go(AppRoutes.homeNamedPage);
                  // Home may keep its state (no reload), so start it here too;
                  // maybeShow ignores a second call.
                  final root = AppRouter.rootContext;
                  if (root != null) await HomeCoachMarks.maybeShow(root);
                },
              ),
              // Developer tools — DEV builds only; hidden in preprod/prod.
              if (EnvironmentConfig.env == Environments.dev) ...[
                const _Divider(),

                SectionHeader(
                  title: "นักพัฒนา",
                  textColor: context.palette.textPrimary,
                ),

                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const _LeadingIconBadge(
                    icon: Icons.bug_report_outlined,
                  ),
                  title: Text(
                    "FCM Debug Log",
                    style: AppTypography.caption3.copyWith(
                      color: context.palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    "ดู token / สิทธิ์แจ้งเตือน / log การรับ-ส่ง push",
                    style: AppTypography.caption4.copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: context.palette.textTertiary,
                  ),
                  onTap: () => context.push(AppRoutes.fcmDebugNamedPage),
                ),

                // UI-preview for the driver→customer review screen. The real flow
                // shows it after a completed job and submits to the live endpoints
                // (SCRUM-70); this opens it with sample data just to check the UI.
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const _LeadingIconBadge(icon: Icons.star_outline),
                  title: Text(
                    "ตัวอย่างหน้ารีวิวลูกค้า",
                    style: AppTypography.caption3.copyWith(
                      color: context.palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    "ดู UI หน้าให้คะแนนลูกค้า (โหมดตัวอย่าง — ยังไม่ส่งจริง)",
                    style: AppTypography.caption4.copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: context.palette.textTertiary,
                  ),
                  onTap: () => context.push(
                    '/review-customer',
                    extra: {
                      'jobId': 'preview',
                      'service': ReviewService.ride,
                      'customerName': 'สมชาย ใจดี',
                      'subtitle': 'ตัวอย่างลูกค้า',
                      'previewMode': true,
                    },
                  ),
                ),

                // UI-preview for the chat screen. previewMode renders a sample
                // thread locally (no socket/REST), so the chat UI can be checked
                // on-device without a live job.
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const _LeadingIconBadge(icon: Icons.chat_outlined),
                  title: Text(
                    "ตัวอย่างหน้าแชท",
                    style: AppTypography.caption3.copyWith(
                      color: context.palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    "ดู UI หน้าแชทกับลูกค้า (โหมดตัวอย่าง)",
                    style: AppTypography.caption4.copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: context.palette.textTertiary,
                  ),
                  onTap: () => AppNavigator.push(
                    context,
                    const ChatScreen(
                      jobId: 'preview',
                      passengerName: 'สมชาย ใจดี',
                      previewMode: true,
                    ),
                  ),
                ),

                // UI-preview for the out-of-service-area warning dialog.
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const _LeadingIconBadge(
                    icon: Icons.wrong_location_outlined,
                  ),
                  title: Text(
                    "ตัวอย่าง dialog นอกพื้นที่",
                    style: AppTypography.caption3.copyWith(
                      color: context.palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    "ดู dialog เตือน \"อยู่นอกพื้นที่ให้บริการ\" (โหมดตัวอย่าง)",
                    style: AppTypography.caption4.copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: context.palette.textTertiary,
                  ),
                  onTap: () =>
                      showServiceAreaNoticeDialog(context, areaName: 'นนทบุรี'),
                ),
                const _Divider(),
              ],
            ],

            SectionHeader(
              title: "ออกจากระบบ",
              textColor: AppColors.semanticErrorBgHigh,
              center: true,
              onTap: () {
                _showLogoutDialog(context, ref);
              },
            ),

            const SizedBox(height: 24),
            // App version footer (moved from the login screen). In QA builds
            // (--dart-define=QA_TOOLS=true) seven taps open "ทดสอบ session".
            Center(
              child: kQaToolsEnabled
                  ? _SecretTaps(
                      onUnlocked: () => showSessionQaSheet(context),
                      child: _versionLabel(context, ref),
                    )
                  : _versionLabel(context, ref),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _versionLabel(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Text(
        ref
            .watch(appVersionProvider)
            .maybeWhen(data: (v) => 'เวอร์ชัน $v', orElse: () => ''),
        style: AppTypography.caption4.copyWith(
          color: context.palette.textTertiary,
        ),
      ),
    );
  }
}

/// WARN-ONLY notice (SCRUM-99): the driver's zone isn't open yet, but this
/// never blocks. [onAcknowledge] (optional) runs when the driver taps
/// "รับทราบ" — the go-online path uses it to proceed online so work continues
/// as normal. Copy/area come from the backend, with Thai fallbacks.
void showServiceAreaNoticeDialog(
  BuildContext context, {
  String? areaName,
  String? message,
  Future<void> Function()? onAcknowledge,
}) {
  final body = (message?.isNotEmpty ?? false)
      ? message!
      : 'ขณะนี้ยังไม่เปิดให้บริการในพื้นที่ของคุณ\n'
            'กรุณาลองใหม่อีกครั้งภายหลัง';
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: dialogContext.palette.surface,
      title: Row(
        children: [
          Icon(
            Icons.wrong_location_outlined,
            color: AppColors.foundationOrange500,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'ยังไม่เปิดให้บริการในพื้นที่นี้',
              style: AppTypography.heading5.copyWith(
                color: dialogContext.palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            body,
            style: AppTypography.caption4.copyWith(
              color: dialogContext.palette.textSecondary,
              height: 1.5,
            ),
          ),
          if (areaName?.isNotEmpty ?? false) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.foundationOrange500.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.place_outlined,
                    size: 16,
                    color: AppColors.foundationOrange600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'ตำแหน่งของคุณ: $areaName',
                    style: AppTypography.caption4.copyWith(
                      color: AppColors.foundationOrange600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        // Single acknowledge button — warn-only: proceed and keep working.
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              onAcknowledge?.call();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.foundationOrange600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
            child: Text(
              'รับทราบ',
              style: AppTypography.label1.copyWith(color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

void _showLogoutDialog(BuildContext parentContext, WidgetRef ref) {
  showDialog(
    context: parentContext,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: dialogContext.palette.surface,
      title: Text(
        "คุณต้องการออกจากระบบ?",
        style: AppTypography.caption3.copyWith(
          color: dialogContext.palette.textPrimary,
        ),
      ),
      actions: [
        TextButton(
          child: Text(
            "ยกเลิก",
            style: AppTypography.caption3.copyWith(
              color: dialogContext.palette.textTertiary,
            ),
          ),
          onPressed: () => Navigator.pop(dialogContext),
        ),
        TextButton(
          child: Text(
            "ออกจากระบบ",
            style: AppTypography.caption3.copyWith(
              color: AppColors.semanticErrorFgHigh,
            ),
          ),
          onPressed: () async {
            Navigator.pop(dialogContext); // ปิด popup ก่อน
            await ref.read(authControllerProvider.notifier).logout();

            // The setting screen is opened as an imperative route on top of
            // the go_router stack, so context.go alone leaves it covering the
            // login page. Clear every imperative route first, then go to login.
            if (parentContext.mounted) {
              Navigator.of(
                parentContext,
                rootNavigator: true,
              ).popUntil((route) => route.isFirst);
              AppNavigator.go(parentContext, AppRoutes.loginNamedPage);
            }
          },
        ),
      ],
    ),
  );
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Color? textColor;
  final VoidCallback? onTap;

  /// Center the title instead of left-aligning it (used for the standalone
  /// "ออกจากระบบ" action row).
  final bool center;

  const SectionHeader({
    super.key,
    required this.title,
    this.textColor,
    this.onTap,
    this.center = false,
  });

  @override
  Widget build(BuildContext context) {
    final header = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        mainAxisAlignment: center
            ? MainAxisAlignment.center
            : MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: AppTypography.caption3.copyWith(
              color: textColor ?? context.palette.textPrimary,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return header;

    return InkWell(onTap: onTap, child: header);
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Divider(color: context.palette.border, height: 1);
  }
}

/// A rounded-square icon chip used as a leading glyph on setting rows/cards,
/// so the screen reads like a modern settings list instead of bare text rows.
class _LeadingIconBadge extends StatelessWidget {
  final IconData icon;
  final Color? background;
  final Color? iconColor;
  final double size;

  const _LeadingIconBadge({
    required this.icon,
    this.background,
    this.iconColor,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background ?? context.palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        icon,
        size: size * 0.5,
        color: iconColor ?? context.palette.textPrimary,
      ),
    );
  }
}

/// Live internet-stability indicator + alert. Watches [connectivityMonitorProvider]:
/// green when stable, amber on a weak/unstable signal, red when offline — and
/// toasts a warning the moment the connection degrades while this screen is open.
/// The driver's photo from the profile (`avatar_url`), in a 40px circle;
/// the plain person badge when there is none or it fails to load.
@visibleForTesting
class SettingsProfilePhoto extends StatelessWidget {
  final String? url;

  const SettingsProfilePhoto({super.key, required this.url});

  static const _fallback = _LeadingIconBadge(
    icon: Icons.person_outline_rounded,
  );

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    if (url == null || url.isEmpty) return _fallback;
    return ClipOval(
      key: const Key('settings-profile-photo'),
      child: Image.network(
        url,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback,
      ),
    );
  }
}

class _ConnectivityCard extends ConsumerWidget {
  const _ConnectivityCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Alert on degrade: fire a toast when quality drops to weak/offline.
    ref.listen<NetworkStatus>(connectivityMonitorProvider, (prev, next) {
      if (prev?.quality == next.quality) return;
      if (next.quality == NetworkQuality.offline) {
        ToastUtil.showErrorToast('ไม่มีสัญญาณอินเทอร์เน็ต');
      } else if (next.quality == NetworkQuality.weak) {
        ToastUtil.showErrorToast('สัญญาณอินเทอร์เน็ตอ่อน / ไม่เสถียร');
      }
    });

    final status = ref.watch(connectivityMonitorProvider);
    final v = _visualFor(context, status);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: v.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: v.accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: v.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: status.quality == NetworkQuality.checking
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: v.accent,
                    ),
                  )
                : Icon(v.icon, color: v.accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v.title,
                  style: AppTypography.caption3.copyWith(
                    color: context.palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  v.subtitle,
                  style: AppTypography.caption4.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () =>
                ref.read(connectivityMonitorProvider.notifier).refresh(),
            icon: Icon(Icons.refresh, color: context.palette.textTertiary),
            tooltip: 'ตรวจสอบอีกครั้ง',
          ),
        ],
      ),
    );
  }

  /// Qualitative latency label (instead of raw ms): ดีมาก / ดี / อ่อน / อ่อนมาก.
  String _latencyLabel(int ms) {
    if (ms < 150) return 'ดีมาก';
    if (ms < 350) return 'ดี';
    if (ms < 700) return 'อ่อน';
    return 'อ่อนมาก';
  }

  _ConnectivityVisual _visualFor(BuildContext context, NetworkStatus s) {
    final ping = s.latencyMs != null ? ' · ${_latencyLabel(s.latencyMs!)}' : '';
    final net = s.isMobile ? 'เน็ตมือถือ' : 'Wi-Fi';
    switch (s.quality) {
      case NetworkQuality.good:
        return _ConnectivityVisual(
          icon: Icons.wifi,
          accent: AppColors.semanticSuccessBgHigh,
          background: context.palette.surfaceAlt,
          title: 'อินเทอร์เน็ตเสถียร',
          subtitle: '$net$ping',
        );
      case NetworkQuality.weak:
        return _ConnectivityVisual(
          icon: Icons.network_check,
          accent: AppColors.foundationOrange500,
          background: AppColors.foundationOrange500.withValues(alpha: 0.12),
          title: 'สัญญาณอ่อน / ไม่เสถียร',
          subtitle: 'การเชื่อมต่อช้า อาจรับงานไม่ทัน$ping',
        );
      case NetworkQuality.offline:
        return _ConnectivityVisual(
          icon: Icons.wifi_off,
          accent: AppColors.semanticErrorFgHigh,
          background: AppColors.semanticErrorFgHigh.withValues(alpha: 0.12),
          title: s.hasCarrier ? 'เชื่อมต่ออินเทอร์เน็ตไม่ได้' : 'ไม่มีสัญญาณ',
          subtitle: 'ตรวจสอบ Wi-Fi หรือเน็ตมือถือของคุณ',
        );
      case NetworkQuality.checking:
        return _ConnectivityVisual(
          icon: Icons.wifi_find,
          accent: context.palette.textTertiary,
          background: context.palette.surfaceAlt,
          title: 'กำลังตรวจสอบการเชื่อมต่อ...',
          subtitle: 'โปรดรอสักครู่',
        );
    }
  }
}

class _ConnectivityVisual {
  final IconData icon;
  final Color accent;
  final Color background;
  final String title;
  final String subtitle;
  const _ConnectivityVisual({
    required this.icon,
    required this.accent,
    required this.background,
    required this.title,
    required this.subtitle,
  });
}

class _AccountTile extends ConsumerStatefulWidget {
  const _AccountTile();

  @override
  ConsumerState<_AccountTile> createState() => _AccountTileState();
}

class _AccountTileState extends ConsumerState<_AccountTile> {
  @override
  void initState() {
    super.initState();
    // Re-read the (keepAlive) profile on open so the photo is current; with
    // none loaded yet, build() fetches it with the loader instead.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ref.read(profileControllerProvider).profile == null) {
        return;
      }
      ref.read(profileControllerProvider.notifier).fetchProfile(silent: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(profileControllerProvider);
    final profile = profileState.profile;

    if (profile == null) {
      if (!profileState.isLoading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(profileControllerProvider.notifier).fetchProfile();
        });
      }
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: const _LeadingIconBadge(icon: Icons.person_outline_rounded),
        title: SizedBox(
          height: 16,
          width: 120,
          child: LinearProgressIndicator(
            backgroundColor: context.palette.surfaceAlt,
            valueColor: AlwaysStoppedAnimation<Color>(
              context.palette.textTertiary,
            ),
          ),
        ),
        subtitle: const SizedBox(height: 8),
        trailing: Icon(
          Icons.chevron_right,
          color: context.palette.textTertiary,
        ),
        onTap: () {
          context.push(AppRoutes.editProfileNamedPage);
        },
      );
    }

    final fullName = profile.fullName;
    final phone = profile.phone ?? '';
    final plate = plateWithProvince(
      profile.vehiclePlate,
      profile.vehicleProvince,
    );

    final subtitleParts = <String>[];
    if (plate.isNotEmpty) {
      subtitleParts.add(plate);
    }
    if (phone.isNotEmpty) {
      subtitleParts.add(phone);
    }
    final subtitleText = subtitleParts.isNotEmpty
        ? subtitleParts.join(' • ')
        : 'ไม่มีข้อมูลยานพาหนะและเบอร์โทรศัพท์';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: SettingsProfilePhoto(url: profile.photoUrl),
      title: Text(
        fullName,
        style: AppTypography.caption3.copyWith(
          color: context.palette.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitleText,
        style: AppTypography.caption4.copyWith(
          color: context.palette.textSecondary,
        ),
      ),
      trailing: Icon(Icons.chevron_right, color: context.palette.textTertiary),
      onTap: () {
        context.push(AppRoutes.editProfileNamedPage);
      },
    );
  }
}

/// PDPA marketing consent: campaigns (push + inbox) only. Shown on and
/// locked until the backend serves the setting.
class _MarketingOptInCard extends ConsumerWidget {
  const _MarketingOptInCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = InboxStrings.of(context);
    final optIn = ref.watch(marketingOptInProvider);
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _LeadingIconBadge(
                icon: Icons.campaign_outlined,
                size: 36,
                background: AppColors.foundationOrange100,
                iconColor: AppColors.foundationOrange600,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.marketingTitle,
                  style: AppTypography.caption3.copyWith(
                    color: context.palette.textPrimary,
                  ),
                ),
              ),
              Switch(
                value: optIn.enabled,
                activeThumbColor: Colors.green,
                onChanged: optIn.available
                    ? (value) async {
                        final ok = await ref
                            .read(marketingOptInProvider.notifier)
                            .set(value);
                        if (!ok) ToastUtil.showErrorToast(s.marketingFailed);
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            s.marketingBody,
            style: AppTypography.caption4.copyWith(
              color: context.palette.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoAcceptCard extends ConsumerWidget {
  const _AutoAcceptCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isEnabled = ref.watch(autoAcceptProvider);
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0B5E3C),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _LeadingIconBadge(
            icon: Icons.bolt_rounded,
            size: 36,
            background: Colors.white.withOpacity(0.15),
            iconColor: Colors.white,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "รับงานอัตโนมัติ",
                  style: AppTypography.caption3.copyWith(
                    // Card keeps its dark-green brand fill in both themes, so
                    // the text stays light rather than following the palette.
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "ระบบจะรับงานให้อัตโนมัติเมื่อหมดเวลานับถอยหลัง",
                  style: AppTypography.caption4.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
          Switch(
            value: isEnabled,
            activeThumbColor: Colors.green,
            onChanged: (value) =>
                ref.read(autoAcceptProvider.notifier).setEnabled(value),
          ),
        ],
      ),
    );
  }
}

/// Calls [onUnlocked] after 7 taps, each within 1.5 s of the last.
class _SecretTaps extends StatefulWidget {
  const _SecretTaps({required this.child, required this.onUnlocked});

  final Widget child;
  final VoidCallback onUnlocked;

  @override
  State<_SecretTaps> createState() => _SecretTapsState();
}

class _SecretTapsState extends State<_SecretTaps> {
  int _count = 0;
  DateTime? _last;

  void _tap() {
    final now = DateTime.now();
    if (_last == null ||
        now.difference(_last!) > const Duration(milliseconds: 1500)) {
      _count = 0;
    }
    _last = now;
    if (++_count >= 7) {
      _count = 0;
      widget.onUnlocked();
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _tap,
    child: widget.child,
  );
}
