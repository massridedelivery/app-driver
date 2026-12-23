import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:massdrive/common/widgets/appbar/base_appbar.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_routes.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';
import 'package:massdrive/core/utils/baht.dart';
import 'package:massdrive/core/utils/map_marker_providers.dart';
import 'package:massdrive/features/advance_booking/domain/advance_errors.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/advance_booking/domain/advance_time.dart';
import 'package:massdrive/features/advance_booking/presentation/widgets/advance_contact_bar.dart';
import 'package:massdrive/features/advance_booking/presentation/widgets/advance_ride_card.dart';
import 'package:massdrive/features/advance_booking/presentation/widgets/advance_tone.dart';

/// What the driver chose on [AdvanceRideDetailScreen]; the jobs screen does
/// it (the dialogs, the call, the toasts stay in one place).
enum AdvanceDetailAction { claim, release, start }

/// One ride booked ahead on a full page, map on top and the buttons fixed at
/// the bottom.
/// - [held] false, design 3D "ตรวจงานก่อนรับ": a board ride before the
///   claim, with what taking it commits the driver to.
/// - [held] true, design 4.1E: a ride the driver holds, with where it stands
///   (claimed, free release, "กำลังไป", wait at pickup), "คืนงาน" and
///   "กำลังไป".
///
/// Pops with the [AdvanceDetailAction] chosen, or null.
class AdvanceRideDetailScreen extends StatefulWidget {
  const AdvanceRideDetailScreen({
    super.key,
    required this.ride,
    required this.held,
    this.showMap = true,
  });

  final AdvanceRide ride;
  final bool held;

  /// Tests leave the platform map out.
  final bool showMap;

  /// Opens it over [context]; the driver's choice, or null.
  static Future<AdvanceDetailAction?> open(
    BuildContext context,
    AdvanceRide ride, {
    required bool held,
  }) => Navigator.of(context).push<AdvanceDetailAction>(
    MaterialPageRoute(
      builder: (_) => AdvanceRideDetailScreen(ride: ride, held: held),
    ),
  );

  @override
  State<AdvanceRideDetailScreen> createState() =>
      _AdvanceRideDetailScreenState();
}

class _AdvanceRideDetailScreenState extends State<AdvanceRideDetailScreen> {
  DateTime _now = DateTime.now();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _pop(AdvanceDetailAction a) => Navigator.of(context).pop(a);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ride = widget.ride;
    final hasRoute =
        ride.pickupLat != 0 &&
        ride.pickupLng != 0 &&
        ride.dropoffLat != 0 &&
        ride.dropoffLng != 0;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: CommonAppBar(
        titleText: widget.held ? 'รายละเอียดงาน' : 'ตรวจงานก่อนรับ',
        showLeftIcon: true,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          if (widget.showMap && hasRoute) _RouteMap(ride: ride),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AdvanceRideCard(
              ride: ride,
              now: _now,
              dimCashBlocked: false,
              footer: widget.held
                  ? _HeldTerms(ride: ride, now: _now)
                  : _ClaimTerms(ride: ride, now: _now),
            ),
          ),
          if (widget.held && ride.contactOpensAt != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AdvanceContactBar(ride: ride, now: _now),
            ),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        children: widget.held ? _heldButtons(ride) : _claimButtons(ride),
      ),
    );
  }

  List<Widget> _claimButtons(AdvanceRide ride) => [
    Expanded(
      child: FilledButton(
        key: const ValueKey('advance-detail-claim'),
        onPressed: ride.conflict || ride.cashBlocked
            ? null
            : () => _pop(AdvanceDetailAction.claim),
        style: advanceFilled(context, AppColors.foundationOrange700),
        child: Text(
          ride.conflict
              ? 'เวลาชนกับงานที่รับไว้'
              : ride.cashBlocked
              ? cashJobsBlockedText
              : 'รับงานนี้',
        ),
      ),
    ),
  ];

  List<Widget> _heldButtons(AdvanceRide ride) {
    final rules = ride.rules;
    final window = startWindowAt(rules, _now);
    return [
      Expanded(
        flex: 2,
        child: OutlinedButton(
          key: const ValueKey('advance-detail-release'),
          onPressed: () => _pop(AdvanceDetailAction.release),
          child: const Text('คืนงาน', maxLines: 1, softWrap: false),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 3,
        child: FilledButton(
          key: const ValueKey('advance-detail-start'),
          onPressed: window == StartWindow.notYet
              ? null
              : () => _pop(AdvanceDetailAction.start),
          style: advanceFilled(context, AppColors.foundationGreen700),
          child: Text(startButtonLabel(rules, _now), maxLines: 1),
        ),
      ),
    ];
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(top: BorderSide(color: p.border)),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: SizedBox(height: 48, child: Row(children: children)),
    );
  }
}

