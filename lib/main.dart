import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/l10n.dart';
import 'core/theme.dart';
import 'data/db/connection.dart';
import 'data/db/database.dart';
import 'features/shell/home_shell.dart';
import 'state/providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase(openAppDatabaseConnection());
  runApp(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const ByajBookApp(),
    ),
  );
}

class ByajBookApp extends ConsumerStatefulWidget {
  /// Screen shown under the app shell; tests may replace it.
  final Widget home;
  const ByajBookApp({super.key, this.home = const HomeShell()});

  @override
  ConsumerState<ByajBookApp> createState() => _ByajBookAppState();
}

class _ByajBookAppState extends ConsumerState<ByajBookApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Interest accrues to "today": move the date forward after midnight.
    if (state == AppLifecycleState.resumed) ref.read(todayProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Byaj Book',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('en', 'IN'),
      supportedLocales: const [Locale('en', 'IN')],
      localizationsDelegates: const [S.delegate, ...GlobalMaterialLocalizations.delegates],
      home: widget.home,
    );
  }
}
