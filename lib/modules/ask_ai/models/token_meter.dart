/// Turns the engine's running token totals into per-reply counts.
class TokenMeter {
  var _input = 0;
  var _output = 0;
  var _known = true;

  /// Forget earlier readings, for a new or rebuilt chat.
  void reset() {
    _input = 0;
    _output = 0;
    _known = true;
  }

  /// The totals can no longer be tied to a reply; the next reading only sets
  /// a new baseline and gives no counts.
  void invalidate() => _known = false;

  /// Counts since the last reading; a side that did not grow is null.
  ({int? input, int? output}) take({required int input, required int output}) {
    final inputGain = input - _input;
    final outputGain = output - _output;
    final known = _known;
    _input = input;
    _output = output;
    _known = true;
    if (!known) return (input: null, output: null);
    return (
      input: inputGain > 0 ? inputGain : null,
      output: outputGain > 0 ? outputGain : null,
    );
  }
}
