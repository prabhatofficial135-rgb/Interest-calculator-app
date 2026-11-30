import 'package:byaj_book/domain/entities.dart';
import 'package:byaj_book/domain/ledger_view.dart';
import 'package:byaj_book/domain/local_date.dart';
import 'package:byaj_book/domain/models.dart';
import 'package:byaj_book/domain/rational.dart';
import 'package:flutter_test/flutter_test.dart';

LocalDate d(String iso) => LocalDate.parse(iso);
const int rupee = 100;

Loan loan(int id, int personId, LoanDirection dir,
        {int principalRs = 500000,
        String start = '2017-01-01',
        LoanStatus status = LoanStatus.active,
        String? settled,
        Rounding rounding = Rounding.none}) =>
    Loan(
      id: id,
      personId: personId,
      direction: dir,
      originalPrincipalPaise: principalRs * rupee,
      startDate: d(start),
      terms: InterestTerms(rate: Rational.fromInt(2)),
      status: status,
      settledDate: settled == null ? null : d(settled),
      rounding: rounding,
    );

void main() {
  final persons = [
    const Person(id: 1, name: 'Ramesh'),
    const Person(id: 2, name: 'amit'),
  ];

  test('person and global totals over active loans (Test A + borrow)', () {
    final data = LedgerData(
      persons: persons,
      loans: [
        loan(10, 1, LoanDirection.lend),
        loan(11, 1, LoanDirection.borrow, principalRs: 100000, start: '2018-01-01'),
        loan(12, 2, LoanDirection.lend, principalRs: 100000, status: LoanStatus.settled, settled: '2018-01-01'),
      ],
      paymentsByLoan: {
        10: [Payment(id: 1, loanId: 10, date: d('2018-01-01'), amountPaise: 20000 * rupee)],
      },
    );
    final v = LedgerView.build(data, d('2019-01-01'));
    expect(v.errors, isEmpty);

    final ramesh = v.personSummaries[1]!;
    expect(ramesh.lend.count, 1);
    expect(ramesh.lend.principalPaise, 500000 * rupee);
    expect(ramesh.lend.interestPaise, 220000 * rupee);
    expect(ramesh.lend.totalPaise, 720000 * rupee);
    expect(ramesh.borrow.count, 1);
    expect(ramesh.borrow.principalPaise, 100000 * rupee);
    expect(ramesh.borrow.interestPaise, 24000 * rupee);
    expect(ramesh.borrow.totalPaise, 124000 * rupee);
    expect(ramesh.netPaise, (720000 - 124000) * rupee);

    // Settled loan is listed but excluded from totals.
    final amit = v.personSummaries[2]!;
    expect(amit.loans.length, 1);
    expect(amit.activeCount, 0);
    expect(amit.netPaise, 0);

    expect(v.lend.totalPaise, 720000 * rupee);
    expect(v.borrow.totalPaise, 124000 * rupee);
    expect(v.netPaise, 596000 * rupee);

    // Active first; persons sorted case-insensitively.
    expect(v.loans.last.loan.id, 12);
    expect(v.persons.map((p) => p.name).toList(), ['amit', 'Ramesh']);
  });

  test('aggregates are sums of per-loan rounded values', () {
    // Each loan: ₹1,00,000 for 31/30 month -> interest ₹2,066.67, rounded to ₹2,067.
    final data = LedgerData(
      persons: persons,
      loans: [
        loan(1, 1, LoanDirection.lend, principalRs: 100000, start: '2023-01-31', rounding: Rounding.rupee),
        loan(2, 1, LoanDirection.lend, principalRs: 100000, start: '2023-01-31', rounding: Rounding.rupee),
      ],
      paymentsByLoan: const {},
    );
    final v = LedgerView.build(data, d('2023-03-01'));
    expect(v.loanById[1]!.totalInterestPaise, 206700);
    expect(v.personSummaries[1]!.lend.interestPaise, 413400);
    expect(v.lend.totalPaise, 2 * 10206700);
  });

  test('never computes before the last recorded event (clock moved back)', () {
    final data = LedgerData(
      persons: persons,
      loans: [loan(1, 1, LoanDirection.lend)],
      paymentsByLoan: {
        1: [Payment(id: 1, loanId: 1, date: d('2018-01-01'), amountPaise: 20000 * rupee)],
      },
    );
    final v = LedgerView.build(data, d('2017-06-01'));
    expect(v.errors, isEmpty);
    expect(v.loanById[1]!.computation.asOf, d('2018-01-01'));
    expect(v.loanById[1]!.totalPayablePaise, 600000 * rupee);
  });
}
