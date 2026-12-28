import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_labels.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/models/model_fit.dart';

const _gib = 1 << 30;

LlmModelInfo _m(String id, int size) =>
    LlmModelInfo(id: id, name: id, sizeBytes: size, file: '$id.bin');

int? _gb(double gib) => ramGb((gib * _gib).round());

void main() {
  final real = [
    _m('qwen3-0.6b', 345),
    _m('qwen2.5-1.5b-instruct', 1600),
    _m('gemma-4-e2b-it', 2600),
    _m('gemma-4-e4b-it', 3700),
    _m('phi-4-mini-instruct', 3900),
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
      expect(recommendedModelId(real, _gb(2.8)), 'qwen3-0.6b');
      expect(recommendedModelId(real, _gb(3.56)), 'qwen3-0.6b');
      expect(recommendedModelId(real, 5), 'qwen3-0.6b');
      expect(recommendedModelId(real, _gb(5.5)), 'qwen2.5-1.5b-instruct');
      expect(recommendedModelId(real, _gb(11)), 'qwen2.5-1.5b-instruct');
      expect(recommendedModelId(real, null), 'qwen3-0.6b');
    });

    test('falls back to first model when id is absent', () {
      expect(recommendedModelId([_m('a', 1), _m('b', 2)], 4), 'a');
    });
  });

  group('tooBig', () {
    test('uses minimums, unknown ram and unknown id never too big', () {
      expect(modelMinRamGb.values, [4, 6, 8, 12, 12]);
      expect(tooBig('qwen3-0.6b', 3), isTrue);
      expect(tooBig('qwen3-0.6b', 4), isFalse);
      expect(tooBig('gemma-4-e2b-it', 7), isTrue);
      expect(tooBig('gemma-4-e4b-it', 11), isTrue);
      expect(tooBig('phi-4-mini-instruct', 12), isFalse);
      expect(tooBig('gemma-4-e2b-it', null), isFalse);
      expect(tooBig('zzz', 1), isFalse);
    });
  });

  group('preselectedModelId', () {
    test('none downloaded gives recommended', () {
      expect(preselectedModelId(real, {}, 4), 'qwen3-0.6b');
      expect(preselectedModelId(real, {}, 8), 'qwen2.5-1.5b-instruct');
    });

    test('one downloaded that fits wins', () {
      expect(preselectedModelId(real, {'qwen3-0.6b'}, 8), 'qwen3-0.6b');
    });

    test('several: recommended wins, else largest', () {
      expect(
        preselectedModelId(real, {'qwen3-0.6b', 'qwen2.5-1.5b-instruct'}, 6),
        'qwen2.5-1.5b-instruct',
      );
      final models = [_m('a', 10), _m('b', 30), _m('c', 20)];
      expect(preselectedModelId(models, {'b', 'c'}, 4), 'b');
    });

    test('too-big downloads never win', () {
      expect(
        preselectedModelId(real, {'qwen2.5-1.5b-instruct'}, 3),
        'qwen3-0.6b',
      );
    });

    test('the three large models are never preselected', () {
      const large = {'gemma-4-e2b-it', 'gemma-4-e4b-it', 'phi-4-mini-instruct'};
      expect(preselectedModelId(real, large, 16), 'qwen2.5-1.5b-instruct');
      expect(preselectedModelId(real, large, null), 'qwen3-0.6b');
    });

    test('injected minimums apply to fake ids', () {
      final models = [_m('a', 10), _m('b', 30)];
      expect(preselectedModelId(models, {'b'}, 2, minGb: {'b': 4}), 'a');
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

  group('modelName', () {
    test('names listed, retired and unknown ids', () {
      final models = [_m('qwen3-0.6b', 1)];
      expect(modelName(models, 'qwen3-0.6b'), 'qwen3-0.6b');
      expect(modelName(models, 'lfm2.5-350m'), 'LFM2.5 350M');
      expect(modelName(models, 'qwen3.5-0.8b'), 'Qwen3.5 0.8B');
      expect(modelName(models, 'zzz'), 'zzz');
      expect(modelOf(models, 'lfm2.5-350m').id, 'qwen3-0.6b');
    });
  });
}
