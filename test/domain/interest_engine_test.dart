import 'package:byaj_book/domain/interest_engine.dart';
import 'package:byaj_book/domain/local_date.dart';
import 'package:byaj_book/domain/models.dart';
import 'package:byaj_book/domain/rational.dart';
import 'package:flutter_test/flutter_test.dart';

LocalDate d(String iso) => LocalDate.parse(iso);

/// Whole ₹ -> paise as an exact Rational.
Rational rs(int rupees) => Rational.fromInt(rupees * 100);

/// Whole ₹ -> integer paise.
int paise(int rupees) => rupees * 100;

LoanInput loan({
  int principalRs = 500000,
  String start = '2017-01-01',
  String rate = '2',
  RateMode rateMode = RateMode.monthlyRupees,
  InterestType type = InterestType.simple,
  CompoundFrequency frequency = CompoundFrequency.yearly,
  bool exemption = false,
  Rounding rounding = Rounding.none,
  LoanStatus status = LoanStatus.active,
  String? settled,
}) =>
    LoanInput(
      originalPrincipalPaise: paise(principalRs),
      startDate: d(start),
      terms: InterestTerms(
        rate: Rational.parse(rate),
        rateMode: rateMode,
        type: type,
        frequency: frequency,
        compoundExemption: exemption,
      ),
      rounding: rounding,
      status: status,
      settledDate: settled == null ? null : d(settled),
    );

PaymentInput pay(Object id, String date, int rupees, [AllocationRule rule = AllocationRule.interestFirst]) =>
    PaymentInput(id: id, date: d(date), amountPaise: paise(rupees), rule: rule);

