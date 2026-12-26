import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:movies_app/shared/backup/models/backup_data.dart';
import 'package:movies_app/shared/backup/repo/backup_files.dart';
import 'package:movies_app/shared/backup/view_models/backup.dart';
import 'package:movies_app/shared/onboarding/view_models/onboarding.dart';

class FakeBackupFiles implements BackupFiles {
  Uint8List? picked;
  Object? pickError;
  Object? shareError;
  final shared = <({String name, Uint8List bytes})>[];

  @override
  Future<void> share(String fileName, Uint8List bytes, Rect origin) async {
    if (shareError != null) throw shareError!;
    shared.add((name: fileName, bytes: bytes));
  }

  @override
  Future<Uint8List?> pick() async {
    if (pickError != null) throw pickError!;
    return picked;
  }
}

/// A view model that records calls; the real one is tested with databases.
class FakeBackup extends Backup {
  FakeBackup({
    this.data,
    this.chooseError,
    this.importError,
    this.result,
    this.exportGate,
  });

  final BackupData? data;
  final Object? chooseError;
  final Object? importError;
  final BackupResult? result;
  final Completer<void>? exportGate;
  final exports = <Rect>[];
  final chooses = <int>[];
  final imports = <bool>[];

  @override
  bool build() => false;

  @override
  Future<void> export(Rect origin) async {
    exports.add(origin);
    state = true;
    await exportGate?.future;
    state = false;
  }

  @override
  Future<BackupData?> choose() async {
    chooses.add(1);
    if (chooseError != null) throw chooseError!;
    return data;
  }

  @override
  Future<BackupResult> import(
    BackupData data, {
    bool forceOnboardingDone = false,
  }) async {
    imports.add(forceOnboardingDone);
    if (importError != null) throw importError!;
    if (forceOnboardingDone) ref.read(onboardingProvider.notifier).markDone();
    return result ??
        const BackupResult(changedMarks: [], sessions: 0, onboardingSet: false);
  }
}
