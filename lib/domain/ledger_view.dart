import 'entities.dart';
import 'interest_engine.dart';
import 'local_date.dart';
import 'models.dart';

/// Raw persisted data loaded from the database.
class LedgerData {
  final List<Person> persons;
  final List<Loan> loans;

  /// Payments per loan id, ordered by id (entry order).
  final Map<int, List<Payment>> paymentsByLoan;

  const LedgerData({required this.persons, required this.loans, required this.paymentsByLoan});

  static const empty = LedgerData(persons: [], loans: [], paymentsByLoan: {});

  List<Payment> paymentsOf(int loanId) => paymentsByLoan[loanId] ?? const [];
}

/// Computed view of one loan.
class LoanView {
  final Loan loan;
  final Person person;
  final List<Payment> payments;
  final LoanComputation computation;

  const LoanView({required this.loan, required this.person, required this.payments, required this.computation});

  bool get isLend => loan.direction == LoanDirection.lend;
  bool get isSettled => loan.isSettled;

  // Rounded (final/display) values in paise, using the loan's own rounding.
  int get originalPrincipalPaise => loan.originalPrincipalPaise;
  int get principalPaise => computation.principalRounded;
  int get pendingInterestPaise => computation.pendingInterestRounded;
  int get currentAccruedPaise => computation.currentAccruedRounded;
  int get totalInterestPaise => computation.totalInterestDueRounded;
  int get totalPayablePaise => computation.totalPayableRounded;
  int get refundDuePaise => computation.hasOverpayment ? loan.rounding.apply(computation.excessPaid) : 0;
}

/// Aggregates for one side (lend or borrow) of a set of loans.
class SideTotals {
  final int count;
  final int principalPaise;
  final int interestPaise;
  final int totalPaise;

  const SideTotals({this.count = 0, this.principalPaise = 0, this.interestPaise = 0, this.totalPaise = 0});

  SideTotals add(LoanView v) => SideTotals(
        count: count + 1,
        principalPaise: principalPaise + v.principalPaise,
        interestPaise: interestPaise + v.totalInterestPaise,
        totalPaise: totalPaise + v.totalPayablePaise,
      );
}

/// Person-level summary over ACTIVE loans.
class PersonSummary {
  final Person person;
  final List<LoanView> loans; // all loans, active first
  final SideTotals lend;
  final SideTotals borrow;

  const PersonSummary({required this.person, required this.loans, required this.lend, required this.borrow});

  /// Positive: the person owes you. Negative: you owe the person.
  int get netPaise => lend.totalPaise - borrow.totalPaise;
  int get activePrincipalPaise => lend.principalPaise + borrow.principalPaise;
  int get activeInterestPaise => lend.interestPaise + borrow.interestPaise;
  int get activeCount => lend.count + borrow.count;
}

/// Everything the UI needs, computed from [LedgerData] as of [today].
///
/// Aggregates are sums of each loan's rounded final values (integer paise),
/// so totals always equal the sum of the amounts shown on loan cards.
/// Settled loans are excluded from totals.
class LedgerView {
  final LocalDate today;
  final List<Person> persons;
  final List<LoanView> loans;
  final Map<int, LoanView> loanById;
  final Map<int, Person> personById;
  final Map<int, PersonSummary> personSummaries;
  final SideTotals lend;
  final SideTotals borrow;

  /// Loans whose stored data could not be computed (should not happen; kept
  /// so a single bad record never crashes the app).
  final Map<int, String> errors;

  const LedgerView._({
    required this.today,
    required this.persons,
    required this.loans,
    required this.loanById,
    required this.personById,
    required this.personSummaries,
    required this.lend,
    required this.borrow,
    required this.errors,
  });

  int get netPaise => lend.totalPaise - borrow.totalPaise;

  factory LedgerView.build(LedgerData data, LocalDate today) {
    final personById = {for (final p in data.persons) p.id: p};
    final loans = <LoanView>[];
    final errors = <int, String>{};
    for (final loan in data.loans) {
      final person = personById[loan.personId];
      if (person == null) {
        errors[loan.id] = 'Missing person ${loan.personId}';
        continue;
      }
      final payments = data.paymentsOf(loan.id);
      // Never compute "as of" a date before the last recorded event (e.g. if
      // the device clock was moved back).
      var asOf = today;
      if (loan.startDate.isAfter(asOf)) asOf = loan.startDate;
      for (final p in payments) {
        if (p.date.isAfter(asOf)) asOf = p.date;
      }
      try {
        final c = LoanEngine.compute(loan.toInput(), [for (final p in payments) p.toInput()], today: asOf);
        loans.add(LoanView(loan: loan, person: person, payments: payments, computation: c));
      } on ArgumentError catch (e) {
        errors[loan.id] = e.message.toString();
      }
    }
    // Active first, then newest start date first.
    loans.sort((a, b) {
      if (a.isSettled != b.isSettled) return a.isSettled ? 1 : -1;
      final c = b.loan.startDate.compareTo(a.loan.startDate);
      return c != 0 ? c : b.loan.id.compareTo(a.loan.id);
    });

    var lend = const SideTotals();
    var borrow = const SideTotals();
    final perPerson = <int, List<LoanView>>{};
    for (final v in loans) {
      perPerson.putIfAbsent(v.person.id, () => []).add(v);
      if (v.isSettled) continue;
      if (v.isLend) {
        lend = lend.add(v);
      } else {
        borrow = borrow.add(v);
      }
    }

    final summaries = <int, PersonSummary>{};
    for (final p in data.persons) {
      final list = perPerson[p.id] ?? const <LoanView>[];
      var l = const SideTotals();
      var b = const SideTotals();
      for (final v in list) {
        if (v.isSettled) continue;
        if (v.isLend) {
          l = l.add(v);
        } else {
          b = b.add(v);
        }
      }
      summaries[p.id] = PersonSummary(person: p, loans: list, lend: l, borrow: b);
    }

    final persons = [...data.persons]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return LedgerView._(
      today: today,
      persons: persons,
      loans: loans,
      loanById: {for (final v in loans) v.loan.id: v},
      personById: personById,
      personSummaries: summaries,
      lend: lend,
      borrow: borrow,
      errors: errors,
    );
  }
}
