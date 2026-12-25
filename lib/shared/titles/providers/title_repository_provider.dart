import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/database/app_database_provider.dart';
import '../repo/title_repository.dart';

part '../../../generated/shared/titles/providers/title_repository_provider.g.dart';

@Riverpod(keepAlive: true)
Future<TitleRepository> titleRepository(Ref ref) async =>
    TitleRepository(await ref.watch(appDatabaseProvider.future));
