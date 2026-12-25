import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:movies_app/data/app_database.dart';
import 'package:movies_app/data/catalog_installer.dart';
import 'package:movies_app/data/title_repository.dart';
import 'package:movies_app/providers/catalog_install.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../generated/providers/app_providers.g.dart';

@Riverpod(keepAlive: true)
Future<CatalogInstaller> catalogInstaller(Ref ref) async => CatalogInstaller(
  directory: await getApplicationSupportDirectory(),
  // load() does not cache, so the 8 MB parts are freed after each copy.
  loadAsset: rootBundle.load,
);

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

@Riverpod(keepAlive: true)
Future<TitleRepository> titleRepository(Ref ref) async =>
    TitleRepository(await ref.watch(appDatabaseProvider.future));
