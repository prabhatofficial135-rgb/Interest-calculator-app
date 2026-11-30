import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

const databaseFileName = 'byaj_book.sqlite';

/// Opens the on-device SQLite database (app documents directory). Offline only.
QueryExecutor openAppDatabaseConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$databaseFileName');
    return NativeDatabase.createInBackground(
      file,
      setup: (db) {
        // Android apps cannot use /tmp; keep temp structures in memory.
        db.execute('PRAGMA temp_store = MEMORY');
        db.execute('PRAGMA foreign_keys = ON');
      },
    );
  });
}
