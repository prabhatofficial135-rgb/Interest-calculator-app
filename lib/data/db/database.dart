import 'package:drift/drift.dart';

part 'database.g.dart';

/// Drift schema for Byaj Book.
///
/// Conventions:
///  * Money is stored as INTEGER paise (never REAL).
///  * Calendar dates are stored as TEXT `YYYY-MM-DD` (no timezone drift).
///  * Enums are stored as stable TEXT codes (see `lib/domain/models.dart`).
///  * Rates are stored as exact decimal TEXT (e.g. "2", "1.5").
///  * Derived values (current principal, pending/accrued interest, totals)
///    are NEVER stored; they are recomputed from loans + payments.
///  * `transaction_logs` is append-only (an audit trail, not a source of truth).

@DataClassName('PersonRow')
class Persons extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// Epoch milliseconds.
  IntColumn get createdAt => integer()();
}

@DataClassName('LoanRow')
@TableIndex(name: 'idx_loans_person', columns: {#personId})
class Loans extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get personId => integer().references(Persons, #id)();

  /// LEND | BORROW
  TextColumn get direction => text()();
  IntColumn get originalPrincipalPaise => integer()();

  /// YYYY-MM-DD
  TextColumn get startDate => text()();

  /// Exact decimal string as entered.
  TextColumn get rate => text()();

  /// MONTHLY_RUPEES | ANNUAL_PERCENT
  TextColumn get rateMode => text().withDefault(const Constant('MONTHLY_RUPEES'))();

  /// SIMPLE | COMPOUND
  TextColumn get interestType => text().withDefault(const Constant('SIMPLE'))();

  /// YEARLY | HALF_YEARLY | QUARTERLY | MONTHLY
  TextColumn get compoundFrequency => text().withDefault(const Constant('YEARLY'))();
  BoolColumn get compoundExemption => boolean().withDefault(const Constant(false))();

  /// NONE | RUPEE_1 | RUPEE_10
  TextColumn get rounding => text().withDefault(const Constant('NONE'))();

  /// ACTIVE | SETTLED
  TextColumn get status => text().withDefault(const Constant('ACTIVE'))();

  /// YYYY-MM-DD, set when SETTLED.
  TextColumn get settledDate => text().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get createdAt => integer()();
}

@DataClassName('PaymentRow')
@TableIndex(name: 'idx_payments_loan', columns: {#loanId})
class Payments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get loanId => integer().references(Loans, #id, onDelete: KeyAction.cascade)();

  /// YYYY-MM-DD
  TextColumn get date => text()();
  IntColumn get amountPaise => integer()();

  /// INTEREST_FIRST | PRINCIPAL_ONLY | INTEREST_ONLY
  TextColumn get allocationRule => text().withDefault(const Constant('INTEREST_FIRST'))();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get createdAt => integer()();
}

/// Append-only audit log. No foreign keys so entries survive loan deletion.
@DataClassName('TransactionLogRow')
@TableIndex(name: 'idx_logs_timestamp', columns: {#timestamp})
@TableIndex(name: 'idx_logs_person', columns: {#personId})
@TableIndex(name: 'idx_logs_loan', columns: {#loanId})
class TransactionLogs extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Epoch milliseconds.
  IntColumn get timestamp => integer()();
  IntColumn get personId => integer()();
  IntColumn get loanId => integer().nullable()();
  IntColumn get paymentId => integer().nullable()();

  /// LEND | BORROW of the loan at the time of the event.
  TextColumn get direction => text().nullable()();

  /// LOAN_CREATED | PAYMENT_ADDED | PAYMENT_EDITED | PAYMENT_DELETED |
  /// LOAN_EDITED | LOAN_SETTLED | LOAN_REOPENED | LOAN_DELETED
  TextColumn get type => text()();
  IntColumn get amountPaise => integer().nullable()();
  IntColumn get principalBeforePaise => integer().nullable()();
  IntColumn get pendingBeforePaise => integer().nullable()();
  IntColumn get principalAfterPaise => integer().nullable()();
  IntColumn get pendingAfterPaise => integer().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
}

/// Key/value app settings (default rate mode, rounding, language, ...).
/// The PIN is NOT stored here (it lives in flutter_secure_storage).
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Persons, Loans, Payments, TransactionLogs, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          // Version 1 is the initial schema. Future versions add explicit,
          // step-by-step migrations here, e.g.
          //   if (from < 2) { await m.addColumn(...); }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
