import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/utils/map_marker_providers.dart';
import 'package:massdrive/core/constants/map_constants.dart';
import 'package:massdrive/core/services/directions_service.dart';
import 'package:massdrive/core/services/socket_service.dart';
import 'package:massdrive/features/incoming_job/data/sources/food_delivery_api_service.dart';
import 'package:massdrive/features/incoming_job/presentation/controllers/incoming_job_controller.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/core/navigation/app_navigator.dart';
import 'package:massdrive/features/call/domain/call_kind.dart';
import 'package:massdrive/features/call/presentation/widgets/call_customer_button.dart';
import 'package:massdrive/features/chat/domain/entities/chat_vertical.dart';
import 'package:massdrive/features/chat/presentation/screens/chat_screen.dart';
import 'package:massdrive/core/utils/baht.dart';
import 'package:massdrive/features/home/presentation/screens/home_screen.dart';
import 'package:massdrive/features/incoming_job/domain/models/offer_headline.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/services/job_cancellation.dart';
import 'package:massdrive/core/services/push_notification_service.dart';
import 'package:massdrive/features/food_live/data/no_show_store.dart';
import 'package:massdrive/features/food_live/data/food_proof_photo.dart';
import 'package:massdrive/features/food_live/domain/food_finish.dart';
import 'package:massdrive/features/food_live/domain/food_proof_flow.dart';
import 'package:massdrive/features/food_live/domain/food_order.dart';
import 'package:massdrive/features/food_live/presentation/widgets/food_finish_widgets.dart';
import 'package:massdrive/features/job_live/domain/repositories/job_live_repository.dart';

/// Driver's active food delivery screen using REST API for state transitions.
///
/// Flow:
///   1. heading_to_restaurant → "ถึงร้านแล้ว" → arrive API
///   2. at_restaurant → "รับอาหารแล้ว" → POST /api/food/driver/orders/:id/picked-up
///   3. delivering → "ส่งอาหารสำเร็จ" → POST /api/food/driver/orders/:id/delivered
///
/// Two ways out besides: "คืนงานนี้" before the pick-up, and after it
/// "ติดต่อลูกค้าไม่ได้" → a wait → "ปิดงาน: ส่งไม่สำเร็จ" ([FoodFinish]).
///
/// The driver holds the order from the restaurant's accept on (BE v1.6.26):
/// while it is RESTAURANT_ACCEPTED / PREPARING the screen says
/// "ร้านกำลังเตรียมอาหาร", and the pick-up waits until the food is ready.

class FoodLiveScreen extends ConsumerStatefulWidget {
  const FoodLiveScreen({super.key, this.initialStatus});

  /// The order's backend status when known (resume, accept, assignment).
  final String? initialStatus;

  @override
  ConsumerState<FoodLiveScreen> createState() => _FoodLiveScreenState();
}

class _FoodLiveScreenState extends ConsumerState<FoodLiveScreen> {
  late FoodLiveState _currentState = foodLiveStateFor(widget.initialStatus);

  /// The restaurant is still cooking (RESTAURANT_ACCEPTED / PREPARING);
  /// cleared by the `order_ready` frame or a re-check before pick-up.
  late bool _preparing = isRestaurantPreparing(widget.initialStatus);
  StreamSubscription<dynamic>? _statusSub;
  bool _isLoading = false;

  final _finish = FoodFinish(
    getIt<FoodDeliveryApiService>(),
    getIt<JobLiveRepository>(),
  );
  final _noShows = const NoShowStore();

  /// The photo step of the two endings, with the photo kept between tries.
  late FoodProofFlow _deliveryProof = _proofFlow(
    ask: showDeliveryPhotoSheet,
    withoutLabel: 'ส่งโดยไม่มีรูป',
  );
  late FoodProofFlow _failedProof = _proofFlow(
    ask: showCloseAsFailedSheet,
    withoutLabel: 'ปิดงานโดยไม่มีรูป',
  );

  /// When the driver reported the customer missing, while they wait.
  DateTime? _noShowAt;

  /// Another order took this one's place on the screen: its status comes
  /// with the next [FoodLiveScreen.initialStatus].
  bool _switched = false;
  final DirectionsService _directionsService = DirectionsService();
  Set<Polyline> _polylines = {};

