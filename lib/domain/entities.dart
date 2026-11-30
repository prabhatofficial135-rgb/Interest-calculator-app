import 'local_date.dart';
import 'models.dart';
import 'rational.dart';

/// Persisted domain entities (pure Dart). Derived values are never part of
/// these classes; see `LedgerView` / `LoanEngine` for computed state.

class Person {
  final int id;
  final String name;
  final String phone;
  final String notes;

  const Person({required this.id, required this.name, this.phone = '', this.notes = ''});
}

class Loan {
  final int id;
  final int personId;
  final LoanDirection direction;
  final int originalPrincipalPaise;
  final LocalDate startDate;
  final InterestTerms terms;
  final Rounding rounding;
  final LoanStatus status;
  final LocalDate? settledDate;
  final String notes;
  final int createdAt;

  const Loan({
    required this.id,
    required this.personId,
    required this.direction,
    required this.originalPrincipalPaise,
    required this.startDate,
    required this.terms,
    this.rounding = Rounding.none,
    this.status = LoanStatus.active,
    this.settledDate,
    this.notes = '',
    this.createdAt = 0,
  });

  bool get isSettled => status == LoanStatus.settled;

  LoanInput toInput() => LoanInput(
        originalPrincipalPaise: originalPrincipalPaise,
        startDate: startDate,
        terms: terms,
        rounding: rounding,
        status: status,
        settledDate: settledDate,
      );
}

class Payment {
  final int id;
  final int loanId;
  final LocalDate date;
  final int amountPaise;
  final AllocationRule rule;
  final String note;
  final int createdAt;

  const Payment({
    required this.id,
    required this.loanId,
    required this.date,
    required this.amountPaise,
    this.rule = AllocationRule.interestFirst,
    this.note = '',
    this.createdAt = 0,
  });

  PaymentInput toInput() =>
      PaymentInput(id: id, date: date, amountPaise: amountPaise, rule: rule, note: note);
}

/// One append-only audit record.
class LogEntry {
  final int id;
  final DateTime timestamp;
  final int personId;
  final int? loanId;
  final int? paymentId;
  final LoanDirection? direction;
  final TransactionType type;
  final int? amountPaise;
  final int? principalBeforePaise;
  final int? pendingBeforePaise;
  final int? principalAfterPaise;
  final int? pendingAfterPaise;
  final String note;

  const LogEntry({
    required this.id,
    required this.timestamp,
    required this.personId,
    required this.type,
    this.loanId,
    this.paymentId,
    this.direction,
    this.amountPaise,
    this.principalBeforePaise,
    this.pendingBeforePaise,
    this.principalAfterPaise,
    this.pendingAfterPaise,
    this.note = '',
  });
}

/// User input for creating/editing a loan.
class LoanDraft {
  final int personId;
  final LoanDirection direction;
  final int originalPrincipalPaise;
  final LocalDate startDate;
  final Rational rate;
  final RateMode rateMode;
  final InterestType interestType;
  final CompoundFrequency compoundFrequency;
  final bool compoundExemption;
  final Rounding rounding;
  final String notes;

  const LoanDraft({
    required this.personId,
    required this.direction,
    required this.originalPrincipalPaise,
    required this.startDate,
    required this.rate,
    this.rateMode = RateMode.monthlyRupees,
    this.interestType = InterestType.simple,
    this.compoundFrequency = CompoundFrequency.yearly,
    this.compoundExemption = false,
    this.rounding = Rounding.none,
    this.notes = '',
  });

  InterestTerms get terms => InterestTerms(
        rate: rate,
        rateMode: rateMode,
        type: interestType,
        frequency: compoundFrequency,
        compoundExemption: compoundExemption,
      );

  factory LoanDraft.fromLoan(Loan l) => LoanDraft(
        personId: l.personId,
        direction: l.direction,
        originalPrincipalPaise: l.originalPrincipalPaise,
        startDate: l.startDate,
        rate: l.terms.rate,
        rateMode: l.terms.rateMode,
        interestType: l.terms.type,
        compoundFrequency: l.terms.frequency,
        compoundExemption: l.terms.compoundExemption,
        rounding: l.rounding,
        notes: l.notes,
      );
}

/// User input for creating/editing a payment.
class PaymentDraft {
  final LocalDate date;
  final int amountPaise;
  final AllocationRule rule;
  final String note;

  const PaymentDraft({
    required this.date,
    required this.amountPaise,
    this.rule = AllocationRule.interestFirst,
    this.note = '',
  });
}
