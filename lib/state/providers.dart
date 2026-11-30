import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/database.dart';
import '../data/repositories/ledger_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/security/pin_store.dart';
import '../domain/clock.dart';
import '../domain/entities.dart';
import '../domain/ledger_view.dart';
import '../domain/local_date.dart';

/// The open database. Must be overridden in `main()` (and in tests).
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final secretStoreProvider = Provider<SecretStore>((ref) => SecureSecretStore());

final pinStoreProvider = Provider<PinStore>((ref) => PinStore(ref.watch(secretStoreProvider)));

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(ref.watch(databaseProvider), clock: ref.watch(clockProvider)),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

/// Today's date. Call `refresh()` when the app resumes so accrual and
/// elapsed time move forward across midnight.
final todayProvider = NotifierProvider<TodayNotifier, LocalDate>(TodayNotifier.new);

class TodayNotifier extends Notifier<LocalDate> {
  @override
  LocalDate build() => ref.watch(clockProvider).today();

  void refresh() {
    final t = ref.read(clockProvider).today();
    if (t != state) state = t;
  }
}

/// Raw persisted data, re-emitted after every write.
final ledgerDataProvider = StreamProvider<LedgerData>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchLedger(),
);

/// Transaction log, newest first.
final logsProvider = StreamProvider<List<LogEntry>>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchLogs(),
);

final settingsProvider = StreamProvider<AppSettingsData>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(),
);

/// Current settings, falling back to defaults while loading.
final currentSettingsProvider = Provider<AppSettingsData>(
  (ref) => ref.watch(settingsProvider).value ?? const AppSettingsData(),
);

/// Fully computed ledger (all derived values recomputed from events).
final ledgerViewProvider = Provider<AsyncValue<LedgerView>>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(ledgerDataProvider).whenData((d) => LedgerView.build(d, today));
});

/// One loan's computed view (null if it no longer exists).
final loanViewProvider = Provider.family<LoanView?, int>(
  (ref, loanId) => ref.watch(ledgerViewProvider).value?.loanById[loanId],
);

/// One person's summary (null if it no longer exists).
final personSummaryProvider = Provider.family<PersonSummary?, int>(
  (ref, personId) => ref.watch(ledgerViewProvider).value?.personSummaries[personId],
);

/// Whether an app PIN is set. Invalidate after changing the PIN.
final hasPinProvider = FutureProvider<bool>((ref) => ref.watch(pinStoreProvider).hasPin());
