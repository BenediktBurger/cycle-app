// Widget tests for the JSON export's file actions on the preview page:
// the share action that hands a real, export-named file to the system
// share sheet, its success and failure snackbars, and the save-as-dialog
// path (file_picker's save dialog on every native target now, Android SAF
// included) the share work must not regress, and the export-BUILD failure
// path (fault-injected database, the delete-data test's pattern) whose
// failure must surface as a localized snackbar instead of a silent abort.
//
// Harness notes: the tests pin the German locale and use the in-memory
// drift database override (test/support/database.dart) with a seeded
// entry so the export is non-empty — nothing platform-channel based. The
// last-export group drives the real shell through `appScope` (write-through
// included) so a mark is asserted in the provider AND the settings row;
// the rest use `settingsHarness` for the screen-level flow.
// The share and save paths go through the test-only seams in
// file_transfer_io.dart (shareFileOverride / saveFileOverride, the same
// pattern as the picker's pickFileTextOverride): the real plugins are
// never invoked, the suite stays hermetic. Navigation mimics the user
// path — Settings › Export › preview page. The German literals below
// (button, snackbars) must stay in step with the localization entries
// (exportShare / exportShared / exportShareFailed / exportSaved /
// exportSaveFailed / exportFailed) they exercise.
import 'dart:io';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/settings_store.dart';
import 'package:cycle_app/domain/export_import.dart'
    show ExportBlob, buildExportJson, formatIsoDay;
import 'package:cycle_app/domain/measurement_method.dart' show MeasurementRoute;
import 'package:cycle_app/main.dart' show CycleApp;
import 'package:cycle_app/providers.dart' show lastExportAtProvider;
import 'package:cycle_app/ui/file_transfer_io.dart'
    show
        canShareFile,
        canShareFileOverride,
        canShareJsonFile,
        canShareJsonFileOverride,
        saveFileOverride,
        shareFile,
        shareFileBytes,
        shareFileOverride;
import 'package:cycle_app/ui/settings.dart' show exportFileName;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';
import 'support/faulty_db.dart';
import 'support/finders.dart';
import 'support/fixtures.dart';

/// The l10n strings the tests drive through (German is authoritative):
/// the share button and the confirm/failure snackbars next to the
/// existing save strings.
const shareButtonLabel = 'Teilen';
const sharedSnackbarLabel = 'Datei geteilt.';
const shareFailedSnackbarLabel = 'Teilen fehlgeschlagen.';
const saveFileButtonLabel = 'Als Datei speichern';
const savedSnackbarLabel = 'Datei gespeichert.';
const saveFailedSnackbarLabel = 'Speichern fehlgeschlagen.';
const exportFailedSnackbarLabel = 'Export fehlgeschlagen.';
const emptyExportSnackbarLabel = 'Datenbank ist leer — nichts zu exportieren.';
const previewTitleLabel = 'JSON-Vorschau';
const exportButtonLabel = 'Export';

/// The default seed of the settings harness: the evaluation scenario's
/// first entry keeps the export from being rejected as empty.
Future<void> _defaultSeed(CycleDatabase db) async {
  await db.entriesDao.upsertDaily(evaluationScenarioEntries().first);
}

/// Pumps the settings screen and navigates through Export onto the
/// export preview page (the seeded entry keeps the export from being
/// rejected as empty). The preview page is on top when this returns.
Future<void> pumpToExportPreview(WidgetTester tester) async {
  await tester.pumpWidget(settingsHarness(seed: _defaultSeed));
  await tester.pumpAndSettle();
  await scrollSettingsCardIntoView(
    tester,
    find.widgetWithText(FilledButton, exportButtonLabel),
  );
  await tester.tap(find.widgetWithText(FilledButton, exportButtonLabel));
  await tester.pumpAndSettle();
  expect(
    find.text(previewTitleLabel),
    findsOneWidget,
    reason: 'the user path must reach the export preview page',
  );
}

/// The instant the marking assertions pin through `appScope`'s clock.
final fixedExportInstant = DateTime.utc(2026, 10, 20, 9, 30);

/// The REAL app shell over the in-memory database, navigated to Settings ›
/// Export › preview; returns the opened database handle for row assertions.
Future<CycleDatabase> pumpAppToExportPreview(WidgetTester tester) async {
  CycleDatabase? db;
  await tester.pumpWidget(
    appScope(
      locale: const Locale('de'),
      now: () => fixedExportInstant,
      seed: _defaultSeed,
      onCreated: (created) => db = created,
    ),
  );
  await tester.pumpAndSettle();
  await openSettingsTab(tester);
  await scrollSettingsCardIntoView(tester, settingsExportButton());
  await tester.tap(settingsExportButton());
  await tester.pumpAndSettle();
  expect(find.text(previewTitleLabel), findsOneWidget);
  return db!;
}

