import 'package:flutter/services.dart';

abstract interface class DeviceInfo {
  Future<int?> totalRamBytes();

  Future<int?> freeStorageBytes();
}

class ChannelDeviceInfo implements DeviceInfo {
  const ChannelDeviceInfo([
    this._channel = const MethodChannel('com.mushir.app/device'),
  ]);

  final MethodChannel _channel;

  @override
  Future<int?> totalRamBytes() => _bytes('totalRam');

  @override
  Future<int?> freeStorageBytes() => _bytes('freeStorage');

  Future<int?> _bytes(String method) async {
    try {
      final value = await _channel.invokeMethod<int>(method);
      return value == null || value <= 0 ? null : value;
    } on PlatformException {
      // Unknown size is a valid answer; callers treat null as "do not gate".
      return null;
    } on MissingPluginException {
      // Same: a platform without the channel (tests, desktop) reports unknown.
      return null;
    }
  }
}
