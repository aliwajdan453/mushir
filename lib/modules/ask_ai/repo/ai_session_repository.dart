import 'package:drift/drift.dart';

import '../../../core/database/ai_sessions_database.dart';
import '../models/session_stats.dart';

class AiSessionRepository {
  AiSessionRepository(this._db);

  final AiSessionsDatabase _db;

  /// Run once per launch, before the first new session is written.
  Future<void> recoverInterrupted() async {
    await (_db.update(
      _db.aiTurns,
    )..where((t) => t.status.equals(TurnStatus.running))).write(
      const AiTurnsCompanion(
        status: Value(TurnStatus.failed),
        error: Value('The app closed before the reply finished.'),
      ),
    );
    await (_db.update(_db.aiSessions)..where((s) => s.endedAt.isNull())).write(
      const AiSessionsCompanion(endReason: Value(EndReason.interrupted)),
    );
  }

  Future<int> startSession(AiSessionsCompanion session) =>
      _db.into(_db.aiSessions).insert(session);

  Future<void> updateSession(int id, AiSessionsCompanion changes) =>
      (_db.update(
        _db.aiSessions,
      )..where((s) => s.id.equals(id))).write(changes);

  Future<void> deleteSession(int id) =>
      (_db.delete(_db.aiSessions)..where((s) => s.id.equals(id))).go();

  Future<int> startTurn(AiTurnsCompanion turn) =>
      _db.into(_db.aiTurns).insert(turn);

  Future<void> updateTurn(int id, AiTurnsCompanion changes) =>
      (_db.update(_db.aiTurns)..where((t) => t.id.equals(id))).write(changes);

  Future<List<SessionRecord>> sessions() async {
    final sessions = await (_db.select(
      _db.aiSessions,
    )..orderBy([(s) => OrderingTerm.desc(s.startedAt)])).get();
    final turns = await (_db.select(
      _db.aiTurns,
    )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();
    final bySession = <int, List<AiTurn>>{};
    for (final turn in turns) {
      bySession.putIfAbsent(turn.sessionId, () => []).add(turn);
    }
    return [
      for (final session in sessions)
        SessionRecord(session, bySession[session.id] ?? const []),
    ];
  }

  Future<SessionRecord?> session(int id) async {
    final session = await (_db.select(
      _db.aiSessions,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
    if (session == null) return null;
    final turns =
        await (_db.select(_db.aiTurns)
              ..where((t) => t.sessionId.equals(id))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();
    return SessionRecord(session, turns);
  }
}