/// Before the claim (3D): "ถ้ารับงานนี้" — giving it back, "กำลังไป", the
/// wait at pickup.
class _ClaimTerms extends StatelessWidget {
  const _ClaimTerms({required this.ride, required this.now});

  final AdvanceRide ride;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final rules = ride.rules;
    final late = claimLateNote(rules, now);
    final from = rules?.setOffFrom;
    final by = rules?.setOffBy;
    final fee = rules?.lateReleaseFee ?? 0;
    return _TermsBox(
      title: 'ถ้ารับงานนี้',
      rows: [
        if (late != null)
          _Term(
            key: const ValueKey('claim-late-note'),
            text: late,
            tone: AdvanceTone.warn(context),
          )
        else if (rules?.freeReleaseUntil != null)
          _Term(
            text:
                'คืนฟรีได้ถึง ${formatBangkokDateTime(rules!.freeReleaseUntil!)}'
                '${fee > 0 ? ' หลังจากนั้นค่าปรับ ${formatBaht(fee)}' : ''}',
            tone: AdvanceTone.ok(context),
          ),
        if (from != null && by != null)
          _Term(
            text:
                'กด "กำลังไป" ระหว่าง ${formatBangkokDayTime(from, now)}'
                '–${formatBangkokTime(by)} ไม่อย่างนั้นงานจะถูกส่งต่อ'
                '${fee > 0 ? 'และมีค่าปรับ ${formatBaht(fee)}' : ''}',
          ),
        if ((rules?.waitMinutes ?? 0) > 0)
          _Term(text: 'รอผู้โดยสารที่จุดรับได้ ${rules!.waitMinutes} นาที'),
        const _Term(text: 'งานอื่นที่เวลาชนกับงานนี้จะรับไม่ได้'),
        if (ride.cashBlocked) const _TopUpLink(),
      ],
    );
  }
}

/// A held ride (4.1E): claimed, free release, "กำลังไป", the wait.
class _HeldTerms extends StatelessWidget {
  const _HeldTerms({required this.ride, required this.now});

  final AdvanceRide ride;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rules = ride.rules;
    final window = startWindowAt(rules, now);
    final free = releaseTermsAt(rules, now).free;
    return _TermsBox(
      rows: [
        if (ride.reservedAt != null)
          _Step(
            label: 'รับแล้ว',
            text: '✓ ${formatBangkokDayTime(ride.reservedAt!, now)}',
            tone: AdvanceTone.ok(context),
          ),
        if (rules != null)
          _Step(
            label: 'คืนงาน',
            text: releaseLine(rules, now, held: true),
            tone: free ? AdvanceTone.ok(context) : AdvanceTone.warn(context),
          ),
        _Step(
          label: 'กำลังไป',
          text: startHint(rules, now),
          tone: switch (window) {
            StartWindow.open => AdvanceTone.ok(context),
            StartWindow.late => AdvanceTone.bad(context),
            StartWindow.notYet => p.textPrimary,
          },
          bold: window != StartWindow.notYet,
        ),
        if ((rules?.waitMinutes ?? 0) > 0)
          _Step(
            label: 'รอลูกค้า',
            text:
                '${rules!.waitMinutes} นาที นับจาก '
                '${formatBangkokTime(ride.scheduledAt)}',
          ),
        if (ride.cashBlocked) ...[
          _Term(
            text:
                'เติมเงินก่อนกด "กำลังไป" ถ้ายอดยังไม่ถึงเกณฑ์ตอนถึงเวลา '
                'งานจะถูกส่งต่อให้คนอื่น (ไม่มีค่าปรับ)',
            tone: AdvanceTone.warn(context),
          ),
          const _TopUpLink(),
        ],
      ],
    );
  }
}

