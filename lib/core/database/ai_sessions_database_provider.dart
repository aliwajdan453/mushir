import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'ai_sessions_database.dart';

part '../../generated/core/database/ai_sessions_database_provider.g.dart';

@Riverpod(keepAlive: true)
Future<AiSessionsDatabase> aiSessionsDatabase(Ref ref) async {
  final documents = await getApplicationDocumentsDirectory();
  final db = AiSessionsDatabase.open(
    p.join(documents.path, 'ai_sessions.sqlite'),
  );
  ref.onDispose(db.close);
  return db;
}
