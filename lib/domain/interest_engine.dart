import 'date_span.dart';
import 'fixed_point.dart';
import 'local_date.dart';
import 'models.dart';
import 'rational.dart';

/// Interest for a single period on a fixed principal. Pure Dart.
class InterestCalculator {
  InterestCalculator._();

  static final Rational _hundred = Rational.fromInt(100);

  /// Simple interest: principal × monthlyRate/100 × monthsFactor (exact).
  static Rational simple(Rational principal, Rational monthlyRatePercent, DateSpan span) =>
      principal * monthlyRatePercent / _hundred * span.monthsFactor;

  /// Compound interest on [principal] only, over [span].
  ///
  /// With n = completed compounding periods (by whole calendar months) and
  /// rem = remaining monthsFactor (months + days/30) after those periods,
  /// i = monthlyRate × periodMonths / 100:
  ///  * exemption ON : amount = P(1+i)^n × (1 + monthlyRate/100 × rem)
  ///  * exemption OFF: amount = P(1+i)^n × (1+i)^(rem/periodMonths)
  /// Returns amount − P.
  static Rational compound(
    Rational principal,
    Rational monthlyRatePercent,
    DateSpan span, {
    required CompoundFrequency frequency,
    required bool exemption,
  }) {
    if (principal.isZero || span.isZero) return Rational.zero;
    final f = frequency.months;
    final n = span.totalMonths ~/ f;
    final rem = span.monthsFactor - Rational.fromInt(n * f);
    final i = monthlyRatePercent * Rational.fromInt(f) / _hundred;
    final growth = (Rational.one + i).pow(n);
    final Rational partial;
    if (rem.isZero) {
      partial = Rational.one;
    } else if (exemption) {
      partial = Rational.one + monthlyRatePercent / _hundred * rem;
    } else {
      partial = FixedPoint.pow(Rational.one + i, rem / Rational.fromInt(f));
    }
    return principal * growth * partial - principal;
  }

  /// Interest on [principal] from [from] to [to] using [terms].
  /// Throws [ArgumentError] if [from] is after [to].
  static Rational forPeriod(Rational principal, InterestTerms terms, LocalDate from, LocalDate to) {
    final span = DateSpan.between(from, to);
    if (terms.type == InterestType.compound) {
      return compound(principal, terms.monthlyRatePercent, span,
          frequency: terms.frequency, exemption: terms.compoundExemption);
    }
    return simple(principal, terms.monthlyRatePercent, span);
  }
}

/// One line of the loan's audit ledger.
sealed class LedgerEntry {
  const LedgerEntry();
}

/// Interest accrued on a constant principal between two event dates.
class InterestPeriodEntry extends LedgerEntry {
  /// 1-based period number.
  final int index;
  final LocalDate from;
  final LocalDate to;
  final DateSpan span;
  final Rational principal;
  final Rational interest;

  /// True for the open period ending at "today"/settled date.
  final bool isCurrent;

  const InterestPeriodEntry({
    required this.index,
    required this.from,
    required this.to,
    required this.span,
    required this.principal,
    required this.interest,
    required this.isCurrent,
  });
}

/// Application of one payment.
class PaymentEntry extends LedgerEntry {
  final PaymentInput payment;

  /// Principal and pending interest just before the payment (after accrual).
  final Rational principalBefore;
  final Rational pendingBefore;
  final Rational toInterest;
  final Rational toPrincipal;

  /// Part of the payment that could not be applied (overpayment).
  final Rational excess;
  final Rational principalAfter;
  final Rational pendingAfter;

  const PaymentEntry({
    required this.payment,
    required this.principalBefore,
    required this.pendingBefore,
    required this.toInterest,
    required this.toPrincipal,
    required this.excess,
    required this.principalAfter,
    required this.pendingAfter,
  });

  bool get isOverpayment => excess > Rational.zero;

  /// Running balance after this payment (principal + pending interest).
  Rational get balanceAfter => principalAfter + pendingAfter;
}

/// Fully derived state of a loan as of a date. Never stored.
class LoanComputation {
  final LoanInput loan;
  final LocalDate asOf;
  final List<LedgerEntry> entries;
  final Rational principal;
  final Rational pendingInterest;

  /// Interest accrued in the current (open) period, not yet in pending.
  final Rational currentAccrued;

  /// Sum of all overpaid (unapplied) amounts.
  final Rational excessPaid;
  final Rational totalPaid;
  final Rational totalInterestCharged;

  const LoanComputation({
    required this.loan,
    required this.asOf,
    required this.entries,
    required this.principal,
    required this.pendingInterest,
    required this.currentAccrued,
    required this.excessPaid,
    required this.totalPaid,
    required this.totalInterestCharged,
  });

  Rational get originalPrincipal => Rational.fromInt(loan.originalPrincipalPaise);

  /// Pending interest + current-period accrued interest.
  Rational get totalInterestDue => pendingInterest + currentAccrued;

  /// principal + pendingInterest + current-period accrued − overpaid excess.
  Rational get totalPayable => principal + pendingInterest + currentAccrued - excessPaid;

  bool get hasOverpayment => excessPaid > Rational.zero;

  /// Elapsed time from start date to [asOf].
  DateSpan get elapsed => DateSpan.between(loan.startDate, asOf);

  Iterable<PaymentEntry> get paymentEntries => entries.whereType<PaymentEntry>();
  Iterable<InterestPeriodEntry> get periodEntries => entries.whereType<InterestPeriodEntry>();

  PaymentEntry? entryFor(Object paymentId) {
    for (final e in paymentEntries) {
      if (e.payment.id == paymentId) return e;
    }
    return null;
  }

