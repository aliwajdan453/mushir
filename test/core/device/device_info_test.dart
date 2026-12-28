import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/device/device_info.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.mushir.app/device');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void mock(Future<Object?> Function(MethodCall call)? handler) =>
      messenger.setMockMethodCallHandler(channel, handler);

  tearDown(() => mock(null));

  test('returns the byte counts', () async {
    mock((call) async => call.method == 'totalRam' ? 4000 : 9000);
    const info = ChannelDeviceInfo();
    expect(await info.totalRamBytes(), 4000);
    expect(await info.freeStorageBytes(), 9000);
  });

  test('platform error gives null', () async {
    mock((call) async => throw PlatformException(code: 'x'));
    expect(await const ChannelDeviceInfo().totalRamBytes(), isNull);
  });

  test('missing plugin gives null', () async {
    mock(null);
    expect(await const ChannelDeviceInfo().freeStorageBytes(), isNull);
  });

  test('zero and null give null', () async {
    mock((call) async => 0);
    expect(await const ChannelDeviceInfo().totalRamBytes(), isNull);
    mock((call) async => null);
    expect(await const ChannelDeviceInfo().freeStorageBytes(), isNull);
  });
}
