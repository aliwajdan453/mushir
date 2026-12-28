import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'device_info.dart';

part '../../generated/core/device/device_info_provider.g.dart';

@Riverpod(keepAlive: true)
DeviceInfo deviceInfo(Ref ref) => const ChannelDeviceInfo();
