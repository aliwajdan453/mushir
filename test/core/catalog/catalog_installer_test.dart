import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/catalog/catalog_installer.dart';

void main() {
  late Directory dir;
  late Map<String, Uint8List> assets;
  var loads = <String>[];
  var failOn = '';

  Future<ByteData> load(String key) async {
    loads.add(key);
    if (key.endsWith(failOn) && failOn.isNotEmpty) throw StateError('boom');
    return ByteData.sublistView(assets[key]!);
  }

  Map<String, Uint8List> bundle(String version, List<List<int>> parts) => {
    'assets/catalog/manifest.json': Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'version': version,
          'bytes': parts.fold<int>(0, (a, b) => a + b.length),
          'parts': parts.length,
        }),
      ),
    ),
    for (var i = 0; i < parts.length; i++)
      'assets/catalog/part-00$i.bin': Uint8List.fromList(parts[i]),
  };

  CatalogInstaller installer() =>
      CatalogInstaller(directory: dir, loadAsset: load);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('installer');
    assets = bundle('v1', [
      [1, 2, 3],
      [4, 5],
      [6],
    ]);
    loads = [];
    failOn = '';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('fresh install assembles parts and reports progress', () async {
    final i = installer();
    final seen = <double>[];
    i.progress.addListener(() => seen.add(i.progress.value));
    await i.ensureInstalled();
    expect(i.catalogFile.readAsBytesSync(), [1, 2, 3, 4, 5, 6]);
    expect(seen.last, 1);
    expect(seen.length, 3);
    expect(File('${dir.path}/catalog.db.part').existsSync(), isFalse);
  });

  test('up to date install loads only the manifest', () async {
    await installer().ensureInstalled();
    loads.clear();
    final again = installer();
    await again.ensureInstalled();
    expect(loads, ['assets/catalog/manifest.json']);
    expect(again.progress.value, 1);
  });

  test('interrupted install leaves no catalog and recovers', () async {
    failOn = 'part-001.bin';
    await expectLater(installer().ensureInstalled(), throwsStateError);
    expect(File('${dir.path}/catalog.db').existsSync(), isFalse);

    // A new process finds the leftover partial file and starts over.
    failOn = '';
    File('${dir.path}/catalog.db.part').writeAsBytesSync([9, 9, 9, 9, 9, 9, 9]);
    final i = installer();
    await i.ensureInstalled();
    expect(i.catalogFile.readAsBytesSync(), [1, 2, 3, 4, 5, 6]);
  });

  test('a failed run can be retried on the same instance', () async {
    final i = installer();
    failOn = 'part-002.bin';
    await expectLater(i.ensureInstalled(), throwsStateError);
    failOn = '';
    await i.ensureInstalled();
    expect(i.catalogFile.lengthSync(), 6);
  });

  test('new version replaces the catalog', () async {
    await installer().ensureInstalled();
    assets = bundle('v2', [
      [7, 7],
      [8],
    ]);
    await installer().ensureInstalled();
    expect(File('${dir.path}/catalog.db').readAsBytesSync(), [7, 7, 8]);
    expect(File('${dir.path}/catalog.version').readAsStringSync(), 'v2');
  });

  test('size mismatch is rejected and nothing is installed', () async {
    assets['assets/catalog/part-002.bin'] = Uint8List.fromList([6, 6, 6]);
    await expectLater(
      installer().ensureInstalled(),
      throwsA(isA<FileSystemException>()),
    );
    expect(File('${dir.path}/catalog.db').existsSync(), isFalse);
  });

  test('concurrent callers share one install', () async {
    final i = installer();
    await Future.wait([i.ensureInstalled(), i.ensureInstalled()]);
    expect(loads.where((k) => k.endsWith('part-000.bin')).length, 1);
  });
}
