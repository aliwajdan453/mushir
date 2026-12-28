import 'package:connectivity_plus/connectivity_plus.dart';

abstract interface class NetworkInfo {
  Future<bool> onWifi();

  /// Emits only when the answer of [onWifi] changes.
  Stream<bool> get wifiChanges;
}

class ConnectivityNetworkInfo implements NetworkInfo {
  ConnectivityNetworkInfo([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _wifi(List<ConnectivityResult> results) =>
      results.contains(ConnectivityResult.wifi) ||
      results.contains(ConnectivityResult.ethernet);

  @override
  Future<bool> onWifi() async {
    try {
      return _wifi(await _connectivity.checkConnectivity());
    } catch (_) {
      // Unknown counts as Wi-Fi: the native rule still blocks mobile data.
      return true;
    }
  }

  @override
  Stream<bool> get wifiChanges =>
      _connectivity.onConnectivityChanged.map(_wifi).distinct();
}
