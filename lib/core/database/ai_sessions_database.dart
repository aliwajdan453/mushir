import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part '../../generated/core/database/ai_sessions_database.g.dart';

/// One chat on a loaded model. Raw values only; derived numbers are computed.
class AiSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().unique()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get endReason => text().nullable()();
  TextColumn get modelId => text()();
  TextColumn get modelFile => text()();
  IntColumn get modelSizeBytes => integer()();
  TextColumn get requestedBackend => text()();
  TextColumn get activeBackend => text().nullable()();
  IntColumn get contextTokens => integer().withDefault(const Constant(0))();
  IntColumn get downloadMs => integer().nullable()();
  IntColumn get loadMs => integer().nullable()();
  TextColumn get platform => text()();
  TextColumn get osVersion => text()();
  IntColumn get memoryBeforeBytes => integer().nullable()();
  IntColumn get memoryLoadedBytes => integer().nullable()();
  IntColumn get memoryAfterUnloadBytes => integer().nullable()();
  TextColumn get error => text().nullable()();
}

@TableIndex(name: 'ai_turns_session', columns: {#sessionId})
class AiTurns extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(AiSessions, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get mediaType => text()();
  TextColumn get request => text().nullable()();
  TextColumn get actions => text().nullable()();
  TextColumn get prompt => text()();
  TextColumn get contextTitles => text()();
  TextColumn get reply => text().withDefault(const Constant(''))();
  TextColumn get status => text()();
  TextColumn get error => text().nullable()();
  IntColumn get maxOutputTokens => integer()();
  IntColumn get randomSeed => integer().nullable()();
  IntColumn get inputTokens => integer().nullable()();
  IntColumn get outputTokens => integer().nullable()();
  BoolColumn get tokensEstimated =>
      boolean().withDefault(const Constant(false))();
  IntColumn get ttftMs => integer().nullable()();
  IntColumn get durationMs => integer().nullable()();
  IntColumn get memoryPeakBytes => integer().nullable()();
}

@DriftDatabase(tables: [AiSessions, AiTurns])
class AiSessionsDatabase extends _$AiSessionsDatabase {
  AiSessionsDatabase(super.executor);

  factory AiSessionsDatabase.open(String path) => AiSessionsDatabase(
    NativeDatabase.createInBackground(
      File(path),
      setup: (raw) => raw.execute('PRAGMA journal_mode = WAL'),
    ),
  );

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.addColumn(aiTurns, aiTurns.request);
      if (from < 3) await m.createIndex(aiTurnsSession);
      if (from < 4) await m.addColumn(aiTurns, aiTurns.actions);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
