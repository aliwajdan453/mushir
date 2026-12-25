import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Copies the bundled, split catalog database to disk.
///
/// Parts are appended one at a time so the whole file is never in memory. An
/// interrupted install leaves only `catalog.db.part`, which the next launch
/// discards and rebuilds; `catalog.db` appears only by atomic rename.
class CatalogInstaller {
  CatalogInstaller({
    required this.directory,
    required this.loadAsset,
    this.assetDir = 'assets/catalog',
  });

  final Directory directory;
  final Future<ByteData> Function(String key) loadAsset;
  final String assetDir;

  /// 0..1 while installing.
  final progress = ValueNotifier<double>(0);

  Future<void>? _running;

  File get catalogFile => File(p.join(directory.path, 'catalog.db'));
  File get _partial => File(p.join(directory.path, 'catalog.db.part'));
  File get _versionFile => File(p.join(directory.path, 'catalog.version'));

  /// Installs when needed. Concurrent callers share one run; a failed run is
  /// forgotten so the next call retries.
  Future<void> ensureInstalled() {
    return _running ??= _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    final manifest = await _manifest();
    if (await _isCurrent(manifest)) {
      progress.value = 1;
      return;
    }
    progress.value = 0;
    await directory.create(recursive: true);
    if (await _partial.exists()) await _partial.delete();

    final out = await _partial.open(mode: FileMode.write);
    try {
      for (var i = 0; i < manifest.parts; i++) {
        final data = await loadAsset('$assetDir/${_partName(i)}');
        await out.writeFrom(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        progress.value = (i + 1) / manifest.parts;
      }
      await out.flush();
    } finally {
      await out.close();
    }

    final written = await _partial.length();
    if (written != manifest.bytes) {
      await _partial.delete();
      throw FileSystemException(
        'Catalog is $written bytes, expected ${manifest.bytes}',
        _partial.path,
      );
    }
    await _partial.rename(catalogFile.path);
    final tmpVersion = File('${_versionFile.path}.tmp');
    await tmpVersion.writeAsString(manifest.version, flush: true);
    await tmpVersion.rename(_versionFile.path);
  }

  Future<bool> _isCurrent(_Manifest manifest) async {
    if (!await _versionFile.exists() || !await catalogFile.exists()) {
      return false;
    }
    return await _versionFile.readAsString() == manifest.version &&
        await catalogFile.length() == manifest.bytes;
  }

  Future<_Manifest> _manifest() async {
    final raw = await loadAsset('$assetDir/manifest.json');
    final json = jsonDecode(
      utf8.decode(raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes)),
    ) as Map<String, dynamic>;
    return _Manifest(
      version: json['version'] as String,
      bytes: json['bytes'] as int,
      parts: json['parts'] as int,
    );
  }
}

String _partName(int index) => 'part-${index.toString().padLeft(3, '0')}.bin';

class _Manifest {
  const _Manifest({
    required this.version,
    required this.bytes,
    required this.parts,
  });

  final String version;
  final int bytes;
  final int parts;
}
