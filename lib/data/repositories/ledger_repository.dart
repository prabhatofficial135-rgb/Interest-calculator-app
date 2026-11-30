import 'package:drift/drift.dart';

import '../../domain/clock.dart';
import '../../domain/entities.dart';
import '../../domain/errors.dart';
import '../../domain/interest_engine.dart';
import '../../domain/ledger_view.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../../domain/rational.dart';
import '../db/database.dart';
import 'mappers.dart';

/// Principal / pending-interest snapshot (integer paise, nearest paisa).
class LoanSnapshot {
  final int principalPaise;
  final int pendingPaise;
  const LoanSnapshot(this.principalPaise, this.pendingPaise);
}

/// Stores a rate exactly: plain decimal when finite, else "num/den".
String rateToStorage(Rational r) {
  for (var d = 0; d <= 8; d++) {
    if ((r * Rational(BigInt.from(10).pow(d))).isInteger) return r.toDecimalString(d);
  }
  return r.toFractionString();
}

/// All writes to people, loans and payments go through this repository.
/// Every loan/payment mutation recomputes the loan from its events and
/// appends a [TransactionLogs] row inside the same database transaction.
class LedgerRepository {
  final AppDatabase db;
  final Clock clock;

  LedgerRepository(this.db, {this.clock = const SystemClock()});

  // ---------------------------------------------------------------- reads

  Future<LedgerData> loadLedger() async {
    final persons = await (db.select(db.persons)..orderBy([(p) => OrderingTerm.asc(p.id)])).get();
    final loans = await (db.select(db.loans)..orderBy([(l) => OrderingTerm.asc(l.id)])).get();
    final payments = await (db.select(db.payments)..orderBy([(p) => OrderingTerm.asc(p.id)])).get();
    final byLoan = <int, List<Payment>>{};
    for (final p in payments) {
      byLoan.putIfAbsent(p.loanId, () => []).add(p.toDomain());
    }
    return LedgerData(
      persons: [for (final p in persons) p.toDomain()],
      loans: [for (final l in loans) l.toDomain()],
      paymentsByLoan: byLoan,
    );
  }

  /// Emits the full ledger now and after every change to the data tables.
  Stream<LedgerData> watchLedger() async* {
    yield await loadLedger();
    await for (final _ in db.tableUpdates(TableUpdateQuery.onAllTables([db.persons, db.loans, db.payments]))) {
      yield await loadLedger();
    }
  }

  /// Transaction log, newest first.
  Stream<List<LogEntry>> watchLogs() {
    final q = db.select(db.transactionLogs)
      ..orderBy([(t) => OrderingTerm.desc(t.timestamp), (t) => OrderingTerm.desc(t.id)]);
    return q.watch().map((rows) => [for (final r in rows) r.toDomain()]);
  }

  Future<List<LogEntry>> loadLogs() async {
    final q = db.select(db.transactionLogs)
      ..orderBy([(t) => OrderingTerm.desc(t.timestamp), (t) => OrderingTerm.desc(t.id)]);
    return [for (final r in await q.get()) r.toDomain()];
  }

  Future<Loan> getLoan(int id) async {
    final row = await (db.select(db.loans)..where((l) => l.id.equals(id))).getSingleOrNull();
    if (row == null) throw const LedgerException(LedgerError.notFound);
    return row.toDomain();
  }

  Future<List<Payment>> paymentsOf(int loanId) async {
    final rows = await (db.select(db.payments)
          ..where((p) => p.loanId.equals(loanId))
          ..orderBy([(p) => OrderingTerm.asc(p.id)]))
        .get();
    return [for (final r in rows) r.toDomain()];
  }

  // --------------------------------------------------------------- people

  Future<int> addPerson({required String name, String phone = '', String notes = ''}) async {
    final n = name.trim();
    if (n.isEmpty) throw const LedgerException(LedgerError.nameRequired);
    return db.into(db.persons).insert(PersonsCompanion.insert(
          name: n,
          phone: Value(phone.trim()),
          notes: Value(notes.trim()),
          createdAt: clock.now().millisecondsSinceEpoch,
        ));
  }

  Future<void> updatePerson(Person p) async {
    final n = p.name.trim();
    if (n.isEmpty) throw const LedgerException(LedgerError.nameRequired);
    final count = await (db.update(db.persons)..where((t) => t.id.equals(p.id))).write(PersonsCompanion(
      name: Value(n),
      phone: Value(p.phone.trim()),
      notes: Value(p.notes.trim()),
    ));
    if (count == 0) throw const LedgerException(LedgerError.notFound);
  }

