// The settings pane's "Daten löschen" card and its confirmation dialog:
// danger-tinted, shows the counts of what will go, an explicit danger
// confirm with CANCEL as the default action, a SnackBar report afterwards,
// and a strong "export first" recommendation. Settings (and the onboarding
// flag) deliberately survive the wipe — see test/db/data_wipe_test.dart.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/settings_store.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/measurement_method.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';
import 'support/faulty_db.dart';
import 'support/finders.dart';

void main() {
  /// German device, already onboarded, seeded with two tracked days, two
  /// marks and a locale settings row (the locale row proves settings
  /// survive the wipe).
  Future<CycleDatabase> pumpSeededSettingsPane(
    WidgetTester tester, {
    CycleDatabase Function()? builder,
  }) async {
    CycleDatabase? db;
    Future<void> seed(CycleDatabase database) async {
      db = database;
      await database.entriesDao.upsertDaily(
        DailyEntry(
          date: DateTime.utc(2026, 9, 6),
          bbtC: 36.4,
          bleeding: Bleeding.light,
        ),
      );
      await database.entriesDao.upsertDaily(
        DailyEntry(date: DateTime.utc(2026, 9, 7), bbtC: 36.5),
      );
      await database.marksDao.addMark(
        DateTime.utc(2026, 9, 6),
        CycleMarkTypes.cycleStart,
      );
      await database.marksDao.addMark(
        DateTime.utc(2026, 9, 12),
        CycleMarkTypes.mucusPeakDay,
      );
      await database.measurementMethodsDao.upsertByDate(
        date: DateTime.utc(2026, 9, 6),
        route: MeasurementRoute.vaginal,
      );
      await SettingsStore(
        database.settingsDao,
      ).persistLocale(const Locale('de'));
    }

    await tester.pumpWidget(
      appScope(
        locale: const Locale('de'),
        onboardingCompleted: true,
        seed: seed,
        builder: builder,
      ),
    );
    await tester.pumpAndSettle();

    await openSettingsTab(tester);
    await scrollSettingsCardIntoView(
      tester,
      find.byKey(const ValueKey('settingsDeleteDataButton')),
    );
    return db!;
  }

  Future<void> openDialog(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('settingsDeleteDataButton')));
    await tester.pumpAndSettle();
  }

  testWidgets('cancel (the default action) keeps all data', (
    WidgetTester tester,
  ) async {
    final db = await pumpSeededSettingsPane(tester);
    await openDialog(tester);

    // The dialog states what will go (the counts of BOTH tables).
    expect(
      find.textContaining('2 Tagebucheinträge'),
      findsOneWidget,
      reason:
          'the confirmation dialog shows the count of diary entries '
          'to be wiped',
    );
    expect(
      find.textContaining('2 Markierungen'),
      findsOneWidget,
      reason:
          'the confirmation dialog shows the count of marks to be '
          'wiped',
    );
    expect(
      find.textContaining('1 Messmethode'),
      findsOneWidget,
      reason:
          'the confirmation dialog shows the count of stored method '
          'snapshots to be wiped',
    );

    // CANCEL is the default: tapping it closes the dialog without any
    // deletion.
    await tester.tap(find.byKey(const ValueKey('deleteDataCancel')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('deleteDataConfirm')),
      findsNothing,
      reason: 'cancelling closes the dialog',
    );
    expect(
      await db.entriesDao.allEntries(),
      hasLength(2),
      reason: 'cancel must touch nothing',
    );
    expect(
      await db.marksDao.allMarks(),
      hasLength(2),
      reason: 'cancel must touch nothing',
    );
  });

  testWidgets('explicit confirm wipes the tracked data, reports via '
      'SnackBar, keeps the settings, and providers re-emit', (
    WidgetTester tester,
  ) async {
    final db = await pumpSeededSettingsPane(tester);
    await openDialog(tester);

    await tester.tap(find.byKey(const ValueKey('deleteDataConfirm')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('gelöscht'),
      findsOneWidget,
      reason: 'the wipe reports what it did via a SnackBar',
    );
    expect(
      await db.entriesDao.allEntries(),
      isEmpty,
      reason:
          'the confirm button performs the wipe — the entries table '
          'is empty afterwards',
    );
    expect(
      await db.marksDao.allMarks(),
      isEmpty,
      reason: 'the wipe also clears the marks table',
    );
    expect(
      await db.measurementMethodsDao.allSnapshots(),
      isEmpty,
      reason: 'the wipe also clears the methods table',
    );
    expect(
      await db.settingsDao.readValue(SettingKeys.locale),
      '"de"',
      reason:
          'settings survive the wipe (user choices, onboarding flag '
          'included — see the wipe unit tests)',
    );

    // Providers re-emit: the Tagebuch (which watches the entries stream)
    // now shows the empty state instead of the seeded days.
    await tester.tap(navLabel('Tagebuch'));
    await tester.pumpAndSettle();
    // The empty-state line lives in the screen's scrollable below the
    // entry form — bring it into the built viewport range. The drag starts
    // LOW on the surface on purpose: the scrollable's center sits inside
    // the temperature wheel, and the wheel would scroll instead of the
    // list (same accommodation as the narrow-width diary form test).
    for (
      var i = 0;
      i < 50 && find.textContaining('Noch keine Einträge').evaluate().isEmpty;
      i++
    ) {
      await tester.dragFrom(const Offset(400, 500), const Offset(0, -200));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Noch keine Einträge'),
      findsOneWidget,
      reason:
          'the diary screen re-renders the post-wipe state through '
          'the re-emitting entries stream',
    );
  });

  testWidgets('a failing wipe reports a localized failure SnackBar, closes the '
      'dialog, and changes NOTHING (no unhandled error)', (
    WidgetTester tester,
  ) async {
    final faulty = FaultyCycleDatabase();
    final db = await pumpSeededSettingsPane(tester, builder: () => faulty);
    faulty.failWipe = true;

    await openDialog(tester);
    expect(find.byKey(const ValueKey('deleteDataConfirm')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('deleteDataConfirm')));
    await tester.pumpAndSettle();

    expect(
      tester.takeException(),
      isNull,
      reason:
          'the flow must catch its own failures — nothing may leak '
          'into the zone as an unhandled error',
    );
    expect(
      find.textContaining('Löschen fehlgeschlagen'),
      findsOneWidget,
      reason:
          'the failure is reported via the localized failure SnackBar '
          '(the same posture as the import flows: nothing was changed)',
    );
    expect(
      find.byKey(const ValueKey('deleteDataConfirm')),
      findsNothing,
      reason: 'the dialog is not stuck after the failure',
    );
    expect(
      await db.entriesDao.allEntries(),
      hasLength(2),
      reason:
          'the failed wipe must leave every seeded entry in place '
          '(the transaction is all-or-nothing and was never committed)',
    );
    expect(
      await db.marksDao.allMarks(),
      hasLength(2),
      reason: 'the failed wipe must leave every seeded mark in place',
    );
  });

  testWidgets(
    'a failing pre-read (before the dialog) reports the failure instead '
    'of aborting silently',
    (WidgetTester tester) async {
      final faulty = FaultyCycleDatabase();
      final db = await pumpSeededSettingsPane(tester, builder: () => faulty);
      faulty.failEntryReads = true;

      await tester.tap(find.byKey(const ValueKey('settingsDeleteDataButton')));
      await tester.pumpAndSettle();

      expect(
        tester.takeException(),
        isNull,
        reason:
            'a failure BEFORE the wipe (the dialog pre-count reads) is '
            'part of the same flow and must be caught, not leak unhandled',
      );
      expect(
        find.textContaining('Löschen fehlgeschlagen'),
        findsOneWidget,
        reason:
            'even a read failure before the dialog surfaces the '
            'localized failure SnackBar instead of a silently aborted flow',
      );
      expect(
        find.byKey(const ValueKey('deleteDataConfirm')),
        findsNothing,
        reason:
            'no confirmation dialog opened when the pre-read already '
            'failed',
      );
      faulty.failEntryReads = false;
      expect(
        await db.entriesDao.allEntries(),
        hasLength(2),
        reason: 'the failed read must not have touched the seeded entries',
      );
      expect(
        await db.marksDao.allMarks(),
        hasLength(2),
        reason: 'the failed read must not have touched the seeded marks',
      );
    },
  );
}
