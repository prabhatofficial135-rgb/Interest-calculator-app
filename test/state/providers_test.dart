import 'package:byaj_book/data/db/database.dart';
import 'package:byaj_book/data/security/pin_store.dart';
import 'package:byaj_book/domain/clock.dart';
import 'package:byaj_book/domain/entities.dart';
import 'package:byaj_book/domain/local_date.dart';
import 'package:byaj_book/domain/models.dart';
import 'package:byaj_book/domain/rational.dart';
import 'package:byaj_book/state/providers.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class MutableClock extends Clock {
  DateTime value;
  MutableClock(this.value);
  @override
  DateTime now() => value;
}

Future<void> waitFor(bool Function() condition) async {
  for (var i = 0; i < 200; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('condition not met');
}

void main() {
  late AppDatabase db;
  late MutableClock clock;
  late ProviderContainer container;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    clock = MutableClock(DateTime(2018, 1, 1, 9));
    container = ProviderContainer.test(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
      ],
      retry: (_, _) => null,
    );
  });
  tearDown(() => db.close());

  test('ledgerViewProvider recomputes after repository writes and day changes', () async {
    container.listen(ledgerViewProvider, (_, _) {});
    await container.read(ledgerDataProvider.future);
    expect(container.read(ledgerViewProvider).value!.loans, isEmpty);

    final repo = container.read(ledgerRepositoryProvider);
    final pid = await repo.addPerson(name: 'Ramesh');
    final lid = await repo.createLoan(LoanDraft(
      personId: pid,
      direction: LoanDirection.lend,
      originalPrincipalPaise: 50000000,
      startDate: LocalDate(2017, 1, 1),
      rate: Rational.fromInt(2),
    ));
    await repo.addPayment(lid, PaymentDraft(date: LocalDate(2018, 1, 1), amountPaise: 2000000));

    await waitFor(() => container.read(loanViewProvider(lid))?.payments.length == 1);
    var v = container.read(loanViewProvider(lid))!;
    expect(v.totalPayablePaise, 60000000); // principal 5,00,000 + pending 1,00,000, nothing accrued yet
    expect(container.read(personSummaryProvider(pid))!.lend.totalPaise, 60000000);

    // A year later the app resumes: today refreshes and interest accrues.
    clock.value = DateTime(2019, 1, 1, 9);
    container.read(todayProvider.notifier).refresh();
    expect(container.read(todayProvider), LocalDate(2019, 1, 1));
    v = container.read(loanViewProvider(lid))!;
    expect(v.currentAccruedPaise, 12000000);
    expect(v.totalPayablePaise, 72000000);
    expect(container.read(ledgerViewProvider).value!.netPaise, 72000000);
  });

  test('logsProvider streams TransactionLog newest first', () async {
    container.listen(logsProvider, (_, _) {});
    await container.read(logsProvider.future);
    final repo = container.read(ledgerRepositoryProvider);
    final pid = await repo.addPerson(name: 'A');
    final lid = await repo.createLoan(LoanDraft(
      personId: pid,
      direction: LoanDirection.borrow,
      originalPrincipalPaise: 100,
      startDate: LocalDate(2017, 1, 1),
      rate: Rational.fromInt(2),
    ));
    await repo.settleLoan(lid, LocalDate(2017, 6, 1));
    await waitFor(() => (container.read(logsProvider).value?.length ?? 0) == 2);
    expect(container.read(logsProvider).value!.map((l) => l.type).toList(),
        [TransactionType.loanSettled, TransactionType.loanCreated]);
  });

  test('settings and PIN providers', () async {
    container.listen(settingsProvider, (_, _) {});
    await container.read(settingsProvider.future);
    expect(container.read(currentSettingsProvider).language, 'en');
    await container.read(settingsRepositoryProvider).setLanguage('hi');
    await container.read(settingsRepositoryProvider).setRounding(Rounding.tenRupees);
    await waitFor(() => container.read(currentSettingsProvider).language == 'hi');
    expect(container.read(currentSettingsProvider).defaultRounding, Rounding.tenRupees);

    expect(await container.read(hasPinProvider.future), isFalse);
    final pins = container.read(pinStoreProvider);
    expect(() => pins.setPin('12a4'), throwsArgumentError);
    await pins.setPin('1234');
    container.invalidate(hasPinProvider);
    expect(await container.read(hasPinProvider.future), isTrue);
    expect(await pins.verify('1234'), isTrue);
    expect(await pins.verify('0000'), isFalse);
  });
}
