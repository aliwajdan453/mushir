import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../catalog/catalog_install_provider.dart';
import 'app_database.dart';

part '../../generated/core/database/app_database_provider.g.dart';

@Riverpod(keepAlive: true)
Future<AppDatabase> appDatabase(Ref ref) async {
  // Rebuild after a failed install is retried with ref.invalidate.
  ref.watch(catalogInstallProvider.select((s) => s.hasError));
  final installer = await ref.watch(catalogInstallerProvider.future);
  await installer.ensureInstalled();
  final documents = await getApplicationDocumentsDirectory();
  final db = AppDatabase.open(
    userPath: p.join(documents.path, 'movies.sqlite'),
    catalogPath: installer.catalogFile.path,
  );
  ref.onDispose(db.close);
  return db;
}
