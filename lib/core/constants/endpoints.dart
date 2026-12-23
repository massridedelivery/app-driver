abstract class Endpoints {
  static const fetchProductDetail = '/v1/product';

  static const paymentRecent = '/v1/payment/recent';
  static const checkoutValidate = '/v1/checkout/validate';
  static const createOrder = '/v1/orders/create-order';
  static const defaultAddress = '/v1/users/addresses/default';

  // MARK: WebSockets
  static const websocketPath = '/ws';

  // MARK: Auth
  static const otpPhoneRequest = '/auth/otp/send';
  static const phoneVerify = '/auth/otp/verify';
  // Add/change the signed-in account's number (BE v1.6.26): an SMS code,
  // then verify. The only way to change the driver's phone —
  // PUT /api/driver/profile ignores `phone`.
  static const phoneLinkSend = '/auth/phone/send';
  static const phoneLinkVerify = '/auth/phone/verify';
  static const login = '/auth/login';
  static const register = '/auth/register';

  // MARK: App config (runtime)
  static const configSupport = '/api/config/support';

  /// Public, no auth: OK / SUGGEST_UPDATE / FORCE_UPDATE for this build.
  static const configVersion = '/api/config/version';

  // MARK: Driver profile
  static const driverProfile = '/api/driver/profile';
  static const driverOnline = '/api/driver/online';
  static const documentProfilePhoto = '/api/driver/documents/profile-photo';
  static const driverOffline = '/api/driver/offline';
  static const driverStatus = '/api/driver/status';
  static const documentUploadUrl = '/api/media/upload-url';
  static const mediaConfirm = '/api/media/confirm';

  /// The file itself, with the driver's Bearer token — the fallback when a
  /// chat image's signed `media_url` (5 min) has expired.
  static String mediaFile(String fileKey) => '/api/media/files/$fileKey';
  static const documentConfirm = '/api/driver/documents';
  static const mediaView = '/api/media/view';

  // In-job chat moderation (UGC safety — Apple req). Scoped by room_id
  // (job:/order:/messenger:{id}); the backend resolves the counterpart.
  static const chatReport = '/api/driver/chat/report';
  static const chatBlock = '/api/driver/chat/block';
  // Registration final-submit + status (SCRUM-75). Submit sends the accepted
  // consents (e.g. criminal_record_check); status returns MissingConsents /
  // MissingDocuments. Both auth by the driver token.
  static const registrationSubmit = '/api/driver/registration/submit';
  static const registrationStatus = '/api/driver/registration/status';

  // A verified driver adding a kind of work (food and parcels → passengers
  // too, or the other way round): GET what the target asks, POST the request.
  static const workUpgrade = '/api/driver/work-upgrade';

  static const phoneRegister = '/v1/auth/register-phone';
  static const phoneLogin = '/v1/auth/login-phone';
  static const phoneSelfVerify = '/v1/auth/self-verify-phone';
  static const phoneEdit = '/v1/auth/edit-phone-number';
  static const phoneChangePassword = '/v1/auth/change-password-phone';
  static const logout = '/v1/auth/logout';
  static const refreshToken = '/auth/refresh';

  // MARK: Me
  static const me = '/v1/me';
  static const meUpdate = '/v1/me/update';
  static const meAvatarUpload = '/v1/me/avatar/upload';
  static const meAddresses = '/v1/me/addresses';
  static const createAddress = '/v1/me/addresses/create';
  static const updateAddress = '/v1/me/address/update';
  static const deleteAddress = '/v1/me/address/delete';
  static const deliveryAddress = '/v1/users/addresses';

  // MARK: Shopping
  static const myCart = '/v1/carts/summary';
  static const adjustMiniCarts = '/v1/cart/mini/adjust';
  static const adjustCarts = '/v1/cart/adjust-qty';
  static const usersRequestOtp = '/v1/users/request-otp';
  static const miniCart = '/v1/cart/mini';

  // MARK: Payment
  static const paymentSummary = '/v1/orders/payment-summary';
  static const paymentStatus = '/v1/orders/payment-status';
  static const paymentMethods = '/v1/payment-methods/checkout';
  static const cardList = '/v1/payment/cards';

  // MARK: Consent
  /// /v1/me/consent/missing
  static const missingConsent = '/v1/me/consent/missing';

  /// /v1/me/consent/update
  static const updateConsent = '/v1/me/consent/update';

  // MARK: Content
  static const home = '/v1/content/app/home';
  static const template = '/v1/content/template';
  static const productList = '/v1/product/list';
  static const microSite = '/v1/content/microsites';

  // MARK: Loyalty
  static const loyaltyPointsBalance = '/v1/me/points/balance';
  static const loyaltyPointsHistory = '/v1/me/points/history';

  // MARK: Order
  static const myOrder = '/v1/my-orders';
  static const orderDetail = '/v1/orders/buyer/order-detail';
  static const myOrderToPay = '/v1/orders/buyer/my-orders/to-pay';
  static const toPayOrderDetail = '/v1/orders/buyer/bill-detail';
  static const orderRepayment = '/v1/orders/re-payment';

  // MARK: Loyalty Reward
  static const rewardCampaigns = '/v1/reward/campaign/list';
  static const rewardCampaignsDetail = '/v1/reward/campaign';
  static const rewardCampaignRedeem = '/v1/reward/campaign/redeem';
  static const redeemDetail = '/v1/reward/campaign/redeemed';
  static const rewardMyRedeems = '/v1/reward/redemptions';

  // MARK: Payment
  static const paymentCards = '/v1/payment/save/cards';
  static const paymentDeleteCard = '/v1/payment/card/delete';
  static const paymentAddCard = '/v1/payment/card/add';

  // MARK: Driver Actions & Jobs
  static const driverJobsCancel = '/api/driver/jobs/:id/cancel';
  static const driverJobsStopsArrive =
      '/api/driver/jobs/:id/stops/:stop_id/arrive';
  static const driverJobsStopsDepart =
      '/api/driver/jobs/:id/stops/:stop_id/depart';
  static const driverJobsStatus = '/api/driver/jobs/:id/status';
  // Accept a ride offer (BE #198): 200 accepted (a repeat by the same driver
  // too), 409 {"code":"job_taken"} when another driver got it.
  static const driverJobsAccept = '/api/driver/jobs/:id/accept';
  static const driverJobsActive = '/api/driver/jobs/active';
  // Back-to-back rides (b2b_dispatch_enabled): the ride queued as the
  // driver's next one while they finish a trip (404 {"code":"no_next_ride"}
  // when none), and giving it up (404 no_next_ride when it isn't theirs).
  static const driverJobsNext = '/api/driver/jobs/next';
  static const driverJobsUnqueue = '/api/driver/jobs/:id/unqueue';
  // One ride the driver is or was on: its `status` tells a ride the back
  // office closed (COMPLETED) from one cancelled while the app was away.
  static const driverJob = '/api/driver/jobs/:id';
  // Cross-vertical pending-offer recovery (dev15). Replaces the ride-only
  // /api/driver/jobs/active_offer, which spoke for one vertical and deleted the
  // shared Redis offer lock. Response: { type: ride|food|messenger, <type>: {…} }.
  // 404 "no active offer found" = simply no offer (not an error).
  static const driverActiveOffer = '/api/driver/active-offer';

  // MARK: End-of-job payment collection (SCRUM-86)
  /// Mint/return a QR payment intent for the payer to scan. Idempotent — a
  /// still-live QR is returned as-is with `reused=true` (never mint twice).
  static const driverJobPaymentIntent = '/api/driver/jobs/:id/payment-intent';
  static const messengerOrderPaymentIntent =
      '/api/messenger/driver/orders/:id/payment-intent';
  // Poll uses the existing `paymentIntent(intentId)` helper below.
  /// Confirm cash received (messenger only) → settlement. Ride cash settles via
  /// the complete-job call itself, so it has no separate endpoint.
  /// Costs the driver paid for the customer, as the job's total (BE #66):
  /// ride toll {toll_fee}, ride / parcel other cost {other_fee, note}.
  static const driverJobToll = '/api/driver/jobs/:id/toll';
  static const driverJobOtherFee = '/api/driver/jobs/:id/other-fee';
  static const messengerOrderOtherFee =
      '/api/messenger/driver/orders/:id/other-fee';

  static const messengerOrderCollectCash =
      '/api/messenger/driver/orders/:id/collect-cash';

  /// Held fares awaiting finance review (payment-override claims, dev15).
  static const driverPaymentsHeld = '/api/driver/payments/held';

  /// Cross-vertical "what am I doing now" index (SCRUM-45, v1.6.0-dev20).
  /// Lean summary — probe for `type`+`id`, then fetch detail per vertical.
  static const driverActive = '/api/driver/active';

  /// Permanent account deletion (SCRUM-61). DELETE, auth, optional body
  /// `{ "reason": "..." }`.
  static const driverAccount = '/api/driver/account';

  // MARK: Wallet & Earnings
  /// HTTP fallback for the socket's `location_update` (backgrounded app or
  /// socket down): `{"lat","lng"}` → `{"status":"location updated"}`.
  static const driverLocation = '/api/driver/location';
  // MARK: Advance booking — the driver board (งานจองล่วงหน้า)
  /// `{enabled}`: show the advance booking section (advance_driver_enabled).
  static const driverAdvanceBookingConfig =
      '/api/driver/advance-booking/config';
  static const driverAdvanceJobs = '/api/driver/advance-jobs';
  static const driverAdvanceJobsEligibility =
      '/api/driver/advance-jobs/eligibility';
  static const driverAdvanceJobsMine = '/api/driver/advance-jobs/mine';
  static String driverAdvanceJobClaim(String id) =>
      '/api/driver/advance-jobs/$id/claim';
  static String driverAdvanceJobRelease(String id) =>
      '/api/driver/advance-jobs/$id/release';
  static String driverAdvanceJobStart(String id) =>
      '/api/driver/advance-jobs/$id/start';
  /// "ลูกค้าไม่มา" on a ride booked ahead, after the wait.
  static String driverJobNoShow(String id) => '/api/driver/jobs/$id/no-show';

  // Refer a driver (ชวนเพื่อนมาขับ).
  static const driverReferral = '/api/driver/referral';
  static const driverReferralApply = '/api/driver/referral/apply';

  // MARK: Driver loans (สินเชื่อไรเดอร์). The routes exist only while the
  // backend has LENDING_ENABLED; a 404 means lending is off.
  static const loans = '/api/driver/loans';
  static const loanOffer = '/api/driver/loans/offer';
  static const loanEligibility = '/api/driver/loans/eligibility';
  static const loanQuote = '/api/driver/loans/quote';
  static const loanTerms = '/api/driver/loans/terms';
  static const loanApplications = '/api/driver/loans/applications';
  static String loanApplicationCancel(String id) =>
      '/api/driver/loans/applications/$id/cancel';
  static String loanApplicationTerms(String id) =>
      '/api/driver/loans/applications/$id/terms';
  static String loan(String id) => '/api/driver/loans/$id';
  static String loanTermsOf(String id) => '/api/driver/loans/$id/terms';
  static String loanRepay(String id) => '/api/driver/loans/$id/repay';
  static String loanRevokeConsent(String id) =>
      '/api/driver/loans/$id/revoke-consent';

  /// App launch pop-ups (driver token): `{items:[…], server_time}`.
  static const driverPopupsActive = '/api/driver/popups/active';
  static const driverPayouts = '/api/driver/payouts';
  static const driverPayoutsMethod = '/api/driver/payouts/method';
  static const driverPayoutsSummary = '/api/driver/payouts/summary';
  static const driverSettleDebt = '/api/driver/settle-debt';

  /// MANUAL top-up slips and their review status (newest first).
  static const driverSettleDebtRequests = '/api/driver/settle-debt/requests';
  static String driverSettleDebtSlip(String intentId) =>
      '/api/driver/settle-debt/$intentId/slip';
  static const driverCodStatus = '/api/driver/cod-status';

  // MARK: Payment Intent (shared poll endpoint — SCRUM-35 §2.2)
  static String paymentIntent(String intentId) =>
      '/api/payment/intent/$intentId';
  static const driverEarnings = '/api/driver/earnings';
  static const driverEarningsTransactions = '/api/driver/earnings/transactions';
  static const driverEarningsTrips = '/api/driver/earnings/trips';
  static const driverTransactions = '/api/driver/transactions';

  // MARK: Quests & Tiers
  static const driverTier = '/api/driver/tier';
  static const driverQuests = '/api/driver/quests';
  static const driverQuestsClaim = '/api/driver/quests/:id/claim';

  // MARK: SOS
  static const sosTrigger = '/api/sos/trigger';
  static const sosResolve = '/api/sos/:id/resolve';

  // MARK: Discovery & Home
  static const driverDiscoveryHome = '/api/driver/discovery/home';

  // MARK: Food Delivery
  static const foodDriverOrdersAccept = '/api/food/driver/orders/:id/accept';
  static const foodDriverOrdersReject = '/api/food/driver/orders/:id/reject';
  static const foodDriverOrdersPickedUp =
      '/api/food/driver/orders/:id/picked-up';
  static const foodDriverOrdersDelivered =
      '/api/food/driver/orders/:id/delivered';
  // The customer can't be found: report it, then (after the office's wait)
  // close the order as not delivered.
  static const foodDriverOrdersNoShow = '/api/food/driver/orders/:id/no-show';
  static const foodDriverOrdersFailed = '/api/food/driver/orders/:id/failed';
  // Give an accepted order back before the pick-up (BE v1.6.32); /reject only
  // declines an offer.
  static const foodDriverOrdersCancel = '/api/food/driver/orders/:id/cancel';
  static const foodDriverOrdersActive = '/api/food/driver/orders/active';

  // MARK: Messenger (Package Delivery) — SCRUM-41, driver side
  static const messengerDriverActive = '/api/messenger/driver/orders/active';
  static const messengerDriverCompleted =
      '/api/messenger/driver/orders/completed';
  static const messengerDriverOffer = '/api/messenger/driver/orders/:id/offer';
  static const messengerDriverAccept =
      '/api/messenger/driver/orders/:id/accept';
  static const messengerDriverReject =
      '/api/messenger/driver/orders/:id/reject';
  static const messengerDriverArrived =
      '/api/messenger/driver/orders/:id/arrived';
  static const messengerDriverPickedUp =
      '/api/messenger/driver/orders/:id/picked-up';
  static const messengerDriverDelivered =
      '/api/messenger/driver/orders/:id/delivered';
  static const messengerDriverChat = '/api/messenger/driver/orders/:id/chat';

  // MARK: Driver → Customer review (SCRUM-70 — live)
  // The driver rates the customer after a completed job/order. Mirrors the
  // existing customer→driver review endpoints, one per vertical.
  static const driverRateRideJob = '/api/driver/jobs/:id/rate';
  static const driverReviewFoodOrder = '/api/food/driver/orders/:id/review';
  static const driverReviewMessengerOrder =
      '/api/messenger/driver/orders/:id/review';

  // MARK: Service area (SCRUM-99) — shared with the customer app. Query:
  // ?lat=&lng=&service=ride|messenger → { available, area_name, message }.
  static const serviceAreaCheck = '/api/service-area/check';

  // MARK: Notifications
  static const registerDevice = '/api/notifications/register-device';

  // Inbox (กล่องข้อความ): GET lists, DELETE clears the whole inbox.
  static const notifications = '/api/notifications';
  static const notificationsReadAll = '/api/notifications/read-all';
  static const notificationPrefs = '/api/notifications/prefs';
  static String notification(String id) => '/api/notifications/$id';
  static String notificationRead(String id) => '/api/notifications/$id/read';

  // MARK: In-app calling (WebRTC). Only the start differs per order kind;
  // everything after it is /api/calls/... for all three.
  static const rideCallStart = '/api/driver/jobs/:id/calls';
  static const foodCallStart = '/api/food/driver/orders/:id/calls';
  static const messengerCallStart = '/api/messenger/driver/orders/:id/calls';
  static const callSettings = '/api/calls/settings';
  static const call = '/api/calls/:id';
  static const callAccept = '/api/calls/:id/accept';
  static const callDecline = '/api/calls/:id/decline';
  static const callEnd = '/api/calls/:id/end';
  // iOS PushKit token, separate from the FCM token above.
  static const callVoipToken = '/api/calls/voip-token';

  // MARK: Vehicle Settings
  static const vehicleTypeToggle = '/api/driver/vehicle-types/:id/toggle';
}
