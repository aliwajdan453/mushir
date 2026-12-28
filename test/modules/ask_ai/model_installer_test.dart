import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/repo/model_installer.dart';

import '../../support/fakes.dart';

typedef _Step = Future<void> Function(void Function(int) progress);

class _Runtime extends FakeLlmRuntime {
  _Runtime() : super(installed: false);

  final steps = <_Step>[];
  var calls = 0;
  var cancelCalls = 0;
  Completer<void> cancelled = Completer<void>();

  @override
  Future<void> install(String modelId, void Function(int percent) onProgress) {
    calls++;
    cancelled = Completer<void>();
    return steps.removeAt(0)(onProgress);
  }

  @override
  void cancelInstall() {
    cancelCalls++;
    if (!cancelled.isCompleted) cancelled.complete();
  }
}

Future<void> _fail([bool retryable = true]) async =>
    throw LlmDownloadFailed('x', retryable);

void main() {
  const quick = [
    Duration(milliseconds: 5),
    Duration(milliseconds: 5),
    Duration(milliseconds: 5),
  ];
  late _Runtime runtime;
  late FakeNetworkInfo network;
  late List<bool> waiting;
  late List<int> progress;

  setUp(() {
    runtime = _Runtime();
    network = FakeNetworkInfo();
    waiting = [];
    progress = [];
  });

  Future<void> run(ModelInstaller installer) => installer.install(
    'a',
    onProgress: progress.add,
    onWaitingForWifi: waiting.add,
  );

  ModelInstaller make([List<Duration> delays = quick]) =>
      ModelInstaller(runtime, network, retryDelays: delays);

  test('starts offline, waits, then downloads on Wi-Fi', () async {
    network.wifi = false;
    runtime.steps.add((p) async => p(100));
    final done = run(make());
    await pumpEventQueue();
    expect(waiting, [true]);
    expect(runtime.calls, 0);
    network.change(true);
    await done;
    expect(waiting, [true, false]);
    expect(runtime.calls, 1);
    expect(progress, [100]);
    expect(network.hasListener, isFalse);
  });

  test('an installed model needs no Wi-Fi', () async {
    runtime.installed = true;
    network.wifi = false;
    runtime.steps.add((p) async {});
    await run(make());
    expect(waiting, isEmpty);
    expect(runtime.calls, 1);
  });

  test('a drop and return mid-download is reported', () async {
    final gate = Completer<void>();
    runtime.steps.add((p) => gate.future);
    final done = run(make());
    await pumpEventQueue();
    network.change(false);
    network.change(true);
    await pumpEventQueue();
    expect(waiting, [true, false]);
    gate.complete();
    await done;
    expect(runtime.calls, 1);
    expect(network.hasListener, isFalse);
  });

  test('a drop while a retry delay runs waits without a try', () async {
    runtime.steps
      ..add((p) => _fail())
      ..add((p) async {});
    final done = run(make([const Duration(hours: 1)]));
    await pumpEventQueue();
    network.change(false);
    await pumpEventQueue();
    expect(waiting, [true]);
    expect(runtime.calls, 1);
    network.change(true);
    await done;
    expect(runtime.calls, 2);
    expect(waiting, [true, false]);
  });

  test('three retries, then the failure is thrown', () async {
    runtime.steps.addAll([for (var i = 0; i < 4; i++) (p) => _fail()]);
    await expectLater(run(make()), throwsA(isA<LlmDownloadFailed>()));
    expect(runtime.calls, 4);
    expect(network.hasListener, isFalse);
  });

  test('new progress resets the retry count', () async {
    _Step failAt(int percent) => (p) async {
      p(percent);
      await _fail();
    };
    runtime.steps
      ..add((p) => _fail())
      ..add((p) => _fail())
      ..add(failAt(10))
      ..add(failAt(20))
      ..add(failAt(30))
      ..add((p) async {});
    await run(make());
    expect(runtime.calls, 6);
  });

  test('a non-retryable failure is thrown at once', () async {
    runtime.steps.add((p) => _fail(false));
    await expectLater(
      run(make()),
      throwsA(isA<LlmDownloadFailed>().having((e) => e.retryable, 'r', false)),
    );
    expect(runtime.calls, 1);
  });

  test('a failure off Wi-Fi waits instead of failing', () async {
    final gate = Completer<void>();
    runtime.steps
      ..add((p) async {
        await gate.future;
        throw const LlmDownloadFailed('x');
      })
      ..add((p) async {});
    final done = run(make([]));
    await pumpEventQueue();
    network.change(false);
    gate.complete();
    await pumpEventQueue();
    expect(runtime.calls, 1);
    network.change(true);
    await done;
    expect(runtime.calls, 2);
  });

  test('cancel while waiting for Wi-Fi', () async {
    network.wifi = false;
    final installer = make();
    final done = expectLater(
      run(installer),
      throwsA(isA<LlmDownloadCancelled>()),
    );
    await pumpEventQueue();
    installer.cancel();
    await done;
    expect(network.hasListener, isFalse);
    expect(runtime.calls, 0);
  });

  test('cancel while a retry delay runs', () async {
    runtime.steps.add((p) => _fail());
    final installer = make([const Duration(hours: 1)]);
    final done = expectLater(
      run(installer),
      throwsA(isA<LlmDownloadCancelled>()),
    );
    await pumpEventQueue();
    installer.cancel();
    await done;
    expect(network.hasListener, isFalse);
  });

  test('cancel while installing cancels the runtime too', () async {
    runtime.steps.add((p) async {
      await runtime.cancelled.future;
      throw const LlmDownloadCancelled();
    });
    final installer = make();
    final done = expectLater(
      run(installer),
      throwsA(isA<LlmDownloadCancelled>()),
    );
    await pumpEventQueue();
    installer.cancel();
    await done;
    expect(runtime.cancelCalls, 1);
    expect(network.hasListener, isFalse);
  });
}
