import 'session_stats.dart';

String formatDateTime(DateTime time) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} '
      '${two(time.hour)}:${two(time.minute)}';
}

String formatMs(int ms) =>
    ms < 1000 ? '$ms ms' : '${(ms / 1000).toStringAsFixed(1)} s';

String formatDuration(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds} s';
  return '${d.inMinutes} min ${d.inSeconds % 60} s';
}

String formatRate(double tokensPerSecond) =>
    '${tokensPerSecond.toStringAsFixed(1)} tokens/s';

String formatPercent(double fraction) =>
    '${(fraction * 100).toStringAsFixed(0)}%';

String endReasonLabel(String? reason) => switch (reason) {
  EndReason.unloaded => 'Unloaded',
  EndReason.backgrounded => 'App went to the background',
  EndReason.switched => 'Model or backend changed',
  EndReason.loadFailed => 'Could not load',
  EndReason.interrupted => 'Interrupted',
  EndReason.newChat => 'New chat started',
  _ => 'Still open',
};

String turnStatusLabel(String status) => switch (status) {
  TurnStatus.complete => 'Complete',
  TurnStatus.stopped => 'Stopped',
  TurnStatus.contextLimit => 'Too long for the model',
  TurnStatus.failed => 'Failed',
  _ => 'Running',
};

final _versionNumber = RegExp(r'\d+(?:\.\d+)*');

/// "ios" + "Version 27.3 (Build 24A)" reads "iOS 27.3"; the raw pair stays stored.
String deviceLabel(String platform, String osVersion) {
  if (platform == 'android') return 'Android';
  final name = platform == 'ios' ? 'iOS' : platform;
  final number = _versionNumber.firstMatch(osVersion)?.group(0);
  return number == null ? name : '$name $number';
}