void main() {
  group('Acceptance', () {
    test('Test A: interest-first, payment smaller than pending interest', () {
      final l = loan();
      // At 01-Jan-2018 (before payment) accrued interest is ₹1,20,000.
      final at2018 = LoanEngine.compute(l, [], today: d('2018-01-01'));
      expect(at2018.currentAccrued, rs(120000));

      final r = LoanEngine.compute(l, [pay(1, '2018-01-01', 20000)], today: d('2019-01-01'));
      final p = r.entryFor(1)!;
      expect(p.pendingBefore, rs(120000));
      expect(p.toInterest, rs(20000));
      expect(p.toPrincipal, Rational.zero);
      expect(p.principalAfter, rs(500000));
      expect(p.pendingAfter, rs(100000));
      expect(p.isOverpayment, isFalse);

      expect(r.principal, rs(500000));
      expect(r.pendingInterest, rs(100000));
      expect(r.currentAccrued, rs(120000));
      expect(r.totalInterestDue, rs(220000));
      expect(r.totalPayable, rs(720000));
    });

    test('Test B: payment larger than pending interest reduces principal', () {
      final r = LoanEngine.compute(loan(), [pay(1, '2018-01-01', 150000)], today: d('2019-01-01'));
      final p = r.entryFor(1)!;
      expect(p.toInterest, rs(120000));
      expect(p.toPrincipal, rs(30000));
      expect(r.pendingInterest, Rational.zero);
      expect(r.principal, rs(470000));
      expect(r.currentAccrued, rs(112800));
      expect(r.totalPayable, rs(582800));
    });

    test('Test C: 0 months 15 days = 0.5 month -> ₹5,000', () {
      final r = LoanEngine.compute(loan(), [], today: d('2017-01-16'));
      expect(r.currentAccrued, rs(5000));
      expect(r.totalPayable, rs(505000));
      expect(
        InterestCalculator.forPeriod(rs(500000), loan().terms, d('2017-01-01'), d('2017-01-16')),
        rs(5000),
      );
    });
  });

  group('Audit ledger', () {
    test('Test A ledger has Period 1, Payment, Period 2 (current)', () {
      final r = LoanEngine.compute(loan(), [pay(1, '2018-01-01', 20000)], today: d('2019-01-01'));
      expect(r.entries.length, 3);
      final p1 = r.entries[0] as InterestPeriodEntry;
      expect(p1.index, 1);
      expect(p1.from, d('2017-01-01'));
      expect(p1.to, d('2018-01-01'));
      expect(p1.principal, rs(500000));
      expect(p1.interest, rs(120000));
      expect(p1.isCurrent, isFalse);
      expect(r.entries[1], isA<PaymentEntry>());
      final p2 = r.entries[2] as InterestPeriodEntry;
      expect(p2.index, 2);
      expect(p2.from, d('2018-01-01'));
      expect(p2.to, d('2019-01-01'));
      expect(p2.interest, rs(120000));
      expect(p2.isCurrent, isTrue);
      expect(r.totalInterestCharged, rs(240000));
      expect(r.totalPaid, rs(20000));
    });

    test('running balance after each payment and elapsed time', () {
      final r = LoanEngine.compute(
        loan(),
        [pay(1, '2018-01-01', 20000), pay(2, '2018-07-01', 200000)],
        today: d('2019-03-16'),
      );
      expect(r.entryFor(1)!.balanceAfter, rs(600000));
      // 6 months on 5,00,000 = 60,000 -> pending 1,60,000; pay 2,00,000 -> 40,000 to principal.
      final e2 = r.entryFor(2)!;
      expect(e2.pendingBefore, rs(160000));
      expect(e2.toPrincipal, rs(40000));
      expect(e2.principalAfter, rs(460000));
      expect(e2.balanceAfter, rs(460000));
      expect(r.elapsed.toString(), '2 yrs 2 mths 15 days');
    });
  });

  group('Partial payment edge cases', () {
    test('payment exactly equal to pending interest', () {
      final r = LoanEngine.compute(loan(), [pay(1, '2018-01-01', 120000)], today: d('2019-01-01'));
      final p = r.entryFor(1)!;
      expect(p.toInterest, rs(120000));
      expect(p.toPrincipal, Rational.zero);
      expect(p.isOverpayment, isFalse);
      expect(r.pendingInterest, Rational.zero);
      expect(r.principal, rs(500000));
      expect(r.totalPayable, rs(620000));
    });

    test('overpayment beyond total is flagged and principal stops at zero', () {
      final r = LoanEngine.compute(loan(), [pay(1, '2018-01-01', 700000)], today: d('2019-01-01'));
      final p = r.entryFor(1)!;
      expect(p.toInterest, rs(120000));
      expect(p.toPrincipal, rs(500000));
      expect(p.excess, rs(80000));
      expect(p.isOverpayment, isTrue);
      expect(r.principal, Rational.zero);
      expect(r.pendingInterest, Rational.zero);
      expect(r.currentAccrued, Rational.zero);
      expect(r.hasOverpayment, isTrue);
      // Negative total: ₹80,000 is to be returned.
      expect(r.totalPayable, -rs(80000));
    });

    test('payment exactly clearing principal + interest is not an overpayment', () {
      final r = LoanEngine.compute(loan(), [pay(1, '2018-01-01', 620000)], today: d('2019-01-01'));
      expect(r.entryFor(1)!.isOverpayment, isFalse);
      expect(r.totalPayable, Rational.zero);
    });

    test('two payments on the same date are applied in entry order, no extra interest', () {
      final r = LoanEngine.compute(
        loan(),
        [pay(1, '2018-01-01', 100000), pay(2, '2018-01-01', 50000)],
        today: d('2019-01-01'),
      );
      final first = r.entryFor(1)!;
      final second = r.entryFor(2)!;
      expect(first.toInterest, rs(100000));
      expect(first.pendingAfter, rs(20000));
      expect(second.pendingBefore, rs(20000)); // no interest between same-date payments
      expect(second.toInterest, rs(20000));
      expect(second.toPrincipal, rs(30000));
      expect(r.periodEntries.length, 2);
      // Same result as one ₹1,50,000 payment (Test B).
      expect(r.principal, rs(470000));
      expect(r.totalPayable, rs(582800));
    });

    test('same-date order is stable even if input list order differs by date', () {
      final r = LoanEngine.compute(
        loan(),
        [pay('b', '2018-01-01', 50000), pay('late', '2018-07-01', 1000), pay('c', '2018-01-01', 100000)],
        today: d('2019-01-01'),
      );
      final order = r.paymentEntries.map((e) => e.payment.id).toList();
      expect(order, ['b', 'c', 'late']);
    });

    test('carried pending interest never earns interest', () {
      // Pay ₹1 every year; pending grows only by interest on principal.
      final r = LoanEngine.compute(
        loan(),
        [pay(1, '2018-01-01', 1), pay(2, '2019-01-01', 1)],
        today: d('2020-01-01'),
      );
      expect(r.principal, rs(500000));
      expect(r.pendingInterest, rs(240000 - 2));
      expect(r.currentAccrued, rs(120000));
    });

    test('override: principal only', () {
      final r = LoanEngine.compute(
        loan(),
        [pay(1, '2018-01-01', 20000, AllocationRule.principalOnly)],
        today: d('2019-01-01'),
      );
      final p = r.entryFor(1)!;
      expect(p.toInterest, Rational.zero);
      expect(p.toPrincipal, rs(20000));
      expect(r.principal, rs(480000));
      expect(r.pendingInterest, rs(120000));
      expect(r.currentAccrued, rs(115200));
      expect(r.totalPayable, rs(715200));
    });

    test('override: interest only, excess beyond pending is flagged', () {
      final r = LoanEngine.compute(
        loan(),
        [pay(1, '2018-01-01', 150000, AllocationRule.interestOnly)],
        today: d('2019-01-01'),
      );
      final p = r.entryFor(1)!;
      expect(p.toInterest, rs(120000));
      expect(p.toPrincipal, Rational.zero);
      expect(p.excess, rs(30000));
      expect(r.principal, rs(500000));
      expect(r.totalPayable, rs(500000 + 120000 - 30000));
    });

    test('live preview of a new payment', () {
      final preview = LoanEngine.previewPayment(
        loan(),
        [pay(1, '2018-01-01', 20000)],
        pay('new', '2018-07-01', 150000),
        today: d('2019-01-01'),
      );
      // pending 1,00,000 + 60,000 accrued = 1,60,000; all of it to interest.
      expect(preview.toInterest, rs(150000));
      expect(preview.toPrincipal, Rational.zero);
      expect(preview.pendingAfter, rs(10000));
    });
  });

  group('Edit and delete recompute from events', () {
    final base = [pay(1, '2018-01-01', 20000)];

    test('editing the amount recalculates (Test A -> Test B)', () {
      final before = LoanEngine.compute(loan(), base, today: d('2019-01-01'));
      expect(before.totalPayable, rs(720000));
      final edited = [pay(1, '2018-01-01', 150000)];
      final after = LoanEngine.compute(loan(), edited, today: d('2019-01-01'));
      expect(after.principal, rs(470000));
      expect(after.totalPayable, rs(582800));
    });

    test('editing the date recalculates', () {
      final r = LoanEngine.compute(loan(), [pay(1, '2017-07-01', 20000)], today: d('2019-01-01'));
      expect(r.entryFor(1)!.pendingBefore, rs(60000));
      expect(r.entryFor(1)!.pendingAfter, rs(40000));
      expect(r.pendingInterest, rs(40000));
      expect(r.currentAccrued, rs(180000));
      expect(r.totalPayable, rs(720000));
    });

    test('editing the allocation rule recalculates', () {
      final r = LoanEngine.compute(
        loan(),
        [pay(1, '2018-01-01', 20000, AllocationRule.principalOnly)],
        today: d('2019-01-01'),
      );
      expect(r.totalPayable, rs(715200));
    });

    test('deleting a payment recalculates', () {
      final r = LoanEngine.compute(loan(), const [], today: d('2019-01-01'));
      expect(r.principal, rs(500000));
      expect(r.pendingInterest, Rational.zero);
      expect(r.currentAccrued, rs(240000));
      expect(r.totalPayable, rs(740000));
      expect(r.periodEntries.length, 1);
    });

    test('deleting the middle of three payments recalculates later ones', () {
      final all = [pay(1, '2018-01-01', 150000), pay(2, '2018-07-01', 100000), pay(3, '2019-01-01', 10000)];
      final full = LoanEngine.compute(loan(), all, today: d('2019-01-01'));
      // After p1: P 4,70,000. 6 months = 56,400; p2 1,00,000 -> 43,600 to principal -> 4,26,400.
      expect(full.entryFor(2)!.principalAfter, rs(426400));
      // 6 months on 4,26,400 = 51,168 -> p3 all interest -> pending 41,168.
      expect(full.pendingInterest, rs(41168));

      final without2 = LoanEngine.compute(loan(), [all[0], all[2]], today: d('2019-01-01'));
      // 12 months on 4,70,000 = 1,12,800 -> p3 10,000 -> pending 1,02,800.
      expect(without2.principal, rs(470000));
      expect(without2.pendingInterest, rs(102800));
      expect(without2.totalPayable, rs(572800));
    });
  });

  group('Rounding (display/final values only)', () {
    // ₹1,00,000 at 2% from 31-Jan-2023 to 01-Mar-2023 = 1 month 1 day = 31/30 month
    // interest = 2,066.6666... rupees (exact 620000/3 paise).
    LoanInput l(Rounding r) => loan(principalRs: 100000, start: '2023-01-31', rounding: r);

    test('exact value is kept unrounded internally', () {
      final r = LoanEngine.compute(l(Rounding.none), [], today: d('2023-03-01'));
      expect(r.currentAccrued, Rational.fromInt(620000, 3));
    });
    test('none rounds to the nearest paisa for display', () {
      final r = LoanEngine.compute(l(Rounding.none), [], today: d('2023-03-01'));
      expect(r.currentAccruedRounded, 206667);
      expect(r.totalPayableRounded, 10206667);
    });
    test('rounding to ₹1', () {
      final r = LoanEngine.compute(l(Rounding.rupee), [], today: d('2023-03-01'));
      expect(r.currentAccruedRounded, 206700);
      expect(r.totalPayableRounded, 10206700);
    });
    test('rounding to ₹10', () {
      final r = LoanEngine.compute(l(Rounding.tenRupees), [], today: d('2023-03-01'));
      expect(r.currentAccruedRounded, 207000);
      expect(r.totalPayableRounded, 10207000);
    });
    test('halves round away from zero; total rounds the exact sum', () {
      expect(Rounding.rupee.apply(Rational.fromInt(150)), 200);
      expect(Rounding.rupee.apply(Rational.fromInt(149)), 100);
      expect(Rounding.tenRupees.apply(Rational.fromInt(1500)), 2000);
      expect(Rounding.tenRupees.apply(Rational.fromInt(1499)), 1000);
      expect(Rounding.none.apply(Rational.fromInt(201, 2)), 101);
      expect(Rounding.rupee.apply(-Rational.fromInt(150)), -200);
      // Parts ₹0.60 + ₹0.60: rounded parts sum to ₹2, exact total ₹1.20 rounds to ₹1.
      final part = Rational.fromInt(60);
      expect(Rounding.rupee.apply(part) * 2, 200);
      expect(Rounding.rupee.apply(part + part), 100);
    });
    test('rounding never changes later calculations', () {
      final a = LoanEngine.compute(l(Rounding.tenRupees), [pay(1, '2023-03-01', 1000)], today: d('2023-04-01'));
      final b = LoanEngine.compute(l(Rounding.none), [pay(1, '2023-03-01', 1000)], today: d('2023-04-01'));
      expect(a.pendingInterest, b.pendingInterest);
      expect(a.totalPayable, b.totalPayable);
    });
  });

  group('Rate modes', () {
    test('annual 24% equals ₹2 per 100 per month', () {
      final r = LoanEngine.compute(
        loan(rate: '24', rateMode: RateMode.annualPercent),
        [pay(1, '2018-01-01', 20000)],
        today: d('2019-01-01'),
      );
      expect(r.totalPayable, rs(720000));
    });
    test('fractional monthly rate ₹1.5', () {
      final r = LoanEngine.compute(loan(principalRs: 100000, rate: '1.5'), [], today: d('2018-01-01'));
      expect(r.currentAccrued, rs(18000));
    });
  });

  group('Compound interest (principal only)', () {
    test('yearly, whole years: same with and without exemption', () {
      for (final ex in [true, false]) {
        final r = LoanEngine.compute(
          loan(principalRs: 100000, start: '2020-01-01', type: InterestType.compound, exemption: ex),
          [],
          today: d('2022-01-01'),
        );
        // 1,00,000 × 1.24² − 1,00,000 = 53,760
        expect(r.currentAccrued, rs(53760), reason: 'exemption=$ex');
      }
    });

    test('yearly with exemption: completed years compound, remainder simple', () {
      final r = LoanEngine.compute(
        loan(principalRs: 100000, start: '2020-01-01', type: InterestType.compound, exemption: true),
        [],
        today: d('2022-07-01'),
      );
      // 1,00,000 × 1.24² × (1 + 0.02×6) − 1,00,000 = 72,211.20
      expect(r.currentAccrued, Rational.fromInt(7221120)); // paise
    });

    test('yearly without exemption: partial year compounds pro rata', () {
      final r = LoanEngine.compute(
        loan(principalRs: 100000, start: '2020-01-01', type: InterestType.compound, exemption: false),
        [],
        today: d('2022-07-01'),
      );
      // 1,00,000 × 1.24^2.5 − 1,00,000 = 7121988.968575 paise
      expect(r.currentAccrued.toDecimalString(6), '7121988.968575');
      expect(r.currentAccruedRounded, 7121989);
    });

    test('half-yearly with days, with and without exemption', () {
      LoanInput c(bool ex) => loan(
          principalRs: 100000,
          start: '2020-01-01',
          type: InterestType.compound,
          frequency: CompoundFrequency.halfYearly,
          exemption: ex);
      // 2020-01-01 -> 2021-03-11 = 1 y 2 m 10 d: 2 half-years + 2⅓ months.
      final on = LoanEngine.compute(c(true), [], today: d('2021-03-11'));
      expect(on.currentAccrued.toDecimalString(6), '3129386.666667');
      final off = LoanEngine.compute(c(false), [], today: d('2021-03-11'));
      expect(off.currentAccrued.toDecimalString(6), '3109205.982033');
    });

    test('quarterly with and without exemption', () {
      LoanInput c(bool ex) => loan(
          principalRs: 100000,
          start: '2020-01-01',
          rate: '1',
          type: InterestType.compound,
          frequency: CompoundFrequency.quarterly,
          exemption: ex);
      // 11 months = 3 quarters + 2 months.
      final on = LoanEngine.compute(c(true), [], today: d('2020-12-01'));
      expect(on.currentAccrued, Rational.parse('1145815.4')); // 1,00,000 × 1.03³ × 1.02 − P (paise)
      final off = LoanEngine.compute(c(false), [], today: d('2020-12-01'));
      expect(off.currentAccrued.toDecimalString(6), '1144736.992715');
    });

    test('monthly with half-month remainder', () {
      LoanInput c(bool ex) => loan(
          principalRs: 100000,
          start: '2020-01-01',
          rate: '1',
          type: InterestType.compound,
          frequency: CompoundFrequency.monthly,
          exemption: ex);
      final on = LoanEngine.compute(c(true), [], today: d('2020-04-16'));
      expect(on.currentAccrued, Rational.parse('354525.05'));
      final off = LoanEngine.compute(c(false), [], today: d('2020-04-16'));
      expect(off.currentAccrued.toDecimalString(6), '354396.902316');
    });

    test('compound: carried pending interest never compounds', () {
      final r = LoanEngine.compute(
        loan(principalRs: 100000, start: '2020-01-01', type: InterestType.compound, exemption: true),
        [pay(1, '2021-01-01', 1)],
        today: d('2023-01-01'),
      );
      expect(r.entryFor(1)!.pendingBefore, rs(24000));
      expect(r.pendingInterest, rs(23999));
      // New period compounds on principal only: 1,00,000 × (1.24² − 1)
      expect(r.currentAccrued, rs(53760));
      expect(r.totalPayable, rs(100000 + 23999 + 53760));
    });
  });

  group('Settled loans and validation', () {
    test('settled loan stops accruing at settled date', () {
      final l = loan(status: LoanStatus.settled, settled: '2018-01-01');
      final r = LoanEngine.compute(l, [pay(1, '2018-01-01', 620000)], today: d('2026-11-30'));
      expect(r.asOf, d('2018-01-01'));
      expect(r.currentAccrued, Rational.zero);
      expect(r.totalPayable, Rational.zero);
    });

    test('rejects a start date after today', () {
      expect(() => LoanEngine.compute(loan(start: '2030-01-01'), [], today: d('2026-01-01')), throwsArgumentError);
      expect(
        () => InterestCalculator.forPeriod(rs(100), loan().terms, d('2018-01-02'), d('2018-01-01')),
        throwsArgumentError,
      );
    });

    test('rejects payments before start, after today, or non-positive', () {
      expect(() => LoanEngine.compute(loan(), [pay(1, '2016-12-31', 10)], today: d('2019-01-01')), throwsArgumentError);
      expect(() => LoanEngine.compute(loan(), [pay(1, '2019-01-02', 10)], today: d('2019-01-01')), throwsArgumentError);
      expect(
        () => LoanEngine.compute(
            loan(), [PaymentInput(id: 1, date: d('2018-01-01'), amountPaise: 0)], today: d('2019-01-01')),
        throwsArgumentError,
      );
    });

    test('payment on the start date: no interest yet, all to principal', () {
      final r = LoanEngine.compute(loan(), [pay(1, '2017-01-01', 100000)], today: d('2018-01-01'));
      expect(r.entryFor(1)!.toPrincipal, rs(100000));
      expect(r.currentAccrued, rs(96000));
    });
  });

  group('Rational', () {
    test('parse and format', () {
      expect(Rational.parse('1.50'), Rational.fromInt(3, 2));
      expect(Rational.parse('-0.25').toDecimalString(2), '-0.25');
      expect(Rational.parse('7/3').toDecimalString(3), '2.333');
      expect(Rational.fromInt(5, 2).toPlainString(), '2.5');
      expect(Rational.tryParse('abc'), isNull);
    });
  });
}
