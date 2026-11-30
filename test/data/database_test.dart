import 'package:byaj_book/data/db/database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
  });
  tearDown(() => db.close());

  Future<int> addPerson(String name) => db.into(db.persons).insert(
        PersonsCompanion.insert(name: name, createdAt: 0),
      );

  Future<int> addLoan(int personId) => db.into(db.loans).insert(LoansCompanion.insert(
        personId: personId,
        direction: 'LEND',
        originalPrincipalPaise: 50000000,
        startDate: '2017-01-01',
        rate: '2',
        createdAt: 0,
      ));

  test('schema v1 creates all tables with defaults', () async {
    expect(db.schemaVersion, 1);
    final pid = await addPerson('Ramesh');
    final lid = await addLoan(pid);
    final loan = await (db.select(db.loans)..where((l) => l.id.equals(lid))).getSingle();
    expect(loan.rateMode, 'MONTHLY_RUPEES');
    expect(loan.interestType, 'SIMPLE');
    expect(loan.compoundFrequency, 'YEARLY');
    expect(loan.compoundExemption, isFalse);
    expect(loan.rounding, 'NONE');
    expect(loan.status, 'ACTIVE');
    expect(loan.settledDate, isNull);
    expect(loan.originalPrincipalPaise, 50000000);
  });

  test('Devanagari names round-trip unchanged', () async {
    const name = 'नवीन कुमार मेघीपुर';
    final id = await addPerson(name);
    final row = await (db.select(db.persons)..where((p) => p.id.equals(id))).getSingle();
    expect(row.name, name);
    final found = await (db.select(db.persons)..where((p) => p.name.like('%कुमार%'))).get();
    expect(found.single.id, id);
  });

  test('deleting a loan cascades to its payments; logs are kept', () async {
    final pid = await addPerson('Suresh');
    final lid = await addLoan(pid);
    await db.into(db.payments).insert(PaymentsCompanion.insert(
          loanId: lid,
          date: '2018-01-01',
          amountPaise: 2000000,
          createdAt: 0,
        ));
    await db.into(db.transactionLogs).insert(TransactionLogsCompanion.insert(
          timestamp: 0,
          personId: pid,
          loanId: Value(lid),
          type: 'LOAN_CREATED',
        ));
    await (db.delete(db.loans)..where((l) => l.id.equals(lid))).go();
    expect(await db.select(db.payments).get(), isEmpty);
    expect((await db.select(db.transactionLogs).get()).length, 1);
  });

  test('foreign keys are enforced', () async {
    expect(
      () => db.into(db.payments).insert(PaymentsCompanion.insert(
            loanId: 999,
            date: '2018-01-01',
            amountPaise: 1,
            createdAt: 0,
          )),
      throwsA(isA<SqliteException>()),
    );
  });

  test('settings are key/value with upsert', () async {
    await db.into(db.appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: 'rounding', value: 'NONE'));
    await db.into(db.appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: 'rounding', value: 'RUPEE_1'));
    final rows = await db.select(db.appSettings).get();
    expect(rows.single.value, 'RUPEE_1');
  });
}
