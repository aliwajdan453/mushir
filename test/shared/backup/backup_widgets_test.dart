import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/app_spinner.dart';
import 'package:movies_app/shared/backup/models/backup_data.dart';
import 'package:movies_app/shared/backup/view_models/backup.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';

import '../../support/fake_backup.dart';
import '../../support/fakes.dart';
import '../../support/haptics.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

BackupData _backup({int marks = 2, int sessions = 1}) => BackupData(
  exportedAt: DateTime.utc(2025),
  marks: [for (var i = 1; i <= marks; i++) BackupMark(id: i, type: 'movie')],
  onboardingDone: false,
  sessions: [
    for (var i = 0; i < sessions; i++)
      BackupSession(
        uid: 'u$i',
        startedAt: DateTime.utc(2025),
        modelId: 'm',
        modelFile: 'm.bin',
        modelSizeBytes: 1,
        requestedBackend: 'cpu',
        platform: 'ios',
        osVersion: '18',
        turns: const [],
      ),
  ],
);

BackupResult _result({int marks = 0, int sessions = 0}) => BackupResult(
  changedMarks: [
    for (var i = 0; i < marks; i++) TitleMark(id: i, type: 'movie'),
  ],
  sessions: sessions,
  onboardingSet: false,
);

void main() {
  setUpAll(loadFonts);

  final menu = find.byKey(const ValueKey('my-list-menu'));

  Future<void> openMyList(
    WidgetTester tester,
    FakeBackup fake, {
    double textScale = 1,
  }) async {
    useSurface(tester, textScale: textScale);
    await tester.pumpWidget(
      testApp(extra: [backupProvider.overrideWith(() => fake)]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('My List'));
    await tester.pumpAndSettle();
  }

  // The iOS alert guard is global, so each alert is closed here.
  Future<void> expectMessage(WidgetTester tester, String text) async {
    expect(find.text(text), findsOneWidget);
    final ok = find.byKey(const ValueKey('message-ok'));
    if (ok.evaluate().isNotEmpty) {
      await tester.tap(ok);
      await tester.pumpAndSettle();
    }
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('menu offers export and import', (tester) async {
    await openMyList(tester, FakeBackup());
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Export data'), findsOneWidget);
    expect(find.text('Import data'), findsOneWidget);
  }, variant: _variant);

  testWidgets('export starts once and shows nothing afterwards', (
    tester,
  ) async {
    final fake = FakeBackup();
    await openMyList(tester, fake);
    await choose(tester, 'Export data');
    expect(fake.exports, hasLength(1));
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  }, variant: _variant);

  testWidgets('a busy export swaps the menu for a spinner', (tester) async {
    final gate = Completer<void>();
    final fake = FakeBackup(exportGate: gate);
    await openMyList(tester, fake);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export data'));
    await tester.pump();
    expect(find.byType(AppSpinner), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AppSpinner), findsNothing);
    expect(fake.exports, hasLength(1));
  }, variant: _variant);

  testWidgets('import asks first, then reports what changed', (tester) async {
    final haptics = recordHaptics(tester);
    final fake = FakeBackup(
      data: _backup(marks: 212, sessions: 14),
      result: _result(marks: 180, sessions: 14),
    );
    await openMyList(tester, fake, textScale: 2);
    await choose(tester, 'Import data');
    expect(
      find.text(
        '212 titles and 14 AI sessions. Newer changes on this phone are kept.',
      ),
      findsOneWidget,
    );
    expect(fake.imports, isEmpty);
    await tester.tap(find.byKey(const ValueKey('backup-import-confirm')));
    await tester.pumpAndSettle();
    expect(fake.imports, [false]);
    await expectMessage(tester, 'Imported 180 titles and 14 AI sessions');
    expect(haptics, contains('successNotification'));
  }, variant: _variant);

  testWidgets('import with nothing new says so', (tester) async {
    final fake = FakeBackup(
      data: _backup(marks: 1, sessions: 0),
      result: _result(),
    );
    await openMyList(tester, fake);
    await choose(tester, 'Import data');
    expect(
      find.text('1 title. Newer changes on this phone are kept.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('backup-import-confirm')));
    await tester.pumpAndSettle();
    await expectMessage(tester, 'Everything was already up to date');
  }, variant: _variant);

  testWidgets('cancelling the confirmation imports nothing', (tester) async {
    final fake = FakeBackup(data: _backup());
    await openMyList(tester, fake);
    await choose(tester, 'Import data');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fake.imports, isEmpty);
    expect(find.textContaining('Imported'), findsNothing);
  }, variant: _variant);

  testWidgets('closing the picker shows nothing', (tester) async {
    final fake = FakeBackup();
    await openMyList(tester, fake);
    await choose(tester, 'Import data');
    expect(fake.chooses, hasLength(1));
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('OK'), findsNothing);
  }, variant: _variant);

  testWidgets('a rejected file shows its reason', (tester) async {
    final fake = FakeBackup(
      chooseError: const BackupException('That is not a Mushir backup file.'),
    );
    await openMyList(tester, fake);
    await choose(tester, 'Import data');
    await expectMessage(tester, 'That is not a Mushir backup file.');
  }, variant: _variant);

  testWidgets('a failed write says nothing was changed', (tester) async {
    final fake = FakeBackup(data: _backup(), importError: StateError('disk'));
    await openMyList(tester, fake);
    await choose(tester, 'Import data');
    await tester.tap(find.byKey(const ValueKey('backup-import-confirm')));
    await tester.pumpAndSettle();
    await expectMessage(
      tester,
      'Could not import that backup. Nothing was changed.',
    );
  }, variant: _variant);

  testWidgets('an empty backup is not imported', (tester) async {
    final fake = FakeBackup(data: _backup(marks: 0, sessions: 0));
    await openMyList(tester, fake);
    await choose(tester, 'Import data');
    await expectMessage(tester, 'That backup has no data in it.');
    expect(fake.imports, isEmpty);
  }, variant: _variant);

  group('onboarding', () {
    Future<void> intro(WidgetTester tester, FakeBackup fake) async {
      useSurface(tester, textScale: 2);
      await tester.pumpWidget(
        testApp(
          onboarded: false,
          extra: [backupProvider.overrideWith(() => fake)],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the intro offers an import under Get started', (tester) async {
      await intro(tester, FakeBackup());
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('Import a backup'), findsOneWidget);
    }, variant: _variant);

    testWidgets('a successful import goes straight to home', (tester) async {
      final fake = FakeBackup(data: _backup(), result: _result(marks: 2));
      await intro(tester, fake);
      await tester.tap(find.text('Import a backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('backup-import-confirm')));
      await tester.pumpAndSettle();
      expect(fake.imports, [true]);
      expect(find.text('Welcome to Mushir'), findsNothing);
      expect(find.byKey(const ValueKey('home-nav')), findsOneWidget);
    }, variant: _variant);

    testWidgets('cancelling keeps the intro', (tester) async {
      final fake = FakeBackup(data: _backup());
      await intro(tester, fake);
      await tester.tap(find.text('Import a backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Mushir'), findsOneWidget);
    }, variant: _variant);
  });
}
