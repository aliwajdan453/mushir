import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

part '../../generated/core/database/app_database.g.dart';

class UserMarks extends Table {
  IntColumn get titleId => integer()();
  TextColumn get type => text()();
  BoolColumn get watched => boolean().withDefault(const Constant(false))();
  IntColumn get rating => integer().nullable()();
  BoolColumn get notInterested =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get watchedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {titleId, type};
}

class AppState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [UserMarks, AppState])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Opens the writable user database with the read-only catalog attached as
  /// `catalog`.
  factory AppDatabase.open({
    required String userPath,
    required String catalogPath,
  }) => AppDatabase(
    NativeDatabase.createInBackground(
      File(userPath),
      setup: (raw) => attachCatalog(raw, catalogPath),
    ),
  );

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(appState);
        await m.addColumn(userMarks, userMarks.watchedAt);
        await m.addColumn(userMarks, userMarks.updatedAt);
        // v1 held a copy of the trending titles; the catalog replaces it.
        await customStatement('DROP TABLE IF EXISTS titles');
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

/// Attaches the catalog as schema `catalog`. URI filenames (`mode=ro`) are not
/// enabled in the bundled SQLite, so the app relies on never writing to it.
void attachCatalog(Database raw, String catalogPath) {
  raw.execute('ATTACH DATABASE ? AS catalog', [catalogPath]);
}
