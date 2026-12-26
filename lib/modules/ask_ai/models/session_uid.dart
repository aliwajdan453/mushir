import 'dart:math';

/// 32 random hex characters; a stable identity for export and import.
String newSessionUid() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}
