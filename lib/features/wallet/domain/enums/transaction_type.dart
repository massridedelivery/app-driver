/// Row label for [TransactionType.cancellationFeeCollected].
const cancellationFeeCollectedLabel = 'ค่ายกเลิกที่เก็บแทนบริษัท';

/// Row label for [TransactionType.driverReferralBonus].
const driverReferralBonusLabel = 'โบนัสชวนเพื่อนมาขับ';

/// Represents the nature of the financial movement in the wallet.
enum TransactionType {
  /// Earnings added after completing a trip or delivery.
  farePayment,

  /// Platform fee subtracted (usually paired with a fare payment).
  commissionDeduction,

  /// Funds added via bank transfer slip or payment gateway.
  topup,

  /// Funds transferred out to the driver's bank account.
  withdrawal,

  /// Incentive rewards (e.g., Quest completion).
  bonus,

  /// `DRIVER_REFERRAL_BONUS`: paid when a referred driver finished the
  /// required jobs in time (to the referrer, and the referee's own bonus).
  driverReferralBonus,

  /// Manual correction (e.g., compensation).
  adjustment,

  /// `marketing_expense`: the platform-funded promo on a job. It records the
  /// part of the fare the company paid instead of the customer — already in
  /// the fare and the job's driver_net, so it is not extra income.
  promoDiscount,

  /// `CANCELLATION_FEE_COLLECTED` (BE PR #15): a customer's earlier cancel
  /// fee the driver took in cash on a later job. Negative — cash held for the
  /// company, owed back like the cash-fare debt. Never on QR jobs.
  cancellationFeeCollected,

  /// `ADVANCE_CANCEL_PENALTY` (BE v1.6.26): the late-release fee of a ride
  /// booked ahead (negative), or the office waiving it (positive).
  advanceCancelPenalty,

  /// `CANCELLATION_COMPENSATION`: the driver's share of a customer's
  /// late-cancel or no-show fee, paid once it is collected.
  cancellationCompensation,

  /// `LOAN_DISBURSEMENT`: a loan paid into the wallet.
  loanDisbursement,

  /// `LOAN_REPAYMENT`: an instalment (negative), or interest given back in
  /// the cooling-off window (positive).
  loanRepayment;

  /// Parses a raw API string (e.g. "FARE_PAYMENT") into a [TransactionType].
  /// Returns [TransactionType.adjustment] as a safe fallback for unknown values.
  static TransactionType fromString(String? value) {
    switch (value?.toUpperCase()) {
      case 'FARE_PAYMENT':
        return TransactionType.farePayment;
      case 'COMMISSION_DEDUCTION':
        return TransactionType.commissionDeduction;
      case 'TOPUP':
        return TransactionType.topup;
      case 'WITHDRAWAL':
        return TransactionType.withdrawal;
      case 'BONUS':
        return TransactionType.bonus;
      case 'DRIVER_REFERRAL_BONUS':
        return TransactionType.driverReferralBonus;
      case 'MARKETING_EXPENSE':
        return TransactionType.promoDiscount;
      case 'CANCELLATION_FEE_COLLECTED':
        return TransactionType.cancellationFeeCollected;
      case 'ADVANCE_CANCEL_PENALTY':
        return TransactionType.advanceCancelPenalty;
      case 'CANCELLATION_COMPENSATION':
        return TransactionType.cancellationCompensation;
      case 'LOAN_DISBURSEMENT':
        return TransactionType.loanDisbursement;
      case 'LOAN_REPAYMENT':
        return TransactionType.loanRepayment;
      case 'ADJUSTMENT':
      default:
        return TransactionType.adjustment;
    }
  }

  /// Converts back to the API string representation.
  String toApiString() {
    switch (this) {
      case TransactionType.farePayment:
        return 'FARE_PAYMENT';
      case TransactionType.commissionDeduction:
        return 'COMMISSION_DEDUCTION';
      case TransactionType.topup:
        return 'TOPUP';
      case TransactionType.withdrawal:
        return 'WITHDRAWAL';
      case TransactionType.bonus:
        return 'BONUS';
      case TransactionType.driverReferralBonus:
        return 'DRIVER_REFERRAL_BONUS';
      case TransactionType.adjustment:
        return 'ADJUSTMENT';
      case TransactionType.promoDiscount:
        return 'MARKETING_EXPENSE';
      case TransactionType.cancellationFeeCollected:
        return 'CANCELLATION_FEE_COLLECTED';
      case TransactionType.advanceCancelPenalty:
        return 'ADVANCE_CANCEL_PENALTY';
      case TransactionType.cancellationCompensation:
        return 'CANCELLATION_COMPENSATION';
      case TransactionType.loanDisbursement:
        return 'LOAN_DISBURSEMENT';
      case TransactionType.loanRepayment:
        return 'LOAN_REPAYMENT';
    }
  }

  /// Whether this transaction type adds funds to the wallet.
  bool get isCredit {
    switch (this) {
      case TransactionType.farePayment:
      case TransactionType.topup:
      case TransactionType.bonus:
      case TransactionType.driverReferralBonus:
      case TransactionType.adjustment:
      case TransactionType.promoDiscount:
      case TransactionType.cancellationCompensation:
      case TransactionType.loanDisbursement:
        return true;
      case TransactionType.commissionDeduction:
      case TransactionType.withdrawal:
      case TransactionType.cancellationFeeCollected:
      case TransactionType.advanceCancelPenalty:
      case TransactionType.loanRepayment:
        return false;
    }
  }

  /// Whether this transaction type deducts funds from the wallet.
  bool get isDebit => !isCredit;
}

/// The Thai row label for the wallet rows the backend began listing in
/// v1.6.26 ([apiType] as sent, [amount] signed as the balance moved); null
/// for any other type. Their `description` is English ("Late release fee
/// #JOB-…"), so the label replaces it.
String? walletRowLabel(String? apiType, num amount) =>
    switch (apiType?.toUpperCase()) {
      'ADVANCE_CANCEL_PENALTY' =>
        amount > 0 ? 'คืนค่าปรับคืนงานจองล่วงหน้า' : 'ค่าปรับคืนงานจองล่วงหน้า',
      'CANCELLATION_COMPENSATION' => 'ค่าชดเชยลูกค้ายกเลิก',
      'LOAN_DISBURSEMENT' => 'รับเงินสินเชื่อ',
      'LOAN_REPAYMENT' => amount > 0 ? 'คืนดอกเบี้ยสินเชื่อ' : 'ชำระสินเชื่อ',
      _ => null,
    };