  // Rounded (display / final) values in integer paise.
  int get principalRounded => loan.rounding.apply(principal);
  int get pendingInterestRounded => loan.rounding.apply(pendingInterest);
  int get currentAccruedRounded => loan.rounding.apply(currentAccrued);
  int get totalInterestDueRounded => loan.rounding.apply(totalInterestDue);
  int get totalPayableRounded => loan.rounding.apply(totalPayable);
}

/// Replays a loan's payments chronologically using the interest-first rule
/// (with optional per-payment overrides). Pure and deterministic.
class LoanEngine {
  LoanEngine._();

  /// Computes the loan state as of [today]. For settled loans accrual stops
  /// at the settled date.
  ///
  /// Payments are processed by date; payments on the same date keep the
  /// order they appear in [payments] (stable sort).
  ///
  /// Throws [ArgumentError] when a payment is dated before the start date,
  /// when the accrual end is before the last payment, or for non-positive
  /// amounts.
  static LoanComputation compute(LoanInput loan, List<PaymentInput> payments, {required LocalDate today}) {
    if (loan.originalPrincipalPaise <= 0) {
      throw ArgumentError('Principal must be greater than zero');
    }
    final end = (loan.status == LoanStatus.settled && loan.settledDate != null) ? loan.settledDate! : today;
    if (loan.startDate.isAfter(end)) {
      throw ArgumentError('Start date ${loan.startDate.toIso()} is after ${end.toIso()}');
    }

    final indexed = List<MapEntry<int, PaymentInput>>.generate(
        payments.length, (i) => MapEntry(i, payments[i]));
    indexed.sort((a, b) {
      final c = a.value.date.compareTo(b.value.date);
      return c != 0 ? c : a.key.compareTo(b.key);
    });

    final entries = <LedgerEntry>[];
    var principal = Rational.fromInt(loan.originalPrincipalPaise);
    var pending = Rational.zero;
    var excessTotal = Rational.zero;
    var paidTotal = Rational.zero;
    var interestTotal = Rational.zero;
    var periodStart = loan.startDate;
    var periodIndex = 0;

    for (final item in indexed) {
      final p = item.value;
      if (p.amountPaise <= 0) {
        throw ArgumentError('Payment amount must be greater than zero');
      }
      if (p.date.isBefore(loan.startDate)) {
        throw ArgumentError('Payment dated ${p.date.toIso()} is before the loan start ${loan.startDate.toIso()}');
      }
      if (p.date.isAfter(end)) {
        throw ArgumentError('Payment dated ${p.date.toIso()} is after ${end.toIso()}');
      }

      // 1. Accrue simple/compound interest on the CURRENT principal.
      if (p.date.isAfter(periodStart)) {
        final interest = InterestCalculator.forPeriod(principal, loan.terms, periodStart, p.date);
        periodIndex++;
        entries.add(InterestPeriodEntry(
          index: periodIndex,
          from: periodStart,
          to: p.date,
          span: DateSpan.between(periodStart, p.date),
          principal: principal,
          interest: interest,
          isCurrent: false,
        ));
        pending += interest;
        interestTotal += interest;
        periodStart = p.date;
      }

      // 2. Allocate the payment.
      final amount = Rational.fromInt(p.amountPaise);
      final principalBefore = principal;
      final pendingBefore = pending;
      var toInterest = Rational.zero;
      var toPrincipal = Rational.zero;
      var excess = Rational.zero;

      switch (p.rule) {
        case AllocationRule.interestFirst:
          toInterest = Rational.min(amount, pending);
          final leftover = amount - toInterest;
          toPrincipal = Rational.min(leftover, principal);
          excess = leftover - toPrincipal;
        case AllocationRule.principalOnly:
          toPrincipal = Rational.min(amount, principal);
          excess = amount - toPrincipal;
        case AllocationRule.interestOnly:
          toInterest = Rational.min(amount, pending);
          excess = amount - toInterest;
      }

      pending -= toInterest;
      principal -= toPrincipal;
      excessTotal += excess;
      paidTotal += amount;

      entries.add(PaymentEntry(
        payment: p,
        principalBefore: principalBefore,
        pendingBefore: pendingBefore,
        toInterest: toInterest,
        toPrincipal: toPrincipal,
        excess: excess,
        principalAfter: principal,
        pendingAfter: pending,
      ));
    }

    // 4. Current (open) period to today / settled date.
    final currentInterest = InterestCalculator.forPeriod(principal, loan.terms, periodStart, end);
    periodIndex++;
    entries.add(InterestPeriodEntry(
      index: periodIndex,
      from: periodStart,
      to: end,
      span: DateSpan.between(periodStart, end),
      principal: principal,
      interest: currentInterest,
      isCurrent: true,
    ));
    interestTotal += currentInterest;

    return LoanComputation(
      loan: loan,
      asOf: end,
      entries: List.unmodifiable(entries),
      principal: principal,
      pendingInterest: pending,
      currentAccrued: currentInterest,
      excessPaid: excessTotal,
      totalPaid: paidTotal,
      totalInterestCharged: interestTotal,
    );
  }

  /// Live preview of how a new (or edited) payment would be allocated.
  /// [existing] must not contain the payment being previewed (pass the list
  /// without it when editing). Same-date payments already in [existing] are
  /// applied before the new one.
  static PaymentEntry previewPayment(
    LoanInput loan,
    List<PaymentInput> existing,
    PaymentInput candidate, {
    required LocalDate today,
  }) {
    final result = compute(loan, [...existing, candidate], today: today);
    return result.entryFor(candidate.id)!;
  }
}
