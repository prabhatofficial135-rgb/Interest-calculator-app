import 'package:byaj_book/data/db/database.dart';
import 'package:byaj_book/data/repositories/ledger_repository.dart';
import 'package:byaj_book/domain/clock.dart';
import 'package:byaj_book/domain/entities.dart';
import 'package:byaj_book/domain/errors.dart';
import 'package:byaj_book/domain/ledger_view.dart';
import 'package:byaj_book/domain/local_date.dart';
import 'package:byaj_book/domain/models.dart';
import 'package:byaj_book/domain/rational.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

LocalDate d(String iso) => LocalDate.parse(iso);
const int rupee = 100;

Matcher throwsLedger(LedgerError code) =>
    throwsA(isA<LedgerException>().having((e) => e.code, 'code', code));

void main() {
  late AppDatabase db;
  late LedgerRepository repo;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    repo = LedgerRepository(db, clock: FixedClock(DateTime(2019, 1, 1, 10, 30)));
  });
  tearDown(() => db.close());

  LoanDraft draft(int personId, {String start = '2017-01-01', int principalRs = 500000, String rate = '2'}) =>
      LoanDraft(
        personId: personId,
        direction: LoanDirection.lend,
        originalPrincipalPaise: principalRs * rupee,
        startDate: d(start),
        rate: Rational.parse(rate),
      );

  Future<LoanView> view(int loanId) async =>
      LedgerView.build(await repo.loadLedger(), repo.clock.today()).loanById[loanId]!;

  group('people', () {
    test('add trims fields and rejects empty names', () async {
      final id = await repo.addPerson(name: '  नवीन कुमार मेघीपुर ', phone: ' 9876543210 ');
      final data = await repo.loadLedger();
      expect(data.persons.single.id, id);
      expect(data.persons.single.name, 'नवीन कुमार मेघीपुर');
      expect(data.persons.single.phone, '9876543210');
      await expectLater(repo.addPerson(name: '   '), throwsLedger(LedgerError.nameRequired));
    });

    test('update person', () async {
      final id = await repo.addPerson(name: 'A');
      await repo.updatePerson(Person(id: id, name: 'Ramesh', phone: '1', notes: 'n'));
      final p = (await repo.loadLedger()).persons.single;
      expect([p.name, p.phone, p.notes], ['Ramesh', '1', 'n']);
    });

    test('a person with loans cannot be deleted; without loans can', () async {
      final a = await repo.addPerson(name: 'A');
      final b = await repo.addPerson(name: 'B');
      await repo.createLoan(draft(a));
      await expectLater(repo.deletePerson(a), throwsLedger(LedgerError.personHasLoans));
      await repo.deletePerson(b);
      expect((await repo.loadLedger()).persons.map((p) => p.id), [a]);
    });
  });

  group('loans + TransactionLog', () {
    test('createLoan writes LOAN_CREATED with an after snapshot', () async {
      final pid = await repo.addPerson(name: 'Suresh');
      final lid = await repo.createLoan(draft(pid));
      final logs = await repo.loadLogs();
      expect(logs.length, 1);
      final log = logs.single;
      expect(log.type, TransactionType.loanCreated);
      expect(log.personId, pid);
      expect(log.loanId, lid);
      expect(log.direction, LoanDirection.lend);
      expect(log.amountPaise, 500000 * rupee);
      expect(log.principalBeforePaise, isNull);
      expect(log.principalAfterPaise, 500000 * rupee);
      expect(log.pendingAfterPaise, 0);
      expect(log.timestamp, DateTime(2019, 1, 1, 10, 30));
    });

    test('createLoan validation', () async {
      final pid = await repo.addPerson(name: 'X');
      await expectLater(repo.createLoan(draft(pid, start: '2019-01-02')), throwsLedger(LedgerError.startAfterToday));
      await expectLater(repo.createLoan(draft(pid, principalRs: 0)), throwsLedger(LedgerError.amountRequired));
      await expectLater(repo.createLoan(draft(pid, rate: '-1')), throwsLedger(LedgerError.invalidRate));
      await expectLater(repo.createLoan(draft(999)), throwsLedger(LedgerError.notFound));
      expect((await repo.loadLedger()).loans, isEmpty);
      expect(await repo.loadLogs(), isEmpty);
    });

    test('fractional rate is stored exactly', () async {
      final pid = await repo.addPerson(name: 'X');
      final lid = await repo.createLoan(draft(pid, rate: '1.25'));
      final row = await (db.select(db.loans)..where((l) => l.id.equals(lid))).getSingle();
      expect(row.rate, '1.25');
      expect((await repo.getLoan(lid)).terms.rate, Rational.parse('1.25'));
      expect(rateToStorage(Rational.fromInt(1, 3)), '1/3');
    });

    test('updateLoan recomputes and logs the changed fields', () async {
      final pid = await repo.addPerson(name: 'X');
      final lid = await repo.createLoan(draft(pid));
      await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 20000 * rupee));
      await repo.updateLoan(lid, draft(pid, rate: '2.5'));
      final log = (await repo.loadLogs()).first;
      expect(log.type, TransactionType.loanEdited);
      expect(log.note, 'rate 2 → 2.5');
      expect(log.pendingBeforePaise, 100000 * rupee);
      // 12 months at 2.5% = 1,50,000; minus 20,000 paid -> 1,30,000 pending.
      expect(log.pendingAfterPaise, 130000 * rupee);
      final v = await view(lid);
      expect(v.totalPayablePaise, (500000 + 130000 + 150000) * rupee);
    });

    test('updateLoan rejects a start date after the first payment and rolls back', () async {
      final pid = await repo.addPerson(name: 'X');
      final lid = await repo.createLoan(draft(pid));
      await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 20000 * rupee));
      await expectLater(
        repo.updateLoan(lid, draft(pid, start: '2018-06-01')),
        throwsLedger(LedgerError.startAfterFirstPayment),
      );
      expect((await repo.getLoan(lid)).startDate, d('2017-01-01'));
      expect((await repo.loadLogs()).length, 2);
    });

    test('settle stops accrual, blocks payments; reopen restores', () async {
      final pid = await repo.addPerson(name: 'X');
      final lid = await repo.createLoan(draft(pid));
      await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 20000 * rupee));
      await repo.settleLoan(lid, d('2018-07-01'));
      var loan = await repo.getLoan(lid);
      expect(loan.status, LoanStatus.settled);
      expect(loan.settledDate, d('2018-07-01'));
      var v = await view(lid);
      // Accrual stops on 01-Jul-2018: 6 months = 60,000.
      expect(v.currentAccruedPaise, 60000 * rupee);
      expect(v.totalPayablePaise, (500000 + 100000 + 60000) * rupee);
      final settledLog = (await repo.loadLogs()).first;
      expect(settledLog.type, TransactionType.loanSettled);
      expect(settledLog.amountPaise, 660000 * rupee);

      await expectLater(
        repo.addPayment(lid, PaymentDraft(date: d('2018-08-01'), amountPaise: 100)),
        throwsLedger(LedgerError.loanSettled),
      );

      await repo.reopenLoan(lid);
      loan = await repo.getLoan(lid);
      expect(loan.status, LoanStatus.active);
      expect(loan.settledDate, isNull);
      v = await view(lid);
      expect(v.totalPayablePaise, 720000 * rupee);
      expect((await repo.loadLogs()).first.type, TransactionType.loanReopened);
    });

    test('settle validation', () async {
      final pid = await repo.addPerson(name: 'X');
      final lid = await repo.createLoan(draft(pid));
      await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 100));
      await expectLater(repo.settleLoan(lid, d('2017-12-31')), throwsLedger(LedgerError.settleBeforeLastPayment));
      await expectLater(repo.settleLoan(lid, d('2019-01-02')), throwsLedger(LedgerError.settleInFuture));
    });

    test('deleteLoan cascades payments and logs LOAN_DELETED; history is kept', () async {
      final pid = await repo.addPerson(name: 'X');
      final lid = await repo.createLoan(draft(pid));
      await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 20000 * rupee));
      await repo.deleteLoan(lid);
      final data = await repo.loadLedger();
      expect(data.loans, isEmpty);
      expect(await db.select(db.payments).get(), isEmpty);
      final logs = await repo.loadLogs();
      expect(logs.map((l) => l.type).toList(), [
        TransactionType.loanDeleted,
        TransactionType.paymentAdded,
        TransactionType.loanCreated,
      ]);
      expect(logs.first.principalBeforePaise, 500000 * rupee);
      expect(logs.first.pendingBeforePaise, 100000 * rupee);
      expect(logs.first.principalAfterPaise, isNull);
    });
  });

  group('payments + TransactionLog', () {
    late int pid;
    late int lid;
    setUp(() async {
      pid = await repo.addPerson(name: 'Ramesh');
      lid = await repo.createLoan(draft(pid));
    });

    test('Test A via repository: PAYMENT_ADDED snapshots', () async {
      final payId = await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 20000 * rupee));
      final log = (await repo.loadLogs()).first;
      expect(log.type, TransactionType.paymentAdded);
      expect(log.paymentId, payId);
      expect(log.amountPaise, 20000 * rupee);
      expect(log.principalBeforePaise, 500000 * rupee);
      expect(log.pendingBeforePaise, 0);
      expect(log.principalAfterPaise, 500000 * rupee);
      expect(log.pendingAfterPaise, 100000 * rupee);
      final v = await view(lid);
      expect(v.principalPaise, 500000 * rupee);
      expect(v.pendingInterestPaise, 100000 * rupee);
      expect(v.currentAccruedPaise, 120000 * rupee);
      expect(v.totalInterestPaise, 220000 * rupee);
      expect(v.totalPayablePaise, 720000 * rupee);
    });

    test('editing a payment recomputes (Test A -> Test B) and logs PAYMENT_EDITED', () async {
      final payId = await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 20000 * rupee));
      await repo.updatePayment(payId, PaymentDraft(date: d('2018-01-01'), amountPaise: 150000 * rupee));
      final log = (await repo.loadLogs()).first;
      expect(log.type, TransactionType.paymentEdited);
      expect(log.note, 'amount 20000.00 → 150000.00');
      expect(log.principalBeforePaise, 500000 * rupee);
      expect(log.pendingBeforePaise, 100000 * rupee);
      expect(log.principalAfterPaise, 470000 * rupee);
      expect(log.pendingAfterPaise, 0);
      final v = await view(lid);
      expect(v.principalPaise, 470000 * rupee);
      expect(v.currentAccruedPaise, 112800 * rupee);
      expect(v.totalPayablePaise, 582800 * rupee);
    });

    test('deleting a payment recomputes and logs PAYMENT_DELETED', () async {
      final payId = await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 150000 * rupee));
      await repo.deletePayment(payId);
      final log = (await repo.loadLogs()).first;
      expect(log.type, TransactionType.paymentDeleted);
      expect(log.amountPaise, 150000 * rupee);
      expect(log.principalBeforePaise, 470000 * rupee);
      expect(log.principalAfterPaise, 500000 * rupee);
      expect(log.pendingAfterPaise, 0);
      final v = await view(lid);
      expect(v.totalPayablePaise, 740000 * rupee);
    });

    test('payment validation', () async {
      await expectLater(
        repo.addPayment(lid, PaymentDraft(date: d('2016-12-31'), amountPaise: 100)),
        throwsLedger(LedgerError.paymentBeforeStart),
      );
      await expectLater(
        repo.addPayment(lid, PaymentDraft(date: d('2019-01-02'), amountPaise: 100)),
        throwsLedger(LedgerError.paymentInFuture),
      );
      await expectLater(
        repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 0)),
        throwsLedger(LedgerError.amountRequired),
      );
      expect(await repo.paymentsOf(lid), isEmpty);
    });

    test('same-date payments keep entry order through the repository', () async {
      final p1 = await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 100000 * rupee));
      final p2 = await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 50000 * rupee));
      final v = await view(lid);
      expect(v.computation.paymentEntries.map((e) => e.payment.id).toList(), [p1, p2]);
      expect(v.totalPayablePaise, 582800 * rupee);
    });

    test('overpayment is flagged with the refundable amount', () async {
      await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 700000 * rupee));
      final v = await view(lid);
      expect(v.computation.hasOverpayment, isTrue);
      expect(v.refundDuePaise, 80000 * rupee);
      expect(v.totalPayablePaise, -80000 * rupee);
    });

    test('logs are newest first and the log is append-only across edits', () async {
      final payId = await repo.addPayment(lid, PaymentDraft(date: d('2018-01-01'), amountPaise: 100));
      await repo.updatePayment(payId, PaymentDraft(date: d('2018-01-01'), amountPaise: 200));
      await repo.deletePayment(payId);
      final types = (await repo.loadLogs()).map((l) => l.type).toList();
      expect(types, [
        TransactionType.paymentDeleted,
        TransactionType.paymentEdited,
        TransactionType.paymentAdded,
        TransactionType.loanCreated,
      ]);
    });
  });

  test('watchLedger emits after writes', () async {
    final counts = repo.watchLedger().map((d) => d.persons.length);
    final expectation = expectLater(counts, emitsThrough(1));
    await Future<void>.delayed(Duration.zero);
    await repo.addPerson(name: 'Late');
    await expectation;
  });
}