class _TermsBox extends StatelessWidget {
  const _TermsBox({this.title, required this.rows});

  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: AppTypography.caption3.copyWith(
                color: p.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
          ],
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            rows[i],
          ],
        ],
      ),
    );
  }
}

/// A bulleted line of "ถ้ารับงานนี้".
class _Term extends StatelessWidget {
  const _Term({super.key, required this.text, this.tone});

  final String text;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final color = tone ?? context.palette.textPrimary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 7, right: 8),
          child: Icon(Icons.circle, size: 6, color: color),
        ),
        Expanded(
          child: Text(
            text,
            style: AppTypography.caption4.copyWith(color: color, height: 1.4),
          ),
        ),
      ],
    );
  }
}

/// A labelled step of a held ride.
class _Step extends StatelessWidget {
  const _Step({
    required this.label,
    required this.text,
    this.tone,
    this.bold = false,
  });

  final String label;
  final String text;
  final Color? tone;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 68,
          child: Text(
            label,
            style: AppTypography.caption4.copyWith(color: p.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: AppTypography.caption4.copyWith(
              color: tone ?? p.textPrimary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _TopUpLink extends StatelessWidget {
  const _TopUpLink();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: TextButton.icon(
      onPressed: () => context.push(AppRoutes.creditWalletNamedPage),
      icon: const Icon(Icons.add_card_rounded, size: 18),
      label: const Text('เติมเงิน'),
      style: TextButton.styleFrom(foregroundColor: AdvanceTone.warn(context)),
    ),
  );
}

/// Pickup and drop-off pins, framed; a picture, not a map to pan.
class _RouteMap extends ConsumerWidget {
  const _RouteMap({required this.ride});

  final AdvanceRide ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pickup = LatLng(ride.pickupLat, ride.pickupLng);
    final dropoff = LatLng(ride.dropoffLat, ride.dropoffLng);
    final bounds = LatLngBounds(
      southwest: LatLng(
        math.min(pickup.latitude, dropoff.latitude),
        math.min(pickup.longitude, dropoff.longitude),
      ),
      northeast: LatLng(
        math.max(pickup.latitude, dropoff.latitude),
        math.max(pickup.longitude, dropoff.longitude),
      ),
    );
    return SizedBox(
      height: 200,
      child: GoogleMap(
        initialCameraPosition: CameraPosition(target: pickup, zoom: 12),
        liteModeEnabled: true,
        myLocationEnabled: false,
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
        scrollGesturesEnabled: false,
        zoomGesturesEnabled: false,
        rotateGesturesEnabled: false,
        tiltGesturesEnabled: false,
        markers: {
          Marker(
            markerId: const MarkerId('pickup'),
            position: pickup,
            icon:
                ref.watch(pickupMarkerProvider).value ??
                BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueGreen,
                ),
          ),
          Marker(
            markerId: const MarkerId('dropoff'),
            position: dropoff,
            icon:
                ref.watch(dropoffMarkerProvider).value ??
                BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          ),
        },
        onMapCreated: (c) {
          // The map lays out before it can frame two points.
          Future<void>.delayed(const Duration(milliseconds: 300), () {
            c
                .moveCamera(CameraUpdate.newLatLngBounds(bounds, 48))
                .catchError((_) {});
          });
        },
      ),
    );
  }
}
