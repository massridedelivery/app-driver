import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:massdrive/common/widgets/earnings/job_earnings_card.dart';
import 'package:massdrive/common/widgets/indicator/mass_loading_m.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/constants/endpoints.dart';
import 'package:massdrive/core/theme/app_palette.dart';
import 'package:massdrive/core/utils/baht.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/history/domain/models/cancelled_trip.dart';

/// One page of cancelled / released rides.
typedef CancelledTripsLoader =
    Future<List<CancelledTrip>> Function(int page, int limit);

/// `GET /api/driver/earnings/trips?status=cancelled&page=&limit=`.
Future<List<CancelledTrip>> loadCancelledTrips(int page, int limit) async {
  final res = await getIt<Dio>().get(
    Endpoints.driverEarningsTrips,
    queryParameters: {'status': 'cancelled', 'page': page, 'limit': limit},
  );
  return CancelledTrip.listFrom(res.data);
}

/// The "ยกเลิก" tab of a trip history: newest first under a day header,
/// read a page at a time as the driver scrolls.
class CancelledTripsList extends StatefulWidget {
  const CancelledTripsList({super.key, this.load = loadCancelledTrips});

  final CancelledTripsLoader load;

  @override
  State<CancelledTripsList> createState() => _CancelledTripsListState();
}

class _CancelledTripsListState extends State<CancelledTripsList> {
  static const _limit = 20;

  final _scroll = ScrollController();
  final _trips = <CancelledTrip>[];
  var _page = 0;
  var _hasMore = true;
  var _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
        _more();
      }
    });
    _more();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final next = await widget.load(_page + 1, _limit);
      if (!mounted) return;
      setState(() {
        _page++;
        _trips.addAll(next.where((t) => !_trips.any((o) => o.id == t.id)));
        _hasMore = next.length >= _limit;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _trips.clear();
      _page = 0;
      _hasMore = true;
    });
    await _more();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_trips.isEmpty) {
      if (_loading) return const Center(child: MassLoadingM(size: 72));
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Icon(
              _error == null
                  ? Icons.event_busy_rounded
                  : Icons.wifi_off_rounded,
              size: 64,
              color: p.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              _error == null
                  ? 'ยังไม่มีงานที่ถูกยกเลิก'
                  : 'โหลดรายการไม่สำเร็จ',
              textAlign: TextAlign.center,
              style: AppTypography.caption3.copyWith(color: p.textSecondary),
            ),
            if (_error != null)
              Center(
                child: TextButton(
                  onPressed: _refresh,
                  child: const Text('ลองใหม่'),
                ),
              ),
          ],
        ),
      );
    }

    final rows = <Widget>[];
    DateTime? day;
    for (final t in _trips) {
      final at = t.cancelledAt?.toLocal();
      if (at != null) {
        final d = DateTime(at.year, at.month, at.day);
        if (d != day) {
          day = d;
          rows.add(EarningsDayHeader(date: d));
        }
      }
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CancelledTripCard(trip: t),
        ),
      );
    }
    if (_loading) {
      rows.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          16 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: rows,
      ),
    );
  }
}

/// A cancelled or released ride: who cancelled and when, the route, and
/// only the money that moved (none of the fare breakdown).
class CancelledTripCard extends StatelessWidget {
  const CancelledTripCard({super.key, required this.trip});

  final CancelledTrip trip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final at = trip.cancelledAt?.toLocal();
    final reason = trip.releaseReason;
    final route = [
      trip.pickupAddress,
      trip.dropoffAddress,
    ].whereType<String>().join(' → ');
    final money = <Widget>[
      if (trip.feeToDriver > 0)
        _MoneyLine(
          label: 'ได้รับค่าชดเชย',
          amount: '+${formatBaht(trip.feeToDriver)}',
          color: AppColors.foundationGreen600,
        ),
      if (trip.feePending > 0)
        _MoneyLine(
          label: 'รอรับค่าชดเชย (จ่ายเมื่อลูกค้าชำระ)',
          amount: formatBaht(trip.feePending),
          color: p.textSecondary,
        ),
      // Sent negative already: shown as a deduction once, never re-negated.
      if (trip.lateReleaseFee != 0)
        _MoneyLine(
          label: 'ค่าปรับคืนงานล่าช้า',
          amount: formatSignedBaht(trip.lateReleaseFee),
          color: trip.lateReleaseFee < 0
              ? AppColors.semanticErrorFgHigh
              : AppColors.foundationGreen600,
        ),
    ];

    return Container(
      key: ValueKey('cancelled-trip-${trip.id}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  trip.released ? 'คืนงาน' : 'ยกเลิก',
                  style: AppTypography.caption5.copyWith(
                    color: p.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  trip.title,
                  style: AppTypography.caption2.copyWith(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (at != null)
                Text(
                  DateFormat('HH:mm').format(at),
                  style: AppTypography.caption4.copyWith(
                    color: p.textSecondary,
                  ),
                ),
            ],
          ),
          if (trip.isScheduled) ...[
            const SizedBox(height: 4),
            Text(
              trip.scheduledAt == null
                  ? 'งานจองล่วงหน้า'
                  : 'งานจองล่วงหน้า · นัดรับ '
                        '${DateFormat('d MMM HH:mm', 'th').format(trip.scheduledAt!.toLocal())}',
              style: AppTypography.caption5.copyWith(color: p.textSecondary),
            ),
          ],
          if (route.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              route,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption4.copyWith(color: p.textSecondary),
            ),
          ],
          if (reason != null) ...[
            const SizedBox(height: 4),
            Text(
              reason,
              style: AppTypography.caption4.copyWith(color: p.textSecondary),
            ),
          ],
          if (money.isNotEmpty) ...[
            const SizedBox(height: 8),
            Divider(height: 1, color: p.border),
            const SizedBox(height: 8),
            ...money,
          ],
        ],
      ),
    );
  }
}

class _MoneyLine extends StatelessWidget {
  const _MoneyLine({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.caption4.copyWith(
              color: context.palette.textPrimary,
            ),
          ),
        ),
        Text(
          amount,
          style: AppTypography.caption3.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
