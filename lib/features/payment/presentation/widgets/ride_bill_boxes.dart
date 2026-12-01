import 'package:flutter/material.dart';
import 'package:massdrive/core/constants/app_colors.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';
import 'package:massdrive/core/utils/baht.dart';
import 'package:massdrive/features/incoming_job/domain/models/driver_earnings.dart';
import 'package:massdrive/features/incoming_job/domain/models/incoming_job_model.dart';
import 'package:massdrive/features/payment/domain/extra_charge.dart';

/// The collect screen's bill for a ride (design 11A): two boxes.
/// - "ลูกค้าจ่าย": every part of the amount to collect, summing to [total]
///   (the server's amount_due).
/// - "รายได้ของคุณ": what the ride pays the driver. The fare (without an
///   advance booking fee) and waiting, less the commission at their rate;
///   the fee's driver share; the toll and other costs passed through in full
///   ("ได้เต็ม"); summing to the server's driver_net. Only with [earnings].
///
/// The fare is split from the advance booking fee for display only; every
/// total is the server's.
class RideBillBoxes extends StatelessWidget {
  const RideBillBoxes({
    super.key,
    required this.job,
    required this.total,
    this.earnings,
  });

  final IncomingJobModel job;

  /// What the customer pays (amount_due).
  final double total;
  final DriverEarnings? earnings;

  static double _money(double v) => (v * 100).roundToDouble() / 100;

  @override
  Widget build(BuildContext context) {
    final fee = job.advanceBookingFee > 0 ? job.advanceBookingFee : 0.0;
    final fare = _money(job.netIncome - fee);
    final other = extraChargeLabel(ExtraCharge.other, note: job.otherFeeNote);
    final e = earnings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Box(
          key: const ValueKey('bill-customer'),
          title: 'ลูกค้าจ่าย',
          rows: [
            _Row('ค่าโดยสาร', formatBaht(fare)),
            if (fee > 0) _Row('ค่าจองล่วงหน้า', formatBaht(fee)),
            if (job.tollFee > 0) _Row('ค่าทางด่วน', formatBaht(job.tollFee)),
            if (job.otherFee > 0) _Row(other, formatBaht(job.otherFee)),
            if (job.waitingFee > 0) _Row('ค่ารอ', formatBaht(job.waitingFee)),
            if (job.priorCancelFee > 0)
              _Row(
                'ค่ายกเลิกครั้งก่อนของลูกค้า (เก็บแทนบริษัท)',
                formatBaht(job.priorCancelFee),
              ),
            if (job.discount > 0)
              _Row(
                'ส่วนลด (บริษัทออกให้)',
                '−${formatBaht(job.discount)}',
                tone: _Tone.plus,
              ),
          ],
          footer: _Row('รวมเก็บ', formatBaht(total), bold: true),
        ),
        if (e != null) ...[
          const SizedBox(height: 12),
          _Box(
            key: const ValueKey('bill-earnings'),
            title: 'รายได้ของคุณ',
            rows: [
              _Row(
                job.waitingFee > 0 ? 'ค่าโดยสาร + ค่ารอ' : 'ค่าโดยสาร',
                formatBaht(_money(fare + job.waitingFee)),
              ),
              if ((e.rateCommission ?? 0) > 0)
                _Row(
                  switch (commissionPercent(e.commissionRate)) {
                    final pct? => 'หักค่าคอม $pct',
                    null => 'หักค่าคอม',
                  },
                  '−${formatBaht(e.rateCommission!)}',
                  tone: _Tone.minus,
                  quiet: true,
                ),
              if (e.hasAdvanceFee)
                _Row(
                  'ค่าจองล่วงหน้า (ส่วนของคุณ)',
                  '+${formatBaht(e.advanceFeeShare)}',
                  tone: _Tone.plus,
                ),
              if (job.tollFee > 0)
                _Row(
                  'ค่าทางด่วน',
                  '+${formatBaht(job.tollFee)}',
                  tone: _Tone.plus,
                  full: true,
                ),
              if (job.otherFee > 0)
                _Row(
                  other,
                  '+${formatBaht(job.otherFee)}',
                  tone: _Tone.plus,
                  full: true,
                ),
            ],
            footer: _Row(
              'รายได้สุทธิ',
              formatBaht(e.driverNet),
              bold: true,
              tone: _Tone.net,
            ),
          ),
        ],
      ],
    );
  }
}

enum _Tone { plain, plus, minus, net }

class _Row {
  const _Row(
    this.label,
    this.value, {
    this.tone = _Tone.plain,
    this.bold = false,
    this.quiet = false,
    this.full = false,
  });

  final String label;
  final String value;
  final _Tone tone;
  final bool bold;

  /// A deduction's label, in the secondary colour.
  final bool quiet;

  /// Passed through to the driver uncommissioned: a "ได้เต็ม" tag.
  final bool full;
}

class _Box extends StatelessWidget {
  const _Box({
    super.key,
    required this.title,
    required this.rows,
    required this.footer,
  });

  final String title;
  final List<_Row> rows;
  final _Row footer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: AppTypography.caption4.copyWith(
              color: p.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final r in rows) ...[
            _line(context, r),
            const SizedBox(height: 8),
          ],
          Divider(height: 8, color: p.border),
          const SizedBox(height: 4),
          _line(context, footer),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, _Row r) {
    final p = context.palette;
    final valueColor = switch (r.tone) {
      _Tone.plain => p.textPrimary,
      _Tone.plus => AppColors.semanticSupportMintBgHigh,
      _Tone.minus => AppColors.semanticErrorFgHigh,
      _Tone.net => AppColors.semanticSupportMintBgHigh,
    };
    final base = r.bold ? AppTypography.heading6 : AppTypography.body2;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              Text(
                r.label,
                style: base.copyWith(
                  color: r.quiet ? p.textSecondary : p.textPrimary,
                ),
              ),
              if (r.full)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.semanticSupportMintBgHigh.withValues(
                      alpha: 0.15,
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'ได้เต็ม',
                    style: AppTypography.caption5.copyWith(
                      color: AppColors.semanticSupportMintBgHigh,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          r.value,
          style: (r.tone == _Tone.net ? AppTypography.heading5 : base).copyWith(
            color: valueColor,
            fontWeight: r.bold ? FontWeight.w700 : null,
          ),
        ),
      ],
    );
  }
}