  /// Only people without loans can be deleted.
  Future<void> deletePerson(int id) async {
    await db.transaction(() async {
      final loans = await (db.select(db.loans)..where((l) => l.personId.equals(id))).get();
      if (loans.isNotEmpty) throw const LedgerException(LedgerError.personHasLoans);
      await (db.delete(db.persons)..where((p) => p.id.equals(id))).go();
    });
  }

  // ---------------------------------------------------------------- loans

  Future<int> createLoan(LoanDraft draft) async {
    _validateDraft(draft, const []);
    return db.transaction(() async {
      final person = await (db.select(db.persons)..where((p) => p.id.equals(draft.personId))).getSingleOrNull();
      if (person == null) throw const LedgerException(LedgerError.notFound);
      final id = await db.into(db.loans).insert(LoansCompanion.insert(
            personId: draft.personId,
            direction: draft.direction.code,
            originalPrincipalPaise: draft.originalPrincipalPaise,
            startDate: draft.startDate.toIso(),
            rate: rateToStorage(draft.rate),
            rateMode: Value(draft.rateMode.code),
            interestType: Value(draft.interestType.code),
            compoundFrequency: Value(draft.compoundFrequency.code),
            compoundExemption: Value(draft.compoundExemption),
            rounding: Value(draft.rounding.code),
            notes: Value(draft.notes.trim()),
            createdAt: clock.now().millisecondsSinceEpoch,
          ));
      final loan = await getLoan(id);
      final after = snapshot(loan, const []);
      await _log(
        type: TransactionType.loanCreated,
        loan: loan,
        amountPaise: draft.originalPrincipalPaise,
        after: after,
        note: draft.notes.trim(),
      );
      return id;
    });
  }

  Future<void> updateLoan(int loanId, LoanDraft draft) {
    return db.transaction(() async {
      final old = await getLoan(loanId);
      final payments = await paymentsOf(loanId);
      _validateDraft(draft, payments);
      if (old.isSettled && old.settledDate != null) {
        if (draft.startDate.isAfter(old.settledDate!)) {
          throw const LedgerException(LedgerError.settleBeforeStart);
        }
      }
      final before = snapshot(old, payments);
      await (db.update(db.loans)..where((l) => l.id.equals(loanId))).write(LoansCompanion(
        personId: Value(draft.personId),
        direction: Value(draft.direction.code),
        originalPrincipalPaise: Value(draft.originalPrincipalPaise),
        startDate: Value(draft.startDate.toIso()),
        rate: Value(rateToStorage(draft.rate)),
        rateMode: Value(draft.rateMode.code),
        interestType: Value(draft.interestType.code),
        compoundFrequency: Value(draft.compoundFrequency.code),
        compoundExemption: Value(draft.compoundExemption),
        rounding: Value(draft.rounding.code),
        notes: Value(draft.notes.trim()),
      ));
      final updated = await getLoan(loanId);
      final after = snapshot(updated, payments);
      await _log(
        type: TransactionType.loanEdited,
        loan: updated,
        amountPaise: updated.originalPrincipalPaise,
        before: before,
        after: after,
        note: describeLoanChanges(old, updated),
      );
    });
  }

  Future<void> settleLoan(int loanId, LocalDate settledDate) {
    return db.transaction(() async {
      final loan = await getLoan(loanId);
      if (loan.isSettled) return;
      final payments = await paymentsOf(loanId);
      if (settledDate.isAfter(clock.today())) throw const LedgerException(LedgerError.settleInFuture);
      if (settledDate.isBefore(loan.startDate)) throw const LedgerException(LedgerError.settleBeforeStart);
      for (final p in payments) {
        if (p.date.isAfter(settledDate)) throw const LedgerException(LedgerError.settleBeforeLastPayment);
      }
      final before = snapshot(loan, payments);
      await (db.update(db.loans)..where((l) => l.id.equals(loanId))).write(LoansCompanion(
        status: Value(LoanStatus.settled.code),
        settledDate: Value(settledDate.toIso()),
      ));
      final updated = await getLoan(loanId);
      final after = snapshot(updated, payments);
      final c = _compute(updated, payments);
      await _log(
        type: TransactionType.loanSettled,
        loan: updated,
        amountPaise: c.totalPayableRounded,
        before: before,
        after: after,
        note: settledDate.toIso(),
      );
    });
  }

