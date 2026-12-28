import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/repo/model_cache.dart';
import 'package:path/path.dart' as p;

void main() {
  test('deletes only the caches of that model', () async {
    final dir = await Directory.systemTemp.createTemp('model_cache');
    addTearDown(() => dir.delete(recursive: true));
    for (final name in [
      'a.litertlm_1_2_mldrift_weight_cache.bin',
      'a.litertlm_1_2.xnnpack_cache',
      'a.litertlm',
      'b.litertlm_1_2.xnnpack_cache',
      'catalog.db',
    ]) {
      await File(p.join(dir.path, name)).create();
    }
    await deleteModelCaches(dir, 'a.litertlm');
    final left = [await for (final entry in dir.list()) p.basename(entry.path)]
      ..sort();
    expect(left, ['a.litertlm', 'b.litertlm_1_2.xnnpack_cache', 'catalog.db']);
  });
}
