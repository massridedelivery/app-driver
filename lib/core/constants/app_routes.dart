import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:massdrive/features/home/presentation/screens/home_screen.dart';

class AppRoutes {
  static const root = '/';
  static const splashNamedPage = '/splash';
  static const loginNamedPage = '/login';
  static const registerNamedPage = '/register';
  static const otpNamedPage = '/otp_screen';
  static const homeNamedPage = '/home';
  static const homeDetailsNamedPage = 'details';
  static const incomeNamedPage = '/income';
  static const incomeDetailsNamedPage = 'details';
  static const profileNamedPage = '/profile';
  static const profileDetailsNamedPage = 'details';
  static const editProfileNamedPage = '/editProfile';
  static const editProfileDetailsNamedPage = 'details';
  static const serviceTypeNamedPage = '/service';

  /// A verified driver adding a kind of work (ประเภทบริการ → เพิ่มงาน…).
  static const workUpgradeNamedPage = '/work-upgrade';
  static const serviceTypeDetailsNamedPage = 'details';
  static const historyNamedPage = '/history';
  static const historyDetailsNamedPage = 'details';
  static const historyDetailNamedPage = '/history_detail';
  static const historyDetailDetailsNamedPage = 'details';
  static const cashWalletNamedPage = '/cash-wallet';
  static const questsNamedPage = '/quests';
  static const referralNamedPage = '/referral';

  /// Rides booked ahead: "งานของฉัน" (`?tab=board` opens the board).
  static const advanceJobsNamedPage = '/advance-jobs';
  static const tripCalendarNamedPage = '/trip-calendar';
  static const topupHistoryNamedPage = '/topup-history';
  static const transactionsNamedPage = '/transactions';
  static const creditHistoryNamedPage = '/credit-history';
  static const creditWalletNamedPage = '/credit-wallet';
  static const payoutHistoryNamedPage = '/payout-history';
  static const settingNamedPage = '/setting';
  static const accountRestrictedNamedPage = '/account-restricted';
  static const forceUpdateNamedPage = '/force-update';
  static const inboxNamedPage = '/inbox';
  static const inboxDetailNamedPage = '/inbox/detail';
  static const settingDetailsNamedPage = 'details';
  static const incomingJobNamedPage = '/incoming-job';
  static const foodLiveNamedPage = '/food-live';

  static const documentRegistrationChecklistNamedPage =
      '/document-registration';
  static const documentRegistrationProfileNamedPage =
      '/document-registration/basic-profile';
  static const documentRegistrationUploadNamedPage =
      '/document-registration/upload-document';
  static const documentRegistrationVehicleNamedPage =
      '/document-registration/vehicle-info';
  static const documentRegistrationBankNamedPage =
      '/document-registration/bank-account';
  static const documentRegistrationConsentNamedPage =
      '/document-registration/consent';

  static const fcmDebugNamedPage = '/fcm-debug';

  static Widget errorWidget(BuildContext context, GoRouterState state) =>
      const HomeScreen();

  // =========================
  // Root / Standalone
  // =========================
  static const splashPath = '/splash';
  static const onboardingPath = '/onboarding';
  static const loginPath = '/login';
  static const registerPath = '/register';

  // =========================
  // Shell
  // =========================
  static const shellPath = '/app';

  // =========================
  // Shell tabs (RELATIVE)
  // =========================
  static const homePath = 'home';
  static const incomePath = 'incomePath';
  static const profilePath = 'profile';

  // =========================
  // Others (push from anywhere)
  // =========================
  static const settingsPath = '/settings';
  static const webViewPath = '/webview';
  static const checkoutPath = '/checkout';
  static const talkerPath = '/debug_talker';

  // =========================
  // Names
  // =========================
  static const splashName = 'splash';
  static const onboardingName = 'onboarding';
  static const loginName = 'login';
  static const registerName = 'register';

  static const shellName = 'shell';

  static const homeName = 'home';
  static const incomeName = 'income';
  static const myCartName = 'my_cart';
  static const profileName = 'profile';

  static const settingsName = 'settings';
  static const webViewName = 'webview';
  static const checkoutName = 'checkout';
  static const talkerName = 'debug_talker';
  static const cashWalletName = 'cash_wallet';
  static const creditWalletName = 'credit_wallet';
}