  Future<void> reopenLoan(int loanId) {
    return db.transaction(() async {
      final loan = await getLoan(loanId);
      if (!loan.isSettled) return;
      final payments = await paymentsOf(loanId);
      final before = snapshot(loan, payments);
      await (db.update(db.loans)..where((l) => l.id.equals(loanId))).write(LoansCompanion(
        status: Value(LoanStatus.active.code),
        settledDate: const Value(null),
      ));
      final updated = await getLoan(loanId);
      await _log(
        type: TransactionType.loanReopened,
        loan: updated,
        before: before,
        after: snapshot(updated, payments),
      );
    });
  }

  Future<void> deleteLoan(int loanId) {
    return db.transaction(() async {
      final loan = await getLoan(loanId);
      final payments = await paymentsOf(loanId);
      final before = snapshot(loan, payments);
      await (db.delete(db.payments)..where((p) => p.loanId.equals(loanId))).go();
      await (db.delete(db.loans)..where((l) => l.id.equals(loanId))).go();
      await _log(
        type: TransactionType.loanDeleted,
        loan: loan,
        amountPaise: loan.originalPrincipalPaise,
        before: before,
        note: '${payments.length} payment(s) removed',
      );
    });
  }

  // ------------------------------------------------------------- payments

  Future<int> addPayment(int loanId, PaymentDraft draft) {
    return db.transaction(() async {
      final loan = await getLoan(loanId);
      if (loan.isSettled) throw const LedgerException(LedgerError.loanSettled);
      _validatePayment(loan, draft);
      final payments = await paymentsOf(loanId);
      final before = snapshot(loan, payments);
      final id = await db.into(db.payments).insert(PaymentsCompanion.insert(
            loanId: loanId,
            date: draft.date.toIso(),
            amountPaise: draft.amountPaise,
            allocationRule: Value(draft.rule.code),
            note: Value(draft.note.trim()),
            createdAt: clock.now().millisecondsSinceEpoch,
          ));
      final after = snapshot(loan, await paymentsOf(loanId));
      await _log(
        type: TransactionType.paymentAdded,
        loan: loan,
        paymentId: id,
        amountPaise: draft.amountPaise,
        before: before,
        after: after,
        note: _paymentNote(draft),
      );
      return id;
    });
  }

  Future<void> updatePayment(int paymentId, PaymentDraft draft) {
    return db.transaction(() async {
      final row = await (db.select(db.payments)..where((p) => p.id.equals(paymentId))).getSingleOrNull();
      if (row == null) throw const LedgerException(LedgerError.notFound);
      final loan = await getLoan(row.loanId);
      if (loan.isSettled) throw const LedgerException(LedgerError.loanSettled);
      _validatePayment(loan, draft);
      final before = snapshot(loan, await paymentsOf(loan.id));
      await (db.update(db.payments)..where((p) => p.id.equals(paymentId))).write(PaymentsCompanion(
        date: Value(draft.date.toIso()),
        amountPaise: Value(draft.amountPaise),
        allocationRule: Value(draft.rule.code),
        note: Value(draft.note.trim()),
      ));
      final after = snapshot(loan, await paymentsOf(loan.id));
      final old = row.toDomain();
      final changes = <String>[
        if (old.amountPaise != draft.amountPaise)
          'amount ${_rs(old.amountPaise)} → ${_rs(draft.amountPaise)}',
        if (old.date != draft.date) 'date ${old.date.toDmy()} → ${draft.date.toDmy()}',
        if (old.rule != draft.rule) 'rule ${old.rule.code} → ${draft.rule.code}',
        if (old.note != draft.note.trim()) 'note changed',
      ];
      await _log(
        type: TransactionType.paymentEdited,
        loan: loan,
        paymentId: paymentId,
        amountPaise: draft.amountPaise,
        before: before,
        after: after,
        note: changes.join('; '),
      );
    });
  }

  Future<void> deletePayment(int paymentId) {
    return db.transaction(() async {
      final row = await (db.select(db.payments)..where((p) => p.id.equals(paymentId))).getSingleOrNull();
      if (row == null) throw const LedgerException(LedgerError.notFound);
      final loan = await getLoan(row.loanId);
      if (loan.isSettled) throw const LedgerException(LedgerError.loanSettled);
      final before = snapshot(loan, await paymentsOf(loan.id));
      await (db.delete(db.payments)..where((p) => p.id.equals(paymentId))).go();
      final after = snapshot(loan, await paymentsOf(loan.id));
      await _log(
        type: TransactionType.paymentDeleted,
        loan: loan,
        paymentId: paymentId,
        amountPaise: row.amountPaise,
        before: before,
        after: after,
        note: row.date,
      );
    });
  }

  // -------------------------------------------------------------- helpers

