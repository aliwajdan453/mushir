import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/models/model_fit.dart';

const _gib = 1 << 30;

LlmModelInfo _m(String id, int size) =>
    LlmModelInfo(id: id, name: id, sizeBytes: size, file: '$id.bin');

int? _gb(double gib) => ramGb((gib * _gib).round());

void main() {
  final real = [
    _m('lfm2.5-350m', 300),
    _m('qwen3-0.6b', 600),
    _m('qwen3.5-0.8b', 800),
    _m('gemma-4-e2b-it', 2000),
  ];

  group('ramGb and recommendation', () {
    test('rounds up', () {
      expect(_gb(2.8), 3);
      expect(_gb(3.56), 4);
      expect(_gb(5.5), 6);
      expect(_gb(7.4), 8);
      expect(_gb(11), 11);
      expect(ramGb(null), isNull);
    });

    test('recommends by tier', () {
      expect(recommendedModelId(real, _gb(2.8)), 'lfm2.5-350m');
      expect(recommendedModelId(real, _gb(3.56)), 'lfm2.5-350m');
      expect(recommendedModelId(real, _gb(5.5)), 'qwen3.5-0.8b');
      expect(recommendedModelId(real, 5), 'lfm2.5-350m');
      expect(recommendedModelId(real, _gb(7.4)), 'qwen3.5-0.8b');
      expect(recommendedModelId(real, _gb(11)), 'qwen3.5-0.8b');
      expect(recommendedModelId(real, null), 'lfm2.5-350m');
    });

    test('falls back to first model when id is absent', () {
      expect(recommendedModelId([_m('a', 1), _m('b', 2)], 4), 'a');
    });
  });

  group('tooBig', () {
    test('uses minimums, unknown ram and unknown id never too big', () {
      expect(tooBig('qwen3-0.6b', 3), isTrue);
      expect(tooBig('qwen3-0.6b', 4), isFalse);
      expect(tooBig('gemma-4-e2b-it', 7), isTrue);
      expect(tooBig('gemma-4-e2b-it', null), isFalse);
      expect(tooBig('zzz', 1), isFalse);
    });
  });

  group('preselectedModelId', () {
    test('none downloaded gives recommended', () {
      expect(preselectedModelId(real, {}, 4), 'lfm2.5-350m');
    });

    test('one downloaded that fits wins', () {
      expect(preselectedModelId(real, {'lfm2.5-350m'}, 8), 'lfm2.5-350m');
    });

    test('several: recommended wins, else largest', () {
      expect(
        preselectedModelId(real, {'lfm2.5-350m', 'qwen3.5-0.8b'}, 6),
        'qwen3.5-0.8b',
      );
      final models = [_m('a', 10), _m('b', 30), _m('c', 20)];
      expect(preselectedModelId(models, {'b', 'c'}, 4), 'b');
    });

    test('too-big downloads never win', () {
      expect(
        preselectedModelId(real, {'qwen3.5-0.8b', 'gemma-4-e2b-it'}, 3),
        'lfm2.5-350m',
      );
    });

    test('gemma is never preselected', () {
      expect(preselectedModelId(real, {'gemma-4-e2b-it'}, 11), 'qwen3.5-0.8b');
      expect(preselectedModelId(real, {'gemma-4-e2b-it'}, null), 'lfm2.5-350m');
    });

    test('injected minimums apply to fake ids', () {
      final models = [_m('a', 10), _m('b', 30)];
      expect(preselectedModelId(models, {'b'}, 2, minGb: {'b': 4}), 'a');
    });
  });

  group('androidGpuAllowed', () {
    test('only the small model with known ram of 4 GB or more', () {
      expect(androidGpuAllowed('lfm2.5-350m', _gb(2.8)), isFalse);
      expect(androidGpuAllowed('lfm2.5-350m', _gb(3.56)), isTrue);
      expect(androidGpuAllowed('lfm2.5-350m', _gb(7.4)), isTrue);
      expect(androidGpuAllowed('lfm2.5-350m', null), isFalse);
      expect(androidGpuAllowed('qwen3-0.6b', _gb(7.4)), isFalse);
    });
  });

  group('storage', () {
    final model = _m('a', 1000);
    const need = 1000 + 500 * 1000 * 1000;

    test('one byte short, exact, unknown', () {
      expect(bytesNeeded(model), need);
      expect(storageShortfall(model, need - 1), 1);
      expect(storageShortfall(model, need), 0);
      expect(storageShortfall(model, null), 0);
    });
  });
}
