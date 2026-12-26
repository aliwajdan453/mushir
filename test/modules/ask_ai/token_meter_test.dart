import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/token_meter.dart';

void main() {
  test('running totals become per-reply counts', () {
    final meter = TokenMeter();
    const input = [434, 465, 495, 531, 561];
    const output = [126, 170, 230, 260, 290];
    final replies = [
      for (var i = 0; i < input.length; i++)
        meter.take(input: input[i], output: output[i]),
    ];
    expect([for (final r in replies) r.output], [126, 44, 60, 30, 30]);
    expect([for (final r in replies) r.input], [434, 31, 30, 36, 30]);
  });

  test('a side that did not grow is null', () {
    final meter = TokenMeter()..take(input: 100, output: 50);
    expect(meter.take(input: 100, output: 40), (input: null, output: null));
  });

  test('reset starts counting from zero again', () {
    final meter = TokenMeter()..take(input: 500, output: 200);
    meter.reset();
    expect(meter.take(input: 40, output: 20), (input: 40, output: 20));
  });

  test('an invalid baseline gives no counts once, then counts again', () {
    final meter = TokenMeter()..take(input: 100, output: 50);
    meter.invalidate();
    expect(meter.take(input: 300, output: 150), (input: null, output: null));
    expect(meter.take(input: 330, output: 180), (input: 30, output: 30));
  });
}