/// Asserts the in-memory instant and its persisted row agree on [expected].
Future<void> expectLastExportAt(
  WidgetTester tester,
  CycleDatabase db,
  DateTime? expected,
) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(CycleApp)),
  );
  expect(
    container.read(lastExportAtProvider),
    expected,
    reason: 'the last-export provider tracks only successful JSON hand-offs',
  );
  expect(
    await SettingsStore(db.settingsDao).readSetting(SettingKeys.lastExportAt),
    expected?.toUtc().toIso8601String(),
    reason: 'the last-export row tracks only successful JSON hand-offs',
  );
}

/// The path_provider channel whose getTemporaryDirectory answer decides
/// where [shareFile]/[shareFileBytes] stage their files; and the
/// share_plus channel the staged hand-off goes through.
const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
const _sharePlusChannel = MethodChannel('dev.fluttercommunity.plus/share');

void main() {
  // These flows model a native target where share_plus can share files,
  // independent of the host VM.
  setUp(() {
    canShareJsonFileOverride = true;
    canShareFileOverride = true;
  });
  tearDown(() {
    canShareJsonFileOverride = null;
    canShareFileOverride = null;
  });

  test('JSON sharing is unavailable where share_plus cannot share files', () {
    canShareJsonFileOverride = null;
    expect(canShareJsonFile, !(Platform.isWindows || Platform.isLinux));
  });

  test('PDF sharing is unavailable where share_plus cannot share files', () {
    canShareFileOverride = null;
    expect(canShareFile, !Platform.isLinux);
  });

  group('last export marking', () {
    testWidgets('a successful save lands the pinned instant in the provider '
        'and the settings row', (WidgetTester tester) async {
      saveFileOverride = (filename, content) async => true;
      addTearDown(() => saveFileOverride = null);

      final db = await pumpAppToExportPreview(tester);
      await tester.tap(find.text(saveFileButtonLabel));
      await tester.pumpAndSettle();

      expect(find.text(savedSnackbarLabel), findsOneWidget);
      await expectLastExportAt(tester, db, fixedExportInstant);
    });

    testWidgets('a successful share lands the pinned instant in the provider '
        'and the settings row', (WidgetTester tester) async {
      shareFileOverride = (filename, content) async => true;
      addTearDown(() => shareFileOverride = null);

      final db = await pumpAppToExportPreview(tester);
      await tester.tap(find.text(shareButtonLabel));
      await tester.pumpAndSettle();

      expect(find.text(sharedSnackbarLabel), findsOneWidget);
      await expectLastExportAt(tester, db, fixedExportInstant);
    });

    testWidgets('a dismissed share marks nothing', (WidgetTester tester) async {
      shareFileOverride = (filename, content) async => false;
      addTearDown(() => shareFileOverride = null);

      final db = await pumpAppToExportPreview(tester);
      await tester.tap(find.text(shareButtonLabel));
      await tester.pumpAndSettle();

      expect(find.text(shareFailedSnackbarLabel), findsOneWidget);
      await expectLastExportAt(tester, db, null);
    });

    testWidgets('a cancelled save dialog marks nothing', (
      WidgetTester tester,
    ) async {
      saveFileOverride = (filename, content) async => false;
      addTearDown(() => saveFileOverride = null);

      final db = await pumpAppToExportPreview(tester);
      await tester.tap(find.text(saveFileButtonLabel));
      await tester.pumpAndSettle();

      expect(find.text(saveFailedSnackbarLabel), findsOneWidget);
      await expectLastExportAt(tester, db, null);
    });

    testWidgets('the copy action marks nothing', (WidgetTester tester) async {
      final clipboardCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') clipboardCalls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final db = await pumpAppToExportPreview(tester);
      await tester.tap(find.text('Kopieren'));
      await tester.pumpAndSettle();

      expect(clipboardCalls, hasLength(1));
      await expectLastExportAt(tester, db, null);
    });

    testWidgets('a successful import marks nothing', (
      WidgetTester tester,
    ) async {
      CycleDatabase? db;
      await tester.pumpWidget(
        appScope(
          locale: const Locale('de'),
          now: () => fixedExportInstant,
          seed: _defaultSeed,
          onCreated: (created) => db = created,
        ),
      );
      await tester.pumpAndSettle();
      await openSettingsTab(tester);
      await scrollSettingsCardIntoView(tester, settingsImportJsonButton());
      await tester.tap(settingsImportJsonButton());
      await tester.pumpAndSettle();

      final imported = buildExportJson(
        ExportBlob(
          exportedAt: DateTime.utc(2026, 10, 1),
          entries: [
            {'date': '2026-10-01', 'bbt_c': 36.5},
          ],
          marks: const [],
        ),
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        imported,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(AlertDialog),
        findsNothing,
        reason: 'a successful import closes the dialog',
      );
      await expectLastExportAt(tester, db!, null);
    });
  });

  group('export open: failure surfacing', () {
    testWidgets('a failing export build reports the failure snackbar and '
        'keeps the settings screen (no preview page, no unhandled error)', (
      WidgetTester tester,
    ) async {
      final faulty = FaultyCycleDatabase();
      await tester.pumpWidget(
        settingsHarness(seed: _defaultSeed, builder: () => faulty),
      );
      await tester.pumpAndSettle();
      await scrollSettingsCardIntoView(
        tester,
        find.widgetWithText(FilledButton, exportButtonLabel),
      );

      faulty.failEntryReads = true;
      await tester.tap(find.widgetWithText(FilledButton, exportButtonLabel));
      await tester.pumpAndSettle();

      expect(
        tester.takeException(),
        isNull,
        reason:
            'the export flow must catch its own failures — nothing may '
            'leak into the zone as an unhandled error',
      );
      expect(
        find.text(exportFailedSnackbarLabel),
        findsOneWidget,
        reason:
            'a failure building the export (the database reads the JSON '
            'is assembled from) is reported via the localized failure '
            'snackbar, mirroring the other settings flows',
      );
      expect(
        find.text(previewTitleLabel),
        findsNothing,
        reason: 'the preview page does not open when the export failed',
      );
    });
  });

  group('export open: methods-only database', () {
    testWidgets('a database holding only measurement-method snapshots is not '
        'reported as empty — the export opens the preview page', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        settingsHarness(
          seed: (db) async {
            await db.measurementMethodsDao.upsertByDate(
              date: DateTime.utc(2026, 9, 6),
              route: MeasurementRoute.oral,
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      await scrollSettingsCardIntoView(
        tester,
        find.widgetWithText(FilledButton, exportButtonLabel),
      );
      await tester.tap(find.widgetWithText(FilledButton, exportButtonLabel));
      await tester.pumpAndSettle();

      expect(
        find.text(previewTitleLabel),
        findsOneWidget,
        reason:
            'a document with method snapshots but no entries/marks carries '
            'importable data — the empty guard must not swallow it',
      );
      expect(
        find.text(emptyExportSnackbarLabel),
        findsNothing,
        reason:
            'the empty-database snackbar is reserved for a truly '
            'row-free export document',
      );
    });
  });

  // The dialog's planned import runs its async read against the same
  // database the export later reads: cancelling the dialog must leave the
  // export flow untouched (no cross-flow wreckage from the in-flight/
  // discarded plan).
  testWidgets('a cancelled import dialog leaves the export path intact', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(settingsHarness(seed: _defaultSeed));
    await tester.pumpAndSettle();
    const importButton = Key('settingsImportJsonButton');
    await scrollSettingsCardIntoView(tester, find.byKey(importButton));
    await tester.tap(find.byKey(importButton));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    // The seeded day (2026-09-06) re-recorded with a different value gives
    // the dialog something to plan an overwrite for.
    final conflictDoc = buildExportJson(
      ExportBlob(
        exportedAt: DateTime.utc(2026, 9, 20),
        entries: [
          {
            'date': formatIsoDay(evaluationScenarioEntries().first.date),
            'bbt_c': 37.2,
          },
        ],
        marks: const [],
      ),
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      conflictDoc,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('importOverwritePreview')),
      findsOneWidget,
      reason: 'the conflicting day must have been planned before cancelling',
    );

    await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    // The export action after the cancelled import opens the preview page
    // with the seeded entry, exactly as before the dialog existed.
    await scrollSettingsCardIntoView(
      tester,
      find.widgetWithText(FilledButton, exportButtonLabel),
    );
    await tester.tap(find.widgetWithText(FilledButton, exportButtonLabel));
    await tester.pumpAndSettle();

    expect(
      find.text(previewTitleLabel),
      findsOneWidget,
      reason: 'the export preview page must open after the cancelled import',
    );
  });

  group('export preview: share action', () {
    testWidgets('the preview page offers the share button', (
      WidgetTester tester,
    ) async {
      await pumpToExportPreview(tester);
      expect(
        find.text(shareButtonLabel),
        findsOneWidget,
        reason:
            'the export preview must offer a share action on the '
            'native (io) target — the clipboard-only route is not enough '
            'for an Android user, as the shipped native hint promised',
      );
    });

    testWidgets('tapping share hands the export file to the system share sheet '
        '(seam call-through with filename and JSON content) and confirms '
        'with a snackbar', (WidgetTester tester) async {
      final shared = <(String, String)>[];
      shareFileOverride = (filename, content) async {
        shared.add((filename, content));
        return true;
      };
      addTearDown(() => shareFileOverride = null);

      await pumpToExportPreview(tester);
      await tester.tap(find.text(shareButtonLabel));
      await tester.pumpAndSettle();

      expect(
        shared,
        hasLength(1),
        reason:
            'the share tap must reach the share implementation '
            '(here: the hermetic test seam)',
      );
      final (filename, content) = shared.single;
      expect(filename, exportFileName);
      expect(
        content,
        contains('schema_version'),
        reason:
            'the shared file content must be the self-describing '
            'export JSON',
      );
      expect(
        find.text(sharedSnackbarLabel),
        findsOneWidget,
        reason:
            'a successful share reports itself, like the save path '
            'does',
      );
    });

    testWidgets('a failed share reports the failure snackbar', (
      WidgetTester tester,
    ) async {
      shareFileOverride = (filename, content) async => false;
      addTearDown(() => shareFileOverride = null);

      await pumpToExportPreview(tester);
      await tester.tap(find.text(shareButtonLabel));
      await tester.pumpAndSettle();

      expect(
        find.text(shareFailedSnackbarLabel),
        findsOneWidget,
        reason:
            'a share failure must be reported, mirroring the save '
            'failure snackbar',
      );
      expect(find.text(sharedSnackbarLabel), findsNothing);
    });
  });

  group('export preview: save-as-dialog path', () {
    testWidgets('tapping save drives the save implementation through the seam '
        '(filename and JSON content) and confirms with a snackbar', (
      WidgetTester tester,
    ) async {
      final saves = <(String, String)>[];
      saveFileOverride = (filename, content) async {
        saves.add((filename, content));
        return true;
      };
      addTearDown(() => saveFileOverride = null);

      await pumpToExportPreview(tester);
      await tester.tap(find.text(saveFileButtonLabel));
      await tester.pumpAndSettle();

      expect(
        saves,
        hasLength(1),
        reason:
            'the save tap must reach the save implementation '
            '(here: the hermetic test seam standing in for the real '
            'save-as dialog)',
      );
      final (filename, content) = saves.single;
      expect(filename, exportFileName);
      expect(
        content,
        contains('schema_version'),
        reason:
            'the saved file content must be the self-describing '
            'export JSON',
      );
      expect(find.text(savedSnackbarLabel), findsOneWidget);
    });

    testWidgets('a failed save reports the failure snackbar', (
      WidgetTester tester,
    ) async {
      saveFileOverride = (filename, content) async => false;
      addTearDown(() => saveFileOverride = null);

      await pumpToExportPreview(tester);
      await tester.tap(find.text(saveFileButtonLabel));
      await tester.pumpAndSettle();

      expect(
        find.text(saveFailedSnackbarLabel),
        findsOneWidget,
        reason:
            'a save failure must be reported, mirroring the share '
            'failure snackbar (a cancelled dialog also lands here — the '
            'bool contract cannot tell cancel from failure)',
      );
      expect(find.text(savedSnackbarLabel), findsNothing);
    });
  });

  // These tests drive the real share implementation (not the widget-test
  // override seams) over mocked platform channels, so the filesystem side
  // effect — the staged plaintext export / PDF under the platform temp
  // directory and its removal after the share sheet resolves — is
  // observable hermetically.
  group('share staging: temp file cleanup', () {
    late Directory stagingDir;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      stagingDir = Directory.systemTemp.createTempSync('share_stage_test');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pathProviderChannel, (call) async {
            return switch (call.method) {
              'getTemporaryDirectory' => stagingDir.path,
              _ => null,
            };
          });
    });

    /// Asserts [filename]'s staged copy under the temp dir is gone; every
    /// share outcome (sheet resolved, user dismissed, channel failure) is
    /// expected to end with the file removed.
    void expectStagedFileGone(String filename) {
      final staged = File(
        '${stagingDir.path}${Platform.pathSeparator}$filename',
      );
      expect(
        staged.existsSync(),
        isFalse,
        reason:
            'the staged share file $filename must be deleted once the '
            'share call resolves — it stays behind otherwise '
            '(platform temp dir: ${stagingDir.path})',
      );
    }

    void registerShareHandler({
      bool throwPlatformException = false,
      void Function(String stagedPath)? onHandoff,
      String result = 'test-action',
    }) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_sharePlusChannel, (call) async {
            expect(call.method, 'share');
            final paths = List<String>.from(call.arguments['paths'] as List);
            expect(paths, hasLength(1), reason: 'share action stages one file');
            onHandoff?.call(paths.single);
            if (throwPlatformException) {
              throw PlatformException(code: 'test', message: 'share failed');
            }
            return result;
          });
    }

    test(
      'shareFile stages the JSON under the temp dir, hands the staged '
      'path to the share sheet, and deletes it after the sheet resolves',
      () async {
        String? stagedPath;
        registerShareHandler(
          onHandoff: (path) {
            stagedPath = path;
            // While the share sheet reads the file, it is still there.
            final staged = File(path);
            expect(
              staged.existsSync(),
              isTrue,
              reason:
                  'the share target must be able to read the staged '
                  'file at hand-off time',
            );
            expect(
              staged.readAsStringSync(),
              '{"schema_version":1}',
              reason: 'the staged file carries the export content',
            );
          },
        );

        final shared = await shareFile(
          'cycle_export_test.json',
          '{"schema_version":1}',
        );

        expect(
          shared,
          isTrue,
          reason: 'a success result from share_plus is a completed hand-off',
        );
        expect(
          stagedPath,
          '${stagingDir.path}${Platform.pathSeparator}cycle_export_test.json',
          reason: 'the staged file lands in the platform temp directory',
        );
        expectStagedFileGone('cycle_export_test.json');
      },
    );

    test('shareFile reports a dismissed sheet as false (nothing was handed '
        'over) and still deletes the staged file', () async {
      // share_plus maps the empty channel result to
      // ShareResultStatus.dismissed.
      registerShareHandler(result: '');
      final shared = await shareFile(
        'cycle_export_dismissed.json',
        '{"schema_version":1}',
      );

      expect(
        shared,
        isFalse,
        reason:
            'a dismissed share sheet hands nothing over and must not '
            'advance the last export instant',
      );
      expectStagedFileGone('cycle_export_dismissed.json');
    });

    test(
      'shareFile also deletes the staged file when the share fails',
      () async {
        registerShareHandler(throwPlatformException: true);

        final shared = await shareFile(
          'cycle_export_test.json',
          '{"schema_version":1}',
        );

        expect(shared, isFalse, reason: 'a channel failure is not a hand-off');
        expectStagedFileGone('cycle_export_test.json');
      },
    );

    test('shareFileBytes stages the PDF bytes and deletes the file after '
        'the sheet resolves', () async {
      final bytes = <int>[0x25, 0x50, 0x44, 0x46]; // "%PDF"
      String? stagedPath;
      registerShareHandler(
        onHandoff: (path) {
          stagedPath = path;
          final staged = File(path);
          expect(
            staged.readAsBytesSync(),
            bytes,
            reason: 'the staged file carries the PDF content',
          );
        },
      );

      final shared = await shareFileBytes('cycle_pdf_test.pdf', bytes);

      expect(shared, isTrue, reason: 'a resolved sheet is a hand-off');
      expect(
        stagedPath,
        '${stagingDir.path}${Platform.pathSeparator}cycle_pdf_test.pdf',
        reason: 'the staged file lands in the platform temp directory',
      );
      expectStagedFileGone('cycle_pdf_test.pdf');
    });

    test(
      'shareFileBytes keeps the resolved-sheet contract on a dismissed sheet '
      '(the PDF route marks nothing)',
      () async {
        registerShareHandler(result: '');
        final bytes = <int>[0x25, 0x50, 0x44, 0x46]; // "%PDF"

        final shared = await shareFileBytes('cycle_pdf_dismissed.pdf', bytes);

        expect(
          shared,
          isTrue,
          reason:
              'the PDF hand-off reports a resolved sheet; unlike the JSON '
              'route it has no last-export instant to protect',
        );
        expectStagedFileGone('cycle_pdf_dismissed.pdf');
      },
    );

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        ..setMockMethodCallHandler(_pathProviderChannel, null)
        ..setMockMethodCallHandler(_sharePlusChannel, null);
      stagingDir.deleteSync(recursive: true);
    });
  });
}
