import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/database/ai_sessions_database_provider.dart';
import '../../../core/database/app_database_provider.dart';
import '../../titles/providers/title_repository_provider.dart';
import '../repo/backup_files.dart';
import '../repo/backup_repository.dart';

part '../../../generated/shared/backup/providers/backup_providers.g.dart';

@Riverpod(keepAlive: true)
BackupFiles backupFiles(Ref ref) => PluginBackupFiles();

@Riverpod(keepAlive: true)
Future<BackupRepository> backupRepository(Ref ref) async => BackupRepository(
  await ref.watch(titleRepositoryProvider.future),
  await ref.watch(appDatabaseProvider.future),
  await ref.watch(aiSessionsDatabaseProvider.future),
);
