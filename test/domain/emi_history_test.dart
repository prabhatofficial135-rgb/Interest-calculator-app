import 'package:byaj_book/domain/emi.dart';
import 'package:byaj_book/domain/entities.dart';
import 'package:byaj_book/domain/history_filter.dart';
import 'package:byaj_book/domain/local_date.dart';
import 'package:byaj_book/domain/models.dart';
import 'package:byaj_book/domain/rational.dart';
import 'package:flutter_test/flutter_test.dart';

LogEntry log(int id, {
  required DateTime at,
  int personId = 1,
  LoanDirection? direction = LoanDirection.lend,
  TransactionType type = TransactionType.paymentAdded,
  int? amountPaise,
}) =>
    LogEntry(
      id: id,
      timestamp: at,
      personId: personId,
      loanId: 1,
      direction: direction,
      type: type,
      amountPaise: amountPaise,
    );

void main() {
  group('EMI', () {
    test('₹1,00,000 at 1%/month for 12 months = ₹8,884.88 (exact, rounded only for display)', () {
      final r = calculateEmi(
        principal: Rational.fromInt(10000000),
        monthlyRatePercent: Rational.one,
        months: 12,
      );
      expect(Rounding.none.apply(r.emi), 888488);
      expect(Rounding.none.apply(r.totalPayment), 10661855);
      expect(Rounding.none.apply(r.totalInterest), 661855);
      // Exact identity: total = EMI × n, interest = total − principal.
      expect(r.totalPayment, r.emi * Rational.fromInt(12));
      expect(r.totalInterest, r.totalPayment - Rational.fromInt(10000000));
    });

    test('₹5,00,000 at 2%/month for 24 months', () {
      final r = calculateEmi(principal: Rational.fromInt(50000000), monthlyRatePercent: Rational.fromInt(2), months: 24);
      expect(Rounding.none.apply(r.emi), 2643555);
      expect(Rounding.none.apply(r.totalInterest), 13445317);
    });

    test('zero rate splits principal evenly; invalid input rejected', () {
      final r = calculateEmi(principal: Rational.fromInt(120000), monthlyRatePercent: Rational.zero, months: 12);
      expect(r.emi, Rational.fromInt(10000));
      expect(r.totalInterest, Rational.zero);
      expect(() => calculateEmi(principal: Rational.one, monthlyRatePercent: Rational.one, months: 0),
          throwsArgumentError);
    });
  });

  group('HistoryFilter', () {
    final logs = [
      log(1, at: DateTime(2018, 3, 5, 10), amountPaise: 2000000),
      log(2, at: DateTime(2018, 2, 1, 9), personId: 2, direction: LoanDirection.borrow, type: TransactionType.loanCreated, amountPaise: 15000050),
      log(3, at: DateTime(2018, 1, 1, 8), type: TransactionType.loanSettled),
    ];
    String nameOf(int id) => id == 1 ? 'Ramesh Kumar' : 'सुरेश';

    List<int> ids(HistoryFilter f) => f.apply(logs, nameOf).map((e) => e.id).toList();

    test('empty filter keeps everything in order', () {
      expect(const HistoryFilter().isEmpty, isTrue);
      expect(ids(const HistoryFilter()), [1, 2, 3]);
    });

    test('person, direction and type filters', () {
      expect(ids(const HistoryFilter(personId: 2)), [2]);
      expect(ids(const HistoryFilter(direction: LoanDirection.lend)), [1, 3]);
      expect(ids(const HistoryFilter(type: TransactionType.loanSettled)), [3]);
    });

    test('date range is inclusive', () {
      expect(ids(HistoryFilter(from: LocalDate(2018, 2, 1), to: LocalDate(2018, 3, 5))), [1, 2]);
      expect(ids(HistoryFilter(from: LocalDate(2018, 1, 2))), [1, 2]);
      expect(ids(HistoryFilter(to: LocalDate(2018, 1, 1))), [3]);
    });

    test('search by name (incl. Devanagari) or amount', () {
      expect(ids(const HistoryFilter(query: 'ramesh')), [1, 3]);
      expect(ids(const HistoryFilter(query: 'सुरेश')), [2]);
      expect(ids(const HistoryFilter(query: '20,000')), [1]);
      expect(ids(const HistoryFilter(query: '₹150000.5')), [2]);
      expect(ids(const HistoryFilter(query: '150000.50')), [2]);
      expect(ids(const HistoryFilter(query: 'nobody')), isEmpty);
    });

    test('copyWith can clear a field', () {
      const f = HistoryFilter(personId: 2, query: 'x');
      final cleared = f.copyWith(personId: () => null);
      expect(cleared.personId, isNull);
      expect(cleared.query, 'x');
    });
  });
}
