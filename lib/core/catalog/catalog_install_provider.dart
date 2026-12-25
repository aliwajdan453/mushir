import 'dart:async';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'catalog_install_state.dart';
import 'catalog_installer.dart';

part '../../generated/core/catalog/catalog_install_provider.g.dart';

@Riverpod(keepAlive: true)
Future<CatalogInstaller> catalogInstaller(Ref ref) async => CatalogInstaller(
  directory: await getApplicationSupportDirectory(),
  // load() does not cache, so the 8 MB parts are freed after each copy.
  loadAsset: rootBundle.load,
);

/// Copies the bundled catalog to disk on first launch (and on version change).
/// `ref.invalidate(catalogInstallProvider)` retries after an error.
@Riverpod(keepAlive: true)
Stream<CatalogInstallState> catalogInstall(Ref ref) async* {
  final installer = await ref.watch(catalogInstallerProvider.future);
  final updates = StreamController<CatalogInstallState>();
  void onProgress() => updates.add(
    CatalogInstallState(progress: installer.progress.value, ready: false),
  );
  installer.progress.addListener(onProgress);
  ref.onDispose(() {
    installer.progress.removeListener(onProgress);
    updates.close();
  });

  unawaited(
    installer.ensureInstalled().then(
      (_) {
        updates.add(const CatalogInstallState(progress: 1, ready: true));
        updates.close();
      },
      onError: (Object error, StackTrace stack) {
        updates.addError(error, stack);
        updates.close();
      },
    ),
  );
  yield* updates.stream;
}
