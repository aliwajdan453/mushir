import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/database/ai_sessions_database_provider.dart';
import '../models/session_stats.dart';
import '../repo/ai_session_repository.dart';

part '../../../generated/modules/ask_ai/providers/ai_session_providers.g.dart';

@Riverpod(keepAlive: true)
Future<AiSessionRepository> aiSessionRepository(Ref ref) async {
  final repo = AiSessionRepository(
    await ref.watch(aiSessionsDatabaseProvider.future),
  );
  await repo.recoverInterrupted();
  return repo;
}

@riverpod
Future<List<SessionRecord>> aiSessionList(Ref ref) async =>
    (await ref.watch(aiSessionRepositoryProvider.future)).sessions();

@riverpod
Future<SessionRecord?> aiSessionDetail(Ref ref, int id) async =>
    (await ref.watch(aiSessionRepositoryProvider.future)).session(id);
