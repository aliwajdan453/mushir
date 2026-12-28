import 'dart:async';

import '../../../core/device/network_info.dart';
import '../models/llm_types.dart';
import 'llm_runtime.dart';

const _retryDelays = [
  Duration(seconds: 2),
  Duration(seconds: 5),
  Duration(seconds: 10),
];

/// Downloads a model on Wi-Fi only, waiting for it and retrying short failures.
class ModelInstaller {
  ModelInstaller(
    this._runtime,
    this._network, {
    this.retryDelays = _retryDelays,
  });

  final LlmRuntime _runtime;
  final NetworkInfo _network;
  final List<Duration> retryDelays;
  _Run? _run;

  /// Throws [LlmDownloadCancelled], or [LlmDownloadFailed] when it is final.
  Future<void> install(
    String modelId, {
    required void Function(int percent) onProgress,
    required void Function(bool waiting) onWaitingForWifi,
  }) async {
    final run = _run = _Run(onWaitingForWifi);
    // Subscribed before the first read so a change in between is not lost.
    final changes = _network.wifiChanges.listen(
      run.wifiChanged,
      onError: (Object _) {
        // A broken feed keeps the last known answer; the native rule still holds.
      },
    );
    try {
      if (await _runtime.isInstalled(modelId)) {
        run.checkCancelled();
        await _runtime.install(modelId, onProgress);
        return;
      }
      final first = await _network.onWifi();
      if (!run.seen) run.wifiChanged(first);
      run.checkCancelled();
      var retries = 0;
      var best = 0;
      var bestAtFailure = 0;
      while (true) {
        while (!run.onWifi) {
          await run.sleep();
        }
        try {
          await _runtime.install(modelId, (percent) {
            if (percent > best) best = percent;
            onProgress(percent);
          });
          return;
        } on LlmDownloadFailed catch (error) {
          run.checkCancelled();
          if (!error.retryable) rethrow;
          if (best > bestAtFailure) {
            bestAtFailure = best;
            retries = 0;
          }
          // Off Wi-Fi the failure is the pause; waiting does not use a try.
          if (!run.onWifi) continue;
          if (retries >= retryDelays.length) rethrow;
          final timedOut = await run.sleep(retryDelays[retries++]);
          if (!timedOut) retries--;
        }
      }
    } finally {
      unawaited(changes.cancel());
      run.close();
      if (_run == run) _run = null;
    }
  }

  void cancel() {
    _run?.cancel();
    _runtime.cancelInstall();
  }
}

class _Run {
  _Run(this._report);

  final void Function(bool waiting) _report;
  var onWifi = true;
  var seen = false;
  var _cancelled = false;
  var _closed = false;
  var _waiting = false;
  Completer<void>? _wake;

  void wifiChanged(bool wifi) {
    if (_closed) return;
    seen = true;
    onWifi = wifi;
    if (_waiting == wifi) {
      _waiting = !wifi;
      _report(_waiting);
    }
    _ring();
  }

  void _ring() {
    final wake = _wake;
    _wake = null;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  void checkCancelled() {
    if (_cancelled) throw const LlmDownloadCancelled();
  }

  /// Waits for a Wi-Fi change or [delay]; true when the delay ran out.
  Future<bool> sleep([Duration? delay]) async {
    checkCancelled();
    final wake = _wake = Completer<void>();
    var timedOut = false;
    final timer = delay == null
        ? null
        : Timer(delay, () {
            timedOut = true;
            if (!wake.isCompleted) wake.complete();
          });
    try {
      await wake.future;
    } finally {
      timer?.cancel();
      if (_wake == wake) _wake = null;
    }
    checkCancelled();
    return timedOut;
  }

  void cancel() {
    _cancelled = true;
    _ring();
  }

  void close() {
    _closed = true;
    if (_waiting) _report(false);
    _waiting = false;
  }
}