  /// The as-of date used for snapshots: today, but never before the last event.
  LocalDate asOfFor(Loan loan, List<Payment> payments) {
    var asOf = clock.today();
    if (loan.startDate.isAfter(asOf)) asOf = loan.startDate;
    for (final p in payments) {
      if (p.date.isAfter(asOf)) asOf = p.date;
    }
    return asOf;
  }

  LoanComputation _compute(Loan loan, List<Payment> payments) => LoanEngine.compute(
        loan.toInput(),
        [for (final p in payments) p.toInput()],
        today: asOfFor(loan, payments),
      );

  /// Current principal and pending interest (as of today / settled date).
  LoanSnapshot snapshot(Loan loan, List<Payment> payments) {
    final c = _compute(loan, payments);
    return LoanSnapshot(Rounding.none.apply(c.principal), Rounding.none.apply(c.pendingInterest));
  }

  void _validateDraft(LoanDraft d, List<Payment> payments) {
    if (d.originalPrincipalPaise <= 0) throw const LedgerException(LedgerError.amountRequired);
    if (d.rate.isNegative) throw const LedgerException(LedgerError.invalidRate);
    if (d.startDate.isAfter(clock.today())) throw const LedgerException(LedgerError.startAfterToday);
    for (final p in payments) {
      if (p.date.isBefore(d.startDate)) throw const LedgerException(LedgerError.startAfterFirstPayment);
    }
  }

  void _validatePayment(Loan loan, PaymentDraft d) {
    if (d.amountPaise <= 0) throw const LedgerException(LedgerError.amountRequired);
    if (d.date.isBefore(loan.startDate)) throw const LedgerException(LedgerError.paymentBeforeStart);
    if (d.date.isAfter(clock.today())) throw const LedgerException(LedgerError.paymentInFuture);
  }

  Future<void> _log({
    required TransactionType type,
    required Loan loan,
    int? paymentId,
    int? amountPaise,
    LoanSnapshot? before,
    LoanSnapshot? after,
    String note = '',
  }) {
    return db.into(db.transactionLogs).insert(TransactionLogsCompanion.insert(
          timestamp: clock.now().millisecondsSinceEpoch,
          personId: loan.personId,
          loanId: Value(loan.id),
          paymentId: Value(paymentId),
          direction: Value(loan.direction.code),
          type: type.code,
          amountPaise: Value(amountPaise),
          principalBeforePaise: Value(before?.principalPaise),
          pendingBeforePaise: Value(before?.pendingPaise),
          principalAfterPaise: Value(after?.principalPaise),
          pendingAfterPaise: Value(after?.pendingPaise),
          note: Value(note),
        ));
  }

  static String _rs(int paise) => (Rational.fromInt(paise) / Rational.fromInt(100)).toDecimalString(2);

  static String _paymentNote(PaymentDraft d) {
    final parts = <String>[
      d.date.toDmy(),
      if (d.rule != AllocationRule.interestFirst) d.rule.code,
      if (d.note.trim().isNotEmpty) d.note.trim(),
    ];
    return parts.join(' · ');
  }

  /// Human-readable list of edited fields for the audit log.
  static String describeLoanChanges(Loan a, Loan b) {
    final c = <String>[
      if (a.personId != b.personId) 'person #${a.personId} → #${b.personId}',
      if (a.direction != b.direction) 'direction ${a.direction.code} → ${b.direction.code}',
      if (a.originalPrincipalPaise != b.originalPrincipalPaise)
        'principal ${_rs(a.originalPrincipalPaise)} → ${_rs(b.originalPrincipalPaise)}',
      if (a.startDate != b.startDate) 'start ${a.startDate.toDmy()} → ${b.startDate.toDmy()}',
      if (a.terms.rate != b.terms.rate) 'rate ${a.terms.rate.toPlainString()} → ${b.terms.rate.toPlainString()}',
      if (a.terms.rateMode != b.terms.rateMode) 'rate mode ${a.terms.rateMode.code} → ${b.terms.rateMode.code}',
      if (a.terms.type != b.terms.type) 'type ${a.terms.type.code} → ${b.terms.type.code}',
      if (a.terms.frequency != b.terms.frequency)
        'compounding ${a.terms.frequency.code} → ${b.terms.frequency.code}',
      if (a.terms.compoundExemption != b.terms.compoundExemption)
        'exemption ${a.terms.compoundExemption} → ${b.terms.compoundExemption}',
      if (a.rounding != b.rounding) 'rounding ${a.rounding.code} → ${b.rounding.code}',
      if (a.notes != b.notes) 'notes changed',
    ];
    return c.isEmpty ? 'no changes' : c.join('; ');
  }
}
