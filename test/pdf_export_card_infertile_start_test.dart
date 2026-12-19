// Widget tests of the PDF-export card's infertile-start wiring: the card
// watches the entries stream, resolves its history into the model's
// per-cycle facts, gates both hand-offs on the entries stream alongside the
// methods stream, and exports an empty history normally.
import 'dart:async';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/measurement_method.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/pdf_export_model.dart';
import 'package:cycle_app/providers.dart';
import 'package:cycle_app/ui/file_transfer_io.dart'
    show canShareFileOverride, saveFileBytesOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';
import 'support/finders.dart';
import 'support/provider_fixtures.dart';
import 'support/viewport.dart';

DateTime d(int month, int day) => DateTime.utc(2026, month, day);

const List<int> fakePdfBytes = [37, 80, 68, 70, 45, 102, 97, 107, 101];

List<DailyEntry> cardEntries() => [
  for (var i = 0; i < 28; i++) DailyEntry(date: d(3, 1 + i), bbtC: 36.5),
  for (var i = 0; i < 28; i++) DailyEntry(date: d(3, 29 + i), bbtC: 36.6),
  for (var i = 0; i < 5; i++) DailyEntry(date: d(4, 26 + i), bbtC: 36.7),
];

List<CycleMark> cardMarks() => [
  CycleMark(date: d(3, 1), type: CycleMarkTypes.cycleStart),
  CycleMark(date: d(3, 29), type: CycleMarkTypes.cycleStart),
  CycleMark(date: d(4, 26), type: CycleMarkTypes.cycleStart),
];

Future<void> seedCycles(CycleDatabase db) async {
  for (final entry in cardEntries()) {
    await db.entriesDao.upsertDaily(entry);
  }
  for (final mark in cardMarks()) {
    await db.marksDao.addMark(mark.date, mark.type);
  }
}

class CapturedRun {
  PdfExportModel? model;
}

void stubSaveFile({List<String>? filenames}) {
  saveFileBytesOverride = (filename, bytes) async {
    filenames?.add(filename);
    return true;
  };
  addTearDown(() => saveFileBytesOverride = null);
}

