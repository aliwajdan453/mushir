import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/ai_sessions_database.dart';
import '../../../core/database/app_database.dart';
import '../../onboarding/view_models/onboarding.dart';
import '../../titles/repo/title_repository.dart';
import '../models/backup_data.dart';

class BackupRepository {
  BackupRepository(this._titles, this._marks, this._ai);

  final TitleRepository _titles;
  final AppDatabase _marks;
  final AiSessionsDatabase _ai;

  Future<BackupData> collect({DateTime? now}) async {
    final rows =
        await (_marks.select(_marks.userMarks)..orderBy([
              (m) => OrderingTerm.asc(m.type),
              (m) => OrderingTerm.asc(m.titleId),
            ]))
            .get();
    final names = await _catalogNames();
    final done = await _titles.readState(onboardingFlag) != null;
    return BackupData(
      exportedAt: now ?? DateTime.now(),
      marks: [
        for (final row in rows)
          BackupMark(
            id: row.titleId,
            type: row.type,
            watched: row.watched,
            rating: row.rating,
            notInterested: row.notInterested,
            favorite: row.favorite,
            watchlisted: row.watchlisted,
            review: row.review,
            watchedAt: row.watchedAt,
            updatedAt: row.updatedAt,
            title: names[(row.titleId, row.type)]?.$1,
            year: names[(row.titleId, row.type)]?.$2,
          ),
      ],
      onboardingDone: done,
      sessions: await _collectSessions(),
    );
  }

  Future<Map<(int, String), (String, int?)>> _catalogNames() async {
    final rows = await _marks
        .customSelect(
          'SELECT t.id, t.type, t.title, t.year FROM user_marks m '
          'JOIN catalog.titles t ON t.id = m.title_id AND t.type = m.type',
        )
        .get();
    return {
      for (final row in rows)
        (row.read<int>('id'), row.read<String>('type')): (
          row.read<String>('title'),
          row.read<int?>('year'),
        ),
    };
  }

  Future<List<BackupSession>> _collectSessions() async {
    final sessions = await (_ai.select(
      _ai.aiSessions,
    )..orderBy([(s) => OrderingTerm.asc(s.startedAt)])).get();
    final turns = await (_ai.select(
      _ai.aiTurns,
    )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();
    final bySession = <int, List<BackupTurn>>{};
    for (final t in turns) {
      bySession
          .putIfAbsent(t.sessionId, () => [])
          .add(
            BackupTurn(
              createdAt: t.createdAt,
              mediaType: t.mediaType,
              request: t.request,
              actions: t.actions,
              prompt: t.prompt,
              contextTitles: _decodeContext(t.contextTitles),
              reply: t.reply,
              status: t.status,
              error: t.error,
              maxOutputTokens: t.maxOutputTokens,
              randomSeed: t.randomSeed,
              inputTokens: t.inputTokens,
              outputTokens: t.outputTokens,
              tokensEstimated: t.tokensEstimated,
              ttftMs: t.ttftMs,
              durationMs: t.durationMs,
              memoryPeakBytes: t.memoryPeakBytes,
            ),
          );
    }
    return [
      for (final s in sessions)
        BackupSession(
          uid: s.uid,
          startedAt: s.startedAt,
          endedAt: s.endedAt,
          endReason: s.endReason,
          modelId: s.modelId,
          modelFile: s.modelFile,
          modelSizeBytes: s.modelSizeBytes,
          requestedBackend: s.requestedBackend,
          activeBackend: s.activeBackend,
          contextTokens: s.contextTokens,
          downloadMs: s.downloadMs,
          loadMs: s.loadMs,
          platform: s.platform,
          osVersion: s.osVersion,
          memoryBeforeBytes: s.memoryBeforeBytes,
          memoryLoadedBytes: s.memoryLoadedBytes,
          memoryAfterUnloadBytes: s.memoryAfterUnloadBytes,
          error: s.error,
          turns: bySession[s.id] ?? const [],
        ),
    ];
  }

  Object? _decodeContext(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return text;
    }
  }

  /// Writes the validated file into both databases or neither.
  Future<BackupResult> apply(
    BackupData data, {
    bool forceOnboardingDone = false,
  }) async {
    late BackupResult result;
    // Drift zones hold one transaction each, so the sessions run in their own
    // transaction inside the marks one: a failure there rolls both back.
    await _marks.transaction(() async {
      final changed = await _titles.mergeMarks([
        for (final m in data.marks)
          UserMark(
            titleId: m.id,
            type: m.type,
            watched: m.watched,
            rating: m.rating,
            notInterested: m.notInterested,
            favorite: m.favorite,
            watchlisted: m.watchlisted,
            review: m.review,
            watchedAt: m.watchedAt,
            updatedAt: m.updatedAt,
          ),
      ]);
      var flagSet = false;
      if ((data.onboardingDone || forceOnboardingDone) &&
          await _titles.readState(onboardingFlag) == null) {
        await _titles.writeState(onboardingFlag, '1');
        flagSet = true;
      }
      final added = await _ai.transaction(() => _insertSessions(data.sessions));
      result = BackupResult(
        changedMarks: changed,
        sessions: added,
        onboardingSet: flagSet,
      );
    });
    return result;
  }

  Future<int> _insertSessions(List<BackupSession> sessions) async {
    final known = {
      for (final row in await _ai.select(_ai.aiSessions).get()) row.uid,
    };
    var added = 0;
    for (final s in sessions) {
      if (!known.add(s.uid)) continue;
      final id = await _ai
          .into(_ai.aiSessions)
          .insert(
            AiSessionsCompanion.insert(
              uid: s.uid,
              startedAt: s.startedAt,
              endedAt: Value(s.endedAt),
              endReason: Value(s.endReason),
              modelId: s.modelId,
              modelFile: s.modelFile,
              modelSizeBytes: s.modelSizeBytes,
              requestedBackend: s.requestedBackend,
              activeBackend: Value(s.activeBackend),
              contextTokens: Value(s.contextTokens),
              downloadMs: Value(s.downloadMs),
              loadMs: Value(s.loadMs),
              platform: s.platform,
              osVersion: s.osVersion,
              memoryBeforeBytes: Value(s.memoryBeforeBytes),
              memoryLoadedBytes: Value(s.memoryLoadedBytes),
              memoryAfterUnloadBytes: Value(s.memoryAfterUnloadBytes),
              error: Value(s.error),
            ),
          );
      await _ai.batch(
        (batch) => batch.insertAll(_ai.aiTurns, [
          for (final t in s.turns)
            AiTurnsCompanion.insert(
              sessionId: id,
              createdAt: t.createdAt,
              mediaType: t.mediaType,
              request: Value(t.request),
              actions: Value(t.actions),
              prompt: t.prompt,
              contextTitles: jsonEncode(t.contextTitles),
              reply: Value(t.reply),
              status: t.status,
              error: Value(t.error),
              maxOutputTokens: t.maxOutputTokens,
              randomSeed: Value(t.randomSeed),
              inputTokens: Value(t.inputTokens),
              outputTokens: Value(t.outputTokens),
              tokensEstimated: Value(t.tokensEstimated),
              ttftMs: Value(t.ttftMs),
              durationMs: Value(t.durationMs),
              memoryPeakBytes: Value(t.memoryPeakBytes),
            ),
        ]),
      );
      added++;
    }
    return added;
  }
}
