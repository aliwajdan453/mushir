const _bytesPerMegabyte = 1000 * 1000;

/// File sizes, decimal like the app stores: 345 MB, 2.6 GB.
String formatBytes(int bytes) {
  final mb = bytes / _bytesPerMegabyte;
  return mb < 1000
      ? '${mb.round()} MB'
      : '${(mb / 1000).toStringAsFixed(1)} GB';
}

/// Memory is always in MB so bars and lines compare at a glance.
String formatMemory(int bytes) => '${(bytes / _bytesPerMegabyte).round()} MB';
