import 'package:byaj_book/data/db/database.dart';
import 'package:byaj_book/data/repositories/ledger_repository.dart';
import 'package:byaj_book/data/security/pin_store.dart';
import 'package:byaj_book/domain/clock.dart';
import 'package:byaj_book/domain/entities.dart';
import 'package:byaj_book/domain/local_date.dart';
import 'package:byaj_book/domain/models.dart';
import 'package:byaj_book/domain/rational.dart';
import 'package:byaj_book/main.dart';
import 'package:byaj_book/state/providers.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// UI workflows end to end on an in-memory database with a fixed "today"
/// of 01-Jan-2018 (Test A / Test B dates).
void main() {
  late AppDatabase db;
  final clock = FixedClock(DateTime(2018, 1, 1, 10));

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
  });
  tearDown(() => db.close());

  LedgerRepository repo() => LedgerRepository(db, clock: clock);

  Future<void> settle(WidgetTester tester, [int steps = 12]) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
      ],
      retry: (_, _) => null,
      child: const ByajBookApp(),
    ));
    await settle(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(Key(key));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await settle(tester);
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)).first);
    await settle(tester);
  }

  Finder field(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

  testWidgets('Test A then Test B through the UI: payment preview, save, edit recalculates', (tester) async {
    await tester.runAsync(() async {
      final pid = await repo().addPerson(name: 'Ramesh', phone: '9876543210');
      await repo().createLoan(LoanDraft(
        personId: pid,
        direction: LoanDirection.lend,
        originalPrincipalPaise: 50000000,
        startDate: LocalDate(2017, 1, 1),
        rate: Rational.fromInt(2),
      ));
    });
    await pumpApp(tester);

    // Home: summary + loan card. 5,00,000 + 1,20,000 interest after 1 year.
    expect(find.text('Ramesh'), findsOneWidget);
    expect(find.text('₹6,20,000'), findsWidgets);
    expect(find.text('₹1,20,000'), findsWidgets);
    expect(find.text('1 yr 0 mths 0 days'), findsOneWidget);

    await tester.tap(find.text('Ramesh'));
    await settle(tester);
    expect(find.byKey(const Key('add-payment')), findsOneWidget);

    // Pay ₹20,000 on 01-01-2018: live preview before saving.
    await tapKey(tester, 'add-payment');
    await tester.enterText(field('payment-amount'), '20000');
    await settle(tester, 2);
    expect(find.text('₹20,000 to interest, ₹0 to principal, pending after ₹1,00,000'), findsOneWidget);
    await tapKey(tester, 'payment-save');

    // Principal stays 5,00,000, pending 1,00,000, total 6,00,000.
    expect(find.byKey(const Key('payment-1')), findsOneWidget);
    expect(find.text('₹6,00,000'), findsWidgets);
    expect(find.text('₹1,00,000'), findsWidgets);

    // Edit the payment to ₹1,50,000 (Test B): pending 0, principal 4,70,000.
    await tapKey(tester, 'payment-1');
    await tester.enterText(field('payment-amount'), '150000');
    await settle(tester, 2);
    expect(find.text('₹1,20,000 to interest, ₹30,000 to principal, pending after ₹0'), findsOneWidget);
    await tapKey(tester, 'payment-save');
    expect(find.text('₹4,70,000'), findsWidgets);

    final logs = await tester.runAsync(() => repo().loadLogs());
    expect(logs!.map((l) => l.type), contains(TransactionType.paymentEdited));
    await unmount(tester);
  });

  testWidgets('Calculator: simple interest result and Save to Book with a new person', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'Calculator');

    // Defaults: ₹2 per 100 per month, 01/01/2017 → 01/01/2018.
    await tester.enterText(field('calc-principal'), '500000');
    await settle(tester, 2);
    final result = find.byKey(const Key('calc-result'));
    expect(find.descendant(of: result, matching: find.text('1 yr 0 mths 0 days')), findsOneWidget);
    expect(find.descendant(of: result, matching: find.text('₹1,20,000')), findsOneWidget);
    expect(find.descendant(of: result, matching: find.text('₹6,20,000')), findsOneWidget);

    await tapKey(tester, 'calc-save');
    await tester.enterText(find.byKey(const Key('loan-new-person-name')), 'सुरेश');
    await tapKey(tester, 'loan-save-bottom');

    final data = await tester.runAsync(() => repo().loadLedger());
    expect(data!.persons.single.name, 'सुरेश');
    final loan = data.loans.single;
    expect(loan.originalPrincipalPaise, 50000000);
    expect(loan.startDate, LocalDate(2017, 1, 1));
    expect(loan.terms.rate, Rational.fromInt(2));
    expect(loan.direction, LoanDirection.lend);
    await unmount(tester);
  });

  testWidgets('Book: add person, add lend loan, settle, history', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'Book');
    expect(find.text('No people yet'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton).hitTestable());
    await settle(tester);
    await tester.enterText(find.byKey(const Key('person-name')), 'Asha');
    await tester.enterText(find.byKey(const Key('person-phone')), '9876543210');
    await tapKey(tester, 'person-save');

    // Person ledger opened.
    expect(find.widgetWithText(AppBar, 'Asha'), findsOneWidget);
    await tester.tap(find.byTooltip('Add loan or payment'));
    await settle(tester);
    await tester.tap(find.text('New lend'));
    await settle(tester);

    await tester.enterText(field('loan-principal'), '10000');
    await tapKey(tester, 'loan-save-bottom');

    // Loan detail opened; settle it.
    expect(find.byKey(const Key('add-payment')), findsOneWidget);
    await tapKey(tester, 'settle-reopen');
    await tapKey(tester, 'confirm-settle');
    expect(find.text('Reopen loan'), findsWidgets);
    final addPayment = tester.widget<ButtonStyleButton>(find.byKey(const Key('add-payment')));
    expect(addPayment.onPressed, isNull);

    final data = await tester.runAsync(() => repo().loadLedger());
    expect(data!.loans.single.status, LoanStatus.settled);
    expect(data.loans.single.settledDate, LocalDate(2018, 1, 1));

    // Back to Book, then the global History tab.
    await tester.pageBack();
    await settle(tester);
    await tester.pageBack();
    await settle(tester);
    await tapTab(tester, 'History');
    expect(find.text('Loan settled · Asha'), findsOneWidget);
    expect(find.text('Loan created · Asha'), findsOneWidget);
    await unmount(tester);
  });
}
