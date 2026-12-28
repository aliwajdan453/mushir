import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'network_info.dart';

part '../../generated/core/device/network_info_provider.g.dart';

@Riverpod(keepAlive: true)
NetworkInfo networkInfo(Ref ref) => ConnectivityNetworkInfo();