  // Open the sheet at exactly the height that fits its content (measured), then
  // let the driver collapse it. See _fitSheetToContent.
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  final GlobalKey _sheetContentKey = GlobalKey();
  double? _sheetContentHeight;
  double _sheetFitExtent = 0.5;
  // Set whenever the content height changes (entry, or a step with a longer
  // address / extra rows): the open sheet is re-fitted once it settles, so
  // the CTA never ends up below the visible part, under the nav bar.
  bool _refitPending = true;
  static const double _sheetMinExtent = 0.15;

  @override
  void initState() {
    super.initState();

    // Status frames for this order (order_ready, status_updated, …) keep the
    // "preparing" line current. Cancellations are the JobCancelListener's.
    _statusSub = ref.read(socketServiceProvider).messages.listen((msg) {
      final f = foodFrameOf(msg.type, msg.raw, msg.data);
      final id = ref.read(incomingJobControllerProvider).currentJob?.jobId;
      if (f == null || f.orderId != id || f.status == null || !mounted) return;
      if (isFoodOrderEndedFrame(f.type, f.status)) return;
      _applyStatus(f.status);
    });
    _restoreNoShow();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRoute();

      // A cancelled order is closed by the app-root JobCancelListener.
    });
  }

  String? get _orderId =>
      ref.read(incomingJobControllerProvider).currentJob?.jobId;

  @override
  void didUpdateWidget(covariant FoodLiveScreen old) {
    super.didUpdateWidget(old);
    // The same route opened again (a push, an assignment) with a fresh status.
    if (_switched || widget.initialStatus != old.initialStatus) {
      _switched = false;
      _applyStatus(widget.initialStatus);
    }
  }

  /// Moves the screen on to the order's backend [status], never back.
  void _applyStatus(String? status) {
    if (status == null || !mounted) return;
    final pickedUp = foodLiveStateFor(status) == FoodLiveState.delivering;
    final moved = pickedUp && _currentState != FoodLiveState.delivering;
    setState(() {
      _preparing = isRestaurantPreparing(status);
      if (moved) _currentState = FoodLiveState.delivering;
    });
    if (moved) _loadRoute();
  }

  /// The driver was put on another order while this screen was open.
  void _onOrderSwitched() {
    setState(() {
      _switched = true;
      _currentState = FoodLiveState.headingToRestaurant;
      _preparing = false;
      _noShowAt = null;
      _deliveryProof = _proofFlow(
        ask: showDeliveryPhotoSheet,
        withoutLabel: 'ส่งโดยไม่มีรูป',
      );
      _failedProof = _proofFlow(
        ask: showCloseAsFailedSheet,
        withoutLabel: 'ปิดงานโดยไม่มีรูป',
      );
    });
    _restoreNoShow();
    _loadRoute();
  }

  Future<void> _restoreNoShow() async {
    final id = _orderId;
    if (id == null) return;
    final at = await _noShows.read(id);
    if (at != null && mounted && _orderId == id) {
      setState(() => _noShowAt = at);
    }
  }

  /// Fetches the route polyline from Directions API based on current food state.
  /// Uses driver's current GPS location as origin.
  Future<void> _loadRoute() async {
    final currentJob = ref.read(incomingJobControllerProvider).currentJob;
    if (currentJob == null) return;

    final restaurantLatLng = LatLng(currentJob.pickupLat, currentJob.pickupLng);
    final customerLatLng = LatLng(currentJob.dropoffLat, currentJob.dropoffLng);

    LatLng origin;
    LatLng destination;

    if (_currentState == FoodLiveState.delivering) {
      // Route: restaurant → customer
      origin = restaurantLatLng;
      destination = customerLatLng;
    } else {
      // Route: driver location → restaurant
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );
        origin = LatLng(position.latitude, position.longitude);
      } catch (_) {
        origin = restaurantLatLng;
      }
      destination = restaurantLatLng;
    }

    final points = await _directionsService.getRoutePolyline(
      origin: origin,
      destination: destination,
    );

    if (!mounted) return;
    setState(() {
      _polylines = {
        if (points.isNotEmpty)
          Polyline(
            polylineId: const PolylineId('route'),
            points: points,
            color: AppColors.foundationOrange600,
            width: 5,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            jointType: JointType.round,
          ),
      };
    });
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _sheetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      incomingJobControllerProvider.select((s) => s.currentJob?.jobId),
      (previous, next) {
        if (previous != null && next != null) _onOrderSwitched();
      },
    );
    // Nav-bar inset read at screen level — the sheet builder's context reports 0.
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.semanticGrayNeutralFgWhite,
      body: Stack(
        children: [
          _buildMap(),
          _buildTopStatusBadge(),
          _buildRightFloatingButtons(),
          _buildBottomSheet(bottomInset),
        ],
      ),
    );
  }

  // =========================================================================
  // MAP
  // =========================================================================
  Widget _buildMap() {
    final currentJob = ref.watch(incomingJobControllerProvider).currentJob;

    final LatLng pickupLatLng = currentJob != null
        ? LatLng(currentJob.pickupLat, currentJob.pickupLng)
        : MapDefaults.center;

    final LatLng dropoffLatLng = currentJob != null
        ? LatLng(currentJob.dropoffLat, currentJob.dropoffLng)
        : MapDefaults.center;

    // Custom pins matching the customer app's style; fall back to hue markers
    // until the bitmaps finish rasterizing.
    final restaurantIcon =
        ref.watch(restaurantMarkerProvider).value ??
        BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange);
    final customerIcon =
        ref.watch(dropoffMarkerProvider).value ??
        BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed);

    Set<Marker> markers = {};
    LatLng target = pickupLatLng;

    if (_currentState == FoodLiveState.headingToRestaurant ||
        _currentState == FoodLiveState.atRestaurant) {
      target = pickupLatLng;
      markers.add(
        Marker(
          markerId: const MarkerId('restaurant'),
          position: pickupLatLng,
          icon: restaurantIcon,
        ),
      );
    } else {
      target = dropoffLatLng;
      markers.addAll({
        Marker(
          markerId: const MarkerId('restaurant'),
          position: pickupLatLng,
          icon: restaurantIcon,
        ),
        Marker(
          markerId: const MarkerId('customer'),
          position: dropoffLatLng,
          icon: customerIcon,
        ),
      });
    }

    return GoogleMap(
      initialCameraPosition: CameraPosition(target: target, zoom: 16),
      markers: markers,
      polylines: _polylines,
      zoomControlsEnabled: false,
      myLocationButtonEnabled: false,
      myLocationEnabled: true,
      compassEnabled: false,
    );
  }

  // =========================================================================
  // BOTTOM SHEET
  // =========================================================================
  Widget _buildBottomSheet(double bottomInset) {
    // Edge-to-edge sheet: the Android nav bar overlaps its rounded bottom.
    // The CTA clears the nav bar via bottom padding on Android; on iOS (no
    // nav bar) the padding stays tight. The clearance is baked into the
    // MEASURED content (the key sits on the padded box) so the fit height
    // reserves room for it too — the button always lands above the nav bar.
    final bool isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final double bottomPad = 24 + (isAndroid ? bottomInset : 0.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableH = constraints.maxHeight;
        // Extent that EXACTLY fits the measured content (incl. bottom padding).
        // Until the first measurement lands, open at a safe default. Clamp so a
        // very tall order still leaves the map visible and simply scrolls.
        final double fitExtent = (_sheetContentHeight != null && availableH > 0)
            ? (_sheetContentHeight! / availableH).clamp(0.2, 0.94)
            : 0.52;
        _sheetFitExtent = fitExtent;
        const double minExtent = _sheetMinExtent;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _fitSheetToContent(),
        );
        final snaps = <double>{minExtent, fitExtent}.toList()..sort();
        return DraggableScrollableSheet(
          controller: _sheetController,
          initialChildSize: fitExtent,
          minChildSize: minExtent,
          maxChildSize: fitExtent,
          snap: true,
          snapSizes: snaps,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: AppColors.semanticGrayNeutralFgMidOnBlack,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                controller: scrollController,
                child: Padding(
                  key: _sheetContentKey,
                  padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPad),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildDragIndicator(),
                      const SizedBox(height: 16),
                      _buildStatusTimeline(),
                      const SizedBox(height: 20),
                      _buildOrderInfo(),
                      const SizedBox(height: 20),
                      _buildOrderItemsList(),
                      const SizedBox(height: 20),
                      if (_noShowAt case final since?
                          when _currentState == FoodLiveState.delivering) ...[
                        _buildWaitingCard(since),
                        const SizedBox(height: 16),
                      ] else ...[
                        _buildContactRow(),
                        const SizedBox(height: 24),
                      ],
                      _buildActionButton(),
                      _buildWayOut(),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Measures the sheet content and, once its height is stable, snaps the
  /// sheet open to fit it exactly — the driver sees the whole layout on entry
  /// and can then drag it down to a compact peek.
  void _fitSheetToContent() {
    if (!mounted) return;
    final h = _sheetContentKey.currentContext?.size?.height;
    if (h == null) return;
    if (_sheetContentHeight == null || (h - _sheetContentHeight!).abs() > 0.5) {
      // Height not known/stable yet — record it and let the rebuild re-fit.
      _refitPending = true;
      setState(() => _sheetContentHeight = h);
      return;
    }
    if (_refitPending && _sheetController.isAttached) {
      _refitPending = false;
      // Leave a sheet the driver collapsed to the peek as it is.
      final collapsed = _sheetController.size <= _sheetMinExtent + 0.02;
      if (!collapsed &&
          (_sheetController.size - _sheetFitExtent).abs() > 0.005) {
        _sheetController.jumpTo(_sheetFitExtent);
      }
    }
  }

  Widget _buildTopStatusBadge() {
    String badgeText;
    Color badgeColor;

    switch (_currentState) {
      case FoodLiveState.headingToRestaurant:
        badgeText = '1. เดินทางไปร้าน';
        badgeColor = AppColors.foundationOrange600;
        break;
      case FoodLiveState.atRestaurant:
        badgeText = _preparing ? '2. รอร้านเตรียมอาหาร' : '2. ถึงร้านแล้ว';
        badgeColor = AppColors.foundationAmber400;
        break;
      case FoodLiveState.delivering:
        badgeText = '3. กำลังส่ง';
        badgeColor = AppColors.semanticSuccessBgHigh;
        break;
    }

    return Positioned(
      top: 70,
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: badgeColor.withOpacity(0.95),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.fastfood, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              badgeText,
              style: AppTypography.heading6.copyWith(
                color: AppColors.semanticGrayNeutralFgWhite,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightFloatingButtons() {
    return Positioned(
      right: 16,
      top: 160,
      child: Column(
        children: [
          _circleButton(Icons.shield_outlined),
        ],
      ),
    );
  }

  Widget _circleButton(IconData icon) {
    return Container(
      width: 52,
      height: 52,
      decoration: const BoxDecoration(
        color: AppColors.semanticGrayNeutralFgHigh,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: AppColors.semanticGrayNeutralFgWhite),
    );
  }

  Widget _buildDragIndicator() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.white24,
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  // =========================================================================
  // STATUS TIMELINE (inspired by customer app)
  // =========================================================================
  Widget _buildStatusTimeline() {
    final currentJob = ref.watch(incomingJobControllerProvider).currentJob;

    int activeStep = 0;
    if (_currentState == FoodLiveState.atRestaurant) activeStep = 1;
    if (_currentState == FoodLiveState.delivering) activeStep = 2;

    String headerText;
    Color headerColor;

    switch (_currentState) {
      case FoodLiveState.headingToRestaurant:
        headerText = '1. กำลังเดินทางไปร้านอาหาร';
        headerColor = AppColors.foundationOrange500;
        break;
      case FoodLiveState.atRestaurant:
        headerText = _preparing ? '2. รอร้านเตรียมอาหาร' : '2. รอรับอาหารที่ร้าน';
        headerColor = AppColors.foundationAmber400;
        break;
      case FoodLiveState.delivering:
        headerText = '3. กำลังไปส่งอาหาร';
        headerColor = AppColors.semanticSuccessBgHigh;
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          headerText,
          style: AppTypography.heading5.copyWith(color: headerColor),
        ),
        const SizedBox(height: 4),
        Text(
          currentJob?.serviceType ?? 'MassFood',
          style: AppTypography.body2.copyWith(color: Colors.white70),
        ),
        if (_preparing && _currentState != FoodLiveState.delivering) ...[
          const SizedBox(height: 8),
          const FoodPreparingNote(),
        ],
        const SizedBox(height: 12),
        // Timeline bar
        Row(
          children: [
            _timelineIcon(Icons.storefront, 0 <= activeStep),
            _timelineLine(isActive: 0 < activeStep, isAnimating: 0 == activeStep),
            _timelineIcon(Icons.shopping_basket, 1 <= activeStep),
            _timelineLine(isActive: 1 < activeStep, isAnimating: 1 == activeStep),
            _timelineIcon(Icons.moped, 2 <= activeStep),
            _timelineLine(isActive: false, isAnimating: 2 == activeStep),
            _timelineIcon(Icons.location_on, false),
          ],
        ),
      ],
    );
  }

  Widget _timelineIcon(IconData icon, bool isActive) {
    final color = isActive
        ? AppColors.foundationOrange600
        : AppColors.foundationGrayscale600;

    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(icon, size: 14, color: Colors.white),
    );
  }

  Widget _timelineLine({required bool isActive, bool isAnimating = false}) {
    return Expanded(
      child: Container(
        height: 3,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: isAnimating
              ? LinearProgressIndicator(
                  backgroundColor: AppColors.foundationGrayscale800,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.foundationOrange500,
                  ),
                )
              : Container(
                  color: isActive
                      ? AppColors.foundationOrange500
                      : AppColors.foundationGrayscale800,
                ),
        ),
      ),
    );
  }

  // =========================================================================
  // ORDER INFO
  // =========================================================================
  Widget _buildOrderInfo() {
    final currentJob = ref.watch(incomingJobControllerProvider).currentJob;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Restaurant / Customer name
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.foundationOrange100.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _currentState == FoodLiveState.delivering
                    ? Icons.person
                    : Icons.storefront,
                color: AppColors.foundationOrange500,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _currentState == FoodLiveState.delivering
                        ? (currentJob?.passengerName ?? 'Customer')
                        : (currentJob?.restaurantName ?? 'ร้านอาหาร'),
                    style: AppTypography.heading5.copyWith(
                      color: AppColors.semanticGrayNeutralFgWhite,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _currentState == FoodLiveState.delivering
                        ? (currentJob?.dropoffAddress ?? 'ที่อยู่ลูกค้า')
                        : (currentJob?.pickupAddress ?? 'ที่อยู่ร้าน'),
                    style: AppTypography.caption5.copyWith(
                      color: Colors.white54,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // What the driver earns (driver_net) when the backend sent it; else
        // the delivery fee, labelled as such.
        Text(
          offerHeadline(
            fare: currentJob?.netIncome ?? 0,
            driverNet: currentJob?.driverNet,
            delivery: true,
          ).label,
          style: AppTypography.caption4.copyWith(color: Colors.white70),
        ),
        Row(
          children: [
            Text(
              formatBaht(
                currentJob?.driverNet ?? currentJob?.netIncome ?? 0,
              ),
              style: AppTypography.heading3.copyWith(
                color: AppColors.semanticGrayNeutralFgWhite,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              currentJob?.paymentMethod ?? 'เงินสด',
              style: AppTypography.heading6.copyWith(
                color: AppColors.semanticGrayNeutralFgWhite,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // =========================================================================
  // ORDER ITEMS LIST
  // =========================================================================
  Widget _buildOrderItemsList() {
    final currentJob = ref.watch(incomingJobControllerProvider).currentJob;
    final items = currentJob?.orderItems ?? [];

    if (items.isEmpty) {
      if (currentJob?.itemSummary != null &&
          currentJob!.itemSummary.isNotEmpty) {
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              const Icon(Icons.receipt_long, color: AppColors.foundationOrange500, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ออเดอร์: ${currentJob.itemSummary}',
                  style: AppTypography.caption4.copyWith(
                    color: AppColors.foundationOrange500,
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long, color: AppColors.foundationOrange500, size: 18),
              const SizedBox(width: 8),
              Text(
                'รายการอาหาร (${items.length} รายการ)',
                style: AppTypography.caption4.copyWith(
                  color: AppColors.foundationOrange500,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...items.map((item) {
            final name = item['name'] ?? '';
            final qty = item['qty'] ?? 1;
            final note = item['note'] as String?;

            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: AppColors.foundationOrange600,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${qty}x',
                      style: AppTypography.support1.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: AppTypography.caption4.copyWith(
                            color: AppColors.semanticGrayNeutralFgWhite,
                          ),
                        ),
                        if (note != null && note.isNotEmpty)
                          Text(
                            note,
                            style: AppTypography.caption5.copyWith(
                              color: Colors.white38,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // =========================================================================
  // CONTACT ROW
  // =========================================================================
  Widget _buildContactRow() {
    final currentJob = ref.watch(incomingJobControllerProvider).currentJob;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _bottomAction(
          Icons.chat_bubble_outline,
          'แชท',
          onTap: currentJob == null ? null : _openChat,
        ),
        _callButton(
          (context, onCall) =>
              _bottomAction(Icons.phone_outlined, 'โทรฟรี', onTap: onCall),
        ),
        _bottomAction(Icons.help_outline, 'ช่วยเหลือ'),
        _bottomAction(Icons.more_horiz, 'อื่นๆ'),
      ],
    );
  }

  /// While waiting for a customer who isn't there: how long so far, with
  /// call and chat still at hand.
  Widget _buildWaitingCard(DateTime since) => FoodWaitingCard(
    since: since,
    actions: [
      _callButton(
        (context, onCall) => FoodRoundButton(
          icon: Icons.phone_outlined,
          label: 'โทรฟรี',
          onPressed: onCall,
        ),
      ),
      FoodRoundButton(
        icon: Icons.chat_bubble_outline,
        label: 'แชท',
        onPressed: _openChat,
      ),
    ],
  );

  void _openChat() {
    final job = ref.read(incomingJobControllerProvider).currentJob;
    if (job == null) return;
    AppNavigator.push(
      context,
      ChatScreen(
        jobId: job.jobId,
        passengerName: job.passengerName,
        vertical: ChatVertical.food,
      ),
    );
  }

  /// Calls the customer only — never the restaurant. Draws nothing while the
  /// order can't be called.
  Widget _callButton(
    Widget Function(BuildContext context, VoidCallback onCall) builder,
  ) {
    final job = ref.read(incomingJobControllerProvider).currentJob;
    if (job == null) return const SizedBox.shrink();
    return CallCustomerButton(
      kind: CallKind.food,
      jobId: job.jobId,
      status: _currentState == FoodLiveState.delivering
          ? 'DRIVER_PICKED_UP'
          : 'DRIVER_ASSIGNED',
      customerName: job.passengerName,
      builder: builder,
    );
  }

  Widget _bottomAction(IconData icon, String label, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          children: [
            Icon(icon, color: Colors.white70),
            const SizedBox(height: 6),
            Text(
              label,
              style: AppTypography.caption4.copyWith(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // ACTION BUTTON (uses REST API)
  // =========================================================================
  Widget _buildActionButton() {
    String buttonText;
    Color buttonColor;

    switch (_currentState) {
      case FoodLiveState.headingToRestaurant:
        buttonText = 'ถึงร้านแล้ว';
        buttonColor = AppColors.foundationOrange600;
        break;
      case FoodLiveState.atRestaurant:
        buttonText = 'รับอาหารแล้ว';
        buttonColor = AppColors.semanticSuccessBgHigh;
        break;
      case FoodLiveState.delivering:
        buttonText = 'ส่งอาหารสำเร็จ';
        buttonColor = AppColors.semanticSuccessBgHigh;
        break;
    }

    return GestureDetector(
      onTap: _isLoading ? null : _handleStateTransition,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          color: _isLoading ? buttonColor.withOpacity(0.5) : buttonColor,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: _isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                buttonText,
                style: AppTypography.heading5.copyWith(
                  color: AppColors.semanticGrayNeutralFgWhite,
                ),
              ),
      ),
    );
  }

  /// The way out of an order the driver can't deliver: give it back before
  /// the pick-up; after it, report the customer missing, then close.
  Widget _buildWayOut() {
    final (label, icon, onPressed) = switch (_currentState) {
      FoodLiveState.headingToRestaurant || FoodLiveState.atRestaurant => (
        'คืนงานนี้',
        Icons.assignment_return_outlined,
        _giveBack,
      ),
      FoodLiveState.delivering when _noShowAt == null => (
        'ติดต่อลูกค้าไม่ได้',
        Icons.person_off_outlined,
        _reportNoShow,
      ),
      FoodLiveState.delivering => (
        'ปิดงาน: ส่งไม่สำเร็จ',
        Icons.cancel_outlined,
        _closeAsFailed,
      ),
    };
    return FoodSecondaryButton(
      label: label,
      icon: icon,
      onPressed: _isLoading ? null : onPressed,
    );
  }

  FoodProofFlow _proofFlow({
    required Future<ProofChoice?> Function(BuildContext context, {bool kept})
    ask,
    required String withoutLabel,
  }) {
    // The order may end, or another take its place, behind a sheet or the
    // camera: then nothing more is sent for this one.
    final id = _orderId;
    bool here() => mounted && _orderId == id;
    return FoodProofFlow(
      ask: ({required kept}) async {
        if (!here()) return null;
        final choice = await ask(context, kept: kept);
        return here() ? choice : null;
      },
      take: () async {
        if (!here()) return null;
        try {
          final photo = await ref.read(foodProofCameraProvider)();
          return here() ? photo : null;
        } catch (_) {
          _say('เปิดกล้องไม่ได้ กรุณาอนุญาตการใช้กล้องในการตั้งค่า');
          return null;
        }
      },
      upload: (jpeg) => ref.read(foodProofUploadProvider)(jpeg),
      uploadFailed: ({required required}) async {
        if (!here()) return null;
        final next = await showPhotoFailedSheet(
          context,
          withoutLabel: required ? null : withoutLabel,
        );
        return here() ? next : null;
      },
    );
  }

  /// Shown over the map: at the bottom it would cover the buttons it is
  /// about. [leaving]: it is read on the next screen, in the usual place.
  void _say(String? message, {bool leaving = false}) {
    if (message == null || !mounted) return;
    final height = MediaQuery.sizeOf(context).height;
    final sheet = _sheetController.isAttached
        ? _sheetController.size
        : _sheetFitExtent;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: leaving ? null : SnackBarBehavior.floating,
          margin: leaving
              ? null
              : EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  // Room for the message itself above a very tall sheet.
                  (height * sheet + 12).clamp(0, height - 180),
                ),
        ),
      );
  }

  /// Sends one of [FoodFinish]'s calls for [orderId] and acts on what every
  /// call has in common. True when it went through; a null result means the
  /// driver backed out before anything was sent.
  Future<bool> _send(
    String orderId,
    Future<FoodStepResult?> Function() call, {
    bool ends = true,
  }) async {
    final cancellations = JobCancellations.instance;
    setState(() => _isLoading = true);
    if (ends) cancellations.markDriverEnding(orderId);
    final result = await call();
    if (ends && result?.step != FoodStep.done) {
      cancellations.clearDriverEnding(orderId);
    }
    if (result == null) {
      if (mounted) setState(() => _isLoading = false);
      return false;
    }
    if (result.step == FoodStep.done) {
      if (mounted) setState(() => _isLoading = false);
      return true;
    }
    if (result.step == FoodStep.closed) {
      // The app-root JobCancelListener closes the screen and says why.
      cancellations.report(
        JobCancelEvent(
          orderId,
          title: foodNotYoursTitle,
          message: result.message,
        ),
      );
    }
    if (!mounted) return false;
    setState(() {
      _isLoading = false;
      if (result.step == FoodStep.reportAgain) _noShowAt = null;
    });
    if (result.step == FoodStep.reportAgain) await _noShows.clear();
    if (result.step == FoodStep.closed || _orderId != orderId) return false;
    _applyStatus(result.status);
    _say(result.message);
    return false;
  }

  Future<void> _giveBack() async {
    final id = _orderId;
    if (id == null) return;
    final reason = await showGiveBackSheet(context);
    if (reason == null || !mounted || _orderId != id) return;
    if (!await _send(id, () => _finish.giveBack(id, reason))) return;
    _leave('คืนงานแล้ว ระบบกำลังหาไรเดอร์คนใหม่');
  }

  Future<void> _reportNoShow() async {
    final id = _orderId;
    if (id == null) return;
    final ok = await showNoShowSheet(context, callButton: _callButton);
    if (!ok || !mounted || _orderId != id) return;
    if (!await _send(id, () => _finish.reportNoShow(id), ends: false)) return;
    final now = DateTime.now();
    await _noShows.save(id, now);
    if (mounted && _orderId == id) setState(() => _noShowAt = now);
  }

  Future<void> _closeAsFailed() async {
    final id = _orderId;
    if (id == null) return;
    // The sheet that asks for the photo is also the "are you sure".
    final sent = await _send(
      id,
      () => _failedProof.run((key) => _finish.failed(id, proofPhoto: key)),
    );
    if (!sent) return;
    await _noShows.clear();
    if (!mounted) return;
    // As after a delivery (PaymentScreen): a fresh connection, back online.
    final socket = ref.read(socketServiceProvider);
    final online = ref.read(onlineStatusProvider.notifier);
    _leave('ปิดงานแล้ว (ส่งไม่สำเร็จ)');
    socket.disconnect();
    online.setStatus(true, force: true);
  }

  /// Off the order by the driver's own hand: back home, waiting for jobs.
  void _leave(String message) {
    if (!mounted) return;
    _say(message, leaving: true);
    ref.read(incomingJobControllerProvider.notifier).dismissModal();
    PushNotificationService.instance.cancelJobAlerts();
    context.go(AppRoutes.homeNamedPage);
  }

  Future<void> _deliver(String orderId) async {
    final sent = await _send(
      orderId,
      () => _deliveryProof.run(
        (key) => _finish.delivered(orderId, proofPhoto: key),
      ),
    );
    if (!sent) return;
    await _noShows.clear();
    if (mounted) context.push('/payment');
  }

  /// The main button: on to the order's next stage.
  Future<void> _handleStateTransition() async {
    final id = _orderId;
    if (id == null) return;
    switch (_currentState) {
      case FoodLiveState.headingToRestaurant:
        // No food API for the arrival: tell the socket and move on locally.
        ref
            .read(socketServiceProvider)
            .updateJobStatus(id, 'ARRIVED_AT_RESTAURANT');
        setState(() => _currentState = FoodLiveState.atRestaurant);
      case FoodLiveState.atRestaurant:
        // Still cooking: the backend refuses a pick-up before
        // READY_FOR_PICKUP. Ask again in case the ready frame was missed.
        if (_preparing) {
          setState(() => _isLoading = true);
          final preparing = await _stillPreparing(id);
          if (!mounted) return;
          setState(() => _isLoading = false);
          if (preparing) {
            _say('ร้านยังเตรียมอาหารไม่เสร็จ รอสักครู่');
            return;
          }
        }
        if (await _send(id, () => _finish.pickedUp(id), ends: false)) {
          _applyStatus('DRIVER_PICKED_UP');
        }
      case FoodLiveState.delivering:
        await _deliver(id);
    }
  }

  /// Re-reads the order; true while the restaurant is still cooking it.
  /// Unknown (offline) counts as ready, so the backend decides.
  Future<bool> _stillPreparing(String jobId) async {
    try {
      final held = activeFoodOrderFrom(
        await getIt<JobLiveRepository>().getActiveFoodOrder(),
        orderId: jobId,
      );
      if (held == null) return false;
      final preparing = isRestaurantPreparing(held.status);
      if (mounted) setState(() => _preparing = preparing);
      return preparing;
    } catch (_) {
      return false;
    }
  }
}

/// "ร้านกำลังเตรียมอาหาร" under the step header while the restaurant cooks.
class FoodPreparingNote extends StatelessWidget {
  const FoodPreparingNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.foundationAmber400.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.soup_kitchen_outlined,
            size: 16,
            color: AppColors.foundationAmber400,
          ),
          const SizedBox(width: 6),
          Text(
            'ร้านกำลังเตรียมอาหาร',
            style: AppTypography.caption4.copyWith(
              color: AppColors.foundationAmber400,
            ),
          ),
        ],
      ),
    );
  }
}
