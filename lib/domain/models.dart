import 'local_date.dart';
import 'rational.dart';

/// Domain enums and value types. Pure Dart. Each enum has a stable `code`
/// used for persistence (database, JSON backup) so renaming a Dart identifier
/// never breaks stored data.

enum LoanDirection {
  lend('LEND'),
  borrow('BORROW');

  const LoanDirection(this.code);
  final String code;
  static LoanDirection fromCode(String c) => values.firstWhere((e) => e.code == c);
}

enum LoanStatus {
  active('ACTIVE'),
  settled('SETTLED');

  const LoanStatus(this.code);
  final String code;
  static LoanStatus fromCode(String c) => values.firstWhere((e) => e.code == c);
}

enum InterestType {
  simple('SIMPLE'),
  compound('COMPOUND');

  const InterestType(this.code);
  final String code;
  static InterestType fromCode(String c) => values.firstWhere((e) => e.code == c);
}

enum CompoundFrequency {
  yearly('YEARLY', 12),
  halfYearly('HALF_YEARLY', 6),
  quarterly('QUARTERLY', 3),
  monthly('MONTHLY', 1);

  const CompoundFrequency(this.code, this.months);
  final String code;

  /// Length of one compounding period in months.
  final int months;
  static CompoundFrequency fromCode(String c) => values.firstWhere((e) => e.code == c);
}

/// How the entered rate is interpreted.
enum RateMode {
  /// ₹ per ₹100 per month ("2 rupees" = 2% per month). Default.
  monthlyRupees('MONTHLY_RUPEES'),

  /// Annual percentage; converted to monthly as annual / 12.
  annualPercent('ANNUAL_PERCENT');

  const RateMode(this.code);
  final String code;
  static RateMode fromCode(String c) => values.firstWhere((e) => e.code == c);
}

/// Rounding applied ONLY to displayed and final values.
enum Rounding {
  /// Nearest paisa (display only).
  none('NONE', 1),

  /// Nearest ₹1.
  rupee('RUPEE_1', 100),

  /// Nearest ₹10.
  tenRupees('RUPEE_10', 1000);

  const Rounding(this.code, this.stepPaise);
  final String code;
  final int stepPaise;
  static Rounding fromCode(String c) => values.firstWhere((e) => e.code == c);

  /// Rounds an exact paise amount to an integer number of paise that is a
  /// multiple of this rounding step (halves away from zero).
  int apply(Rational paise) => paise.roundToMultiple(BigInt.from(stepPaise)).toInt();
}

enum AllocationRule {
  /// Default: pending interest first, remainder to principal.
  interestFirst('INTEREST_FIRST'),
  principalOnly('PRINCIPAL_ONLY'),
  interestOnly('INTEREST_ONLY');

  const AllocationRule(this.code);
  final String code;
  static AllocationRule fromCode(String c) => values.firstWhere((e) => e.code == c);
}

enum TransactionType {
  loanCreated('LOAN_CREATED'),
  paymentAdded('PAYMENT_ADDED'),
  paymentEdited('PAYMENT_EDITED'),
  paymentDeleted('PAYMENT_DELETED'),
  loanEdited('LOAN_EDITED'),
  loanSettled('LOAN_SETTLED'),
  loanReopened('LOAN_REOPENED'),
  loanDeleted('LOAN_DELETED');

  const TransactionType(this.code);
  final String code;
  static TransactionType fromCode(String c) => values.firstWhere((e) => e.code == c);
}

/// Interest settings of a loan.
class InterestTerms {
  /// Rate as entered by the user (₹ per 100 per month, or annual %).
  final Rational rate;
  final RateMode rateMode;
  final InterestType type;
  final CompoundFrequency frequency;

  /// When true, completed compounding periods compound and the remaining
  /// partial period uses simple interest. When false, the partial period is
  /// compounded pro rata: (1 + i)^(remainingMonths / periodMonths).
  final bool compoundExemption;

  const InterestTerms({
    required this.rate,
    this.rateMode = RateMode.monthlyRupees,
    this.type = InterestType.simple,
    this.frequency = CompoundFrequency.yearly,
    this.compoundExemption = false,
  });

  /// Monthly rate in percent (₹ per 100 per month).
  Rational get monthlyRatePercent =>
      rateMode == RateMode.monthlyRupees ? rate : rate / Rational.fromInt(12);
}

/// Engine input for one payment.
class PaymentInput {
  /// Opaque identifier (database id) used to find the payment's ledger entry.
  final Object id;
  final LocalDate date;

  /// Amount in integer paise (> 0).
  final int amountPaise;
  final AllocationRule rule;
  final String note;

  const PaymentInput({
    required this.id,
    required this.date,
    required this.amountPaise,
    this.rule = AllocationRule.interestFirst,
    this.note = '',
  });
}

/// Engine input for one loan.
class LoanInput {
  /// Original principal in integer paise (> 0).
  final int originalPrincipalPaise;
  final LocalDate startDate;
  final InterestTerms terms;
  final Rounding rounding;
  final LoanStatus status;
  final LocalDate? settledDate;

  const LoanInput({
    required this.originalPrincipalPaise,
    required this.startDate,
    required this.terms,
    this.rounding = Rounding.none,
    this.status = LoanStatus.active,
    this.settledDate,
  });
}