Future<CycleDatabase> pumpCard(
  WidgetTester tester, {
  Future<void> Function(CycleDatabase db)? seed,
  List<CapturedRun>? runSink,
  Stream<List<InfertileStartEntry>>? infertileStartEntriesStream,
  Stream<List<InfertileStartEntry>> Function()?
  infertileStartEntriesStreamFactory,
  Stream<List<MeasurementMethodSnapshot>>? measurementMethodsStream,
  bool settle = true,
}) async {
  useTallSurface(tester, width: 900, height: 4200);
  late CycleDatabase db;
  await tester.pumpWidget(
    settingsHarness(
      locale: const Locale('en'),
      now: () => DateTime.utc(2026, 5, 1, 10),
      seed: (database) async {
        db = database;
        await seed?.call(database);
      },
      overrides: [
        pdfExportNamePin('Maria Muster'),
        pdfExportBirthDatePin(DateTime.utc(1990, 1, 2)),
        if (infertileStartEntriesStream != null)
          infertileStartEntriesProvider.overrideWith(
            (ref) => infertileStartEntriesStream,
          ),
        if (infertileStartEntriesStreamFactory != null)
          infertileStartEntriesProvider.overrideWith(
            (ref) => infertileStartEntriesStreamFactory(),
          ),
        if (measurementMethodsStream != null)
          measurementMethodsProvider.overrideWith(
            (ref) => measurementMethodsStream,
          ),
        pdfDocumentBuilderProvider.overrideWith(
          (ref) => (model, options, fontBytes) async {
            final run = (runSink == null || runSink.isEmpty)
                ? null
                : runSink.removeAt(0);
            run?.model = model;
            return fakePdfBytes;
          },
        ),
      ],
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
    await scrollSettingsCardIntoView(tester, pdfExportButton());
  } else {
    await tester.pump();
  }
  return db;
}

void main() {
  setUp(() => canShareFileOverride = true);
  tearDown(() => canShareFileOverride = null);

  testWidgets('the card watches the entries stream and resolves history into '
      'captured model facts', (WidgetTester tester) async {
    final run = CapturedRun();
    stubSaveFile();

    final db = await pumpCard(
      tester,
      runSink: [run],
      seed: (database) async {
        await seedCycles(database);
        await seedInfertileStartEntries(database, [
          InfertileStartEntry(
            effectiveFrom: d(3, 1),
            days: 8,
            note: 'Postpill',
          ),
        ]);
      },
    );

    await seedInfertileStartEntries(db, [
      InfertileStartEntry(effectiveFrom: d(4, 20), days: 5, note: 'Neu'),
    ]);
    await tester.pumpAndSettle();

    await tester.tap(pdfExportButton());
    await tester.pumpAndSettle();

    expect(run.model, isNotNull);
    expect(run.model!.infertileStarts, [
      (days: 8, note: 'Postpill'),
      (days: 8, note: 'Postpill'),
      (days: 5, note: 'Neu'),
    ]);
  });

  testWidgets(
    'both export hand-offs stay disabled until the entries stream delivers '
    'alongside the methods stream, then export with the entries',
    (WidgetTester tester) async {
      final startsCtrl = StreamController<List<InfertileStartEntry>>();
      final methodsCtrl = StreamController<List<MeasurementMethodSnapshot>>();
      addTearDown(() {
        startsCtrl.close();
        methodsCtrl.close();
      });
      final run = CapturedRun();
      stubSaveFile();

      await pumpCard(
        tester,
        seed: seedCycles,
        runSink: [run],
        infertileStartEntriesStream: startsCtrl.stream,
        measurementMethodsStream: methodsCtrl.stream,
        settle: false,
      );

      expect(
        tester.widget<FilledButton>(pdfExportButton()).onPressed,
        isNull,
        reason: 'save waits for the entries stream',
      );
      expect(
        tester.widget<FilledButton>(pdfExportShareButton()).onPressed,
        isNull,
        reason: 'share waits for the entries stream',
      );

      methodsCtrl.add(const []);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.widget<FilledButton>(pdfExportButton()).onPressed,
        isNull,
        reason: 'methods delivered is not enough while entries are loading',
      );
      expect(
        tester.widget<FilledButton>(pdfExportShareButton()).onPressed,
        isNull,
        reason: 'share stays gated on the entries stream too',
      );

      startsCtrl.add([
        InfertileStartEntry(effectiveFrom: d(3, 1), days: 6, note: 'Basis'),
      ]);
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(pdfExportButton()).onPressed,
        isNotNull,
        reason: 'the delivered entries stream unlocks the hand-offs',
      );
      expect(
        tester.widget<FilledButton>(pdfExportShareButton()).onPressed,
        isNotNull,
        reason: 'share unlocks with the delivered entries stream too',
      );

      await tester.tap(pdfExportButton());
      await tester.pumpAndSettle();
      expect(run.model!.infertileStarts, [
        (days: 6, note: 'Basis'),
        (days: 6, note: 'Basis'),
        (days: 6, note: 'Basis'),
      ]);
    },
  );

  testWidgets('an empty entries history exports normally', (
    WidgetTester tester,
  ) async {
    final startsCtrl = StreamController<List<InfertileStartEntry>>();
    addTearDown(startsCtrl.close);
    final run = CapturedRun();
    final saves = <String>[];
    stubSaveFile(filenames: saves);

    await pumpCard(
      tester,
      seed: seedCycles,
      runSink: [run],
      infertileStartEntriesStream: startsCtrl.stream,
      settle: false,
    );

    expect(
      tester.widget<FilledButton>(pdfExportButton()).onPressed,
      isNull,
      reason: 'save still waits for the entries stream to deliver',
    );

    startsCtrl.add(const []);
    await tester.pumpAndSettle();

    expect(
      tester.widget<FilledButton>(pdfExportButton()).onPressed,
      isNotNull,
      reason: 'an empty delivered entries history is ready',
    );
    expect(
      tester.widget<FilledButton>(pdfExportShareButton()).onPressed,
      isNotNull,
      reason: 'an empty delivered entries history is ready for share too',
    );

    await tester.tap(pdfExportButton());
    await tester.pumpAndSettle();

    expect(saves, hasLength(1));
    expect(run.model!.infertileStarts, [null, null, null]);
    expect(find.text('File saved.'), findsOneWidget);
  });

  testWidgets(
    'a failed entries stream keeps both hand-offs disabled while surfacing '
    'the failure and a retry that unlocks the export',
    (WidgetTester tester) async {
      final retry = StreamRetryFixture<InfertileStartEntry>(const []);
      stubSaveFile();

      await pumpCard(
        tester,
        seed: seedCycles,
        infertileStartEntriesStreamFactory: retry.stream,
      );

      expect(
        tester.widget<FilledButton>(pdfExportButton()).onPressed,
        isNull,
        reason: 'a failed entries stream keeps save disabled',
      );
      expect(
        tester.widget<FilledButton>(pdfExportShareButton()).onPressed,
        isNull,
        reason: 'a failed entries stream keeps share disabled',
      );
      final cardFinder = find.byKey(const ValueKey('pdfExportCard'));
      final loadError = find.descendant(
        of: cardFinder,
        matching: find.byKey(
          const ValueKey('infertileStartEntriesStreamLoadError'),
        ),
      );
      expect(loadError, findsOneWidget);

      final retryButton = find.descendant(
        of: cardFinder,
        matching: find.byKey(
          const ValueKey('infertileStartEntriesStreamRetryButton'),
        ),
      );
      await tester.ensureVisible(retryButton);
      await tester.tap(retryButton);
      await tester.pumpAndSettle();

      expect(retry.attempts, 2);
      expect(loadError, findsNothing);
      expect(
        tester.widget<FilledButton>(pdfExportButton()).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<FilledButton>(pdfExportShareButton()).onPressed,
        isNotNull,
      );
    },
  );
}
