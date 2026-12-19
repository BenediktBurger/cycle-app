// Widget tests of the add/edit dialog for "Unfruchtbare Zeit am
// Zyklusanfang": default effective date, explicit date override with the
// governed-cycle preview, past-cycle warning, days validation, optional
// trimmed note, helper and calculated suggestion names, warning save
// semantics, stored rule snapshot and the shared save-failure feedback.
import 'dart:async';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/l10n/app_localizations.dart';
import 'package:cycle_app/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../support/database.dart';
import '../support/faulty_db.dart';
import '../support/provider_fixtures.dart';
import '../support/viewport.dart';

final de = lookupAppLocalizations(const Locale('de'));

Finder card() => find.byKey(const ValueKey('infertileStartCard'));
Finder addButton() => find.byKey(const ValueKey('infertileStartAddButton'));
Finder editButton(String iso) =>
    find.byKey(ValueKey('infertileStartRowEdit-$iso'));
Finder row(String iso) => find.byKey(ValueKey('infertileStartRow-$iso'));
Finder dialog() => find.byType(AlertDialog);
Finder inDialog(Key key) =>
    find.descendant(of: dialog(), matching: find.byKey(key));
Finder dateButton() =>
    find.byKey(const ValueKey('infertileStartDialogDateButton'));
Finder daysField() =>
    find.byKey(const ValueKey('infertileStartDialogDaysField'));
Finder noteField() =>
    find.byKey(const ValueKey('infertileStartDialogNoteField'));
Finder daysError() =>
    find.byKey(const ValueKey('infertileStartDialogDaysError'));
Finder saveButton() => find.byKey(const ValueKey('infertileStartDialogSave'));
Finder deleteDialogButton() =>
    find.byKey(const ValueKey('infertileStartDialogDelete'));
Finder preview() => find.byKey(const ValueKey('infertileStartDialogPreview'));
Finder pastWarning() =>
    find.byKey(const ValueKey('infertileStartDialogPastWarning'));
Finder liveCheck() =>
    find.byKey(const ValueKey('infertileStartDialogLiveRuleCheck'));
Finder warning() => find.byKey(const ValueKey('infertileStartDialogWarning'));
Finder ruleHelper() =>
    find.byKey(const ValueKey('infertileStartDialogRuleHelper'));
Finder replaceConfirmButton() =>
    find.byKey(const ValueKey('infertileStartDialogReplaceConfirm'));
Finder replaceCancelButton() =>
    find.byKey(const ValueKey('infertileStartDialogReplaceCancel'));

String iso(DateTime date) => formatIsoDate(date);
String dateText(DateTime date) => DateFormat.yMd('de').format(date);
String? textOf(WidgetTester tester, Finder finder) =>
    tester.widget<Text>(finder).data;

String? dateButtonText(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: dateButton(), matching: find.byType(Text)),
    )
    .data;

String ruleText(String name, int? bound) => bound == null
    ? name
    : '$name — ${de.settingsInfertileStartRuleBound(bound)}';

Future<void> seedCycleStart(CycleDatabase db, DateTime start) async {
  await db.marksDao.addMark(start, CycleMarkTypes.cycleStart);
}

Future<CycleDatabase> openCard(
  WidgetTester tester, {
  Locale locale = const Locale('de'),
  Future<void> Function(CycleDatabase db)? seed,
  DateTime Function()? now,
  int? observedCyclesOutsideApp,
  int? evaluatedCyclesOutsideApp,
  int? shortestCycleLengthOutsideApp,
  int? earliestFirstHigherCycleDayOutsideApp,
  CycleDatabase Function()? builder,
  List<Override> overrides = const [],
  bool settle = true,
}) async {
  useTallSurface(tester, width: 900, height: 4200);
  late CycleDatabase db;
  await tester.pumpWidget(
    settingsHarness(
      locale: locale,
      seed: (database) async {
        db = database;
        await seed?.call(database);
      },
      builder: builder,
      now: now,
      observedCyclesOutsideApp: observedCyclesOutsideApp,
      evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
      shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
      earliestFirstHigherCycleDayOutsideApp:
          earliestFirstHigherCycleDayOutsideApp,
      overrides: overrides,
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
    await scrollSettingsCardIntoView(tester, card());
  } else {
    await tester.pump();
  }
  return db;
}

Future<void> openAddDialog(WidgetTester tester) async {
  await tester.tap(addButton());
  await tester.pumpAndSettle();
  expect(dialog(), findsOneWidget);
}

Future<void> openEditDialog(WidgetTester tester, DateTime day) async {
  await tester.tap(editButton(iso(day)));
  await tester.pumpAndSettle();
  expect(dialog(), findsOneWidget);
}

Future<void> pickDate(WidgetTester tester, int dayOfMonth) async {
  await tester.tap(dateButton());
  await tester.pumpAndSettle();
  expect(find.byType(DatePickerDialog), findsOneWidget);
  await tester.tap(find.text('$dayOfMonth').last, warnIfMissed: false);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'), warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  final cycleStart = DateTime.utc(2026, 3, 1);
  final nextCycleStart = DateTime.utc(2026, 4, 1);
  final today = DateTime.utc(2026, 3, 5);

  group('default effective date', () {
    testWidgets('add defaults to the current cycle start while today is '
        'before the governing limit day', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedCycleStart(db, nextCycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 8),
          ]);
        },
        now: () => today,
      );
      await openAddDialog(tester);

      expect(dateButtonText(tester), dateText(cycleStart));
    });

    testWidgets('add keeps the current cycle start when today is exactly the '
        'governing limit day', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedCycleStart(db, nextCycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 5),
          ]);
        },
        now: () => today,
      );
      await openAddDialog(tester);

      expect(dateButtonText(tester), dateText(cycleStart));
    });

    testWidgets('add defaults to the next existing cycle start after the '
        'limit day', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedCycleStart(db, nextCycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 2),
          ]);
        },
        now: () => today,
      );
      await openAddDialog(tester);

      expect(dateButtonText(tester), dateText(nextCycleStart));
    });

    testWidgets('add defaults to today after the limit day when no next '
        'cycle exists yet', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 2),
          ]);
        },
        now: () => today,
      );
      await openAddDialog(tester);

      expect(dateButtonText(tester), dateText(today));
    });

    testWidgets('add defaults to the next cycle start when a zero-day entry '
        'governs the current cycle', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedCycleStart(db, nextCycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 0),
          ]);
        },
        now: () => today,
      );
      await openAddDialog(tester);

      expect(dateButtonText(tester), dateText(nextCycleStart));
    });

    testWidgets('no-entry first setup defaults to the current cycle start', (
      WidgetTester tester,
    ) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedCycleStart(db, nextCycleStart);
        },
        now: () => today,
      );
      await openAddDialog(tester);

      expect(dateButtonText(tester), dateText(cycleStart));
    });

    testWidgets('no cycle yet defaults to today', (WidgetTester tester) async {
      await openCard(tester, now: () => today);
      await openAddDialog(tester);

      expect(dateButtonText(tester), dateText(today));
    });
  });

  group('governed-cycle preview and date override', () {
    testWidgets('preview names the governed cycle and an explicit date '
        'override changes it to the next cycle', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedCycleStart(db, nextCycleStart);
        },
        now: () => today,
      );
      await openAddDialog(tester);

      expect(
        textOf(tester, preview()),
        contains(dateText(cycleStart)),
        reason: 'the default current-cycle start governs the current cycle',
      );

      await pickDate(tester, 20);

      expect(dateButtonText(tester), dateText(DateTime.utc(2026, 3, 20)));
      expect(
        textOf(tester, preview()),
        contains(dateText(nextCycleStart)),
        reason: 'a mid-cycle date governs the next cycle, not the current one',
      );
      expect(pastWarning(), findsNothing);
    });

    testWidgets('a date after every existing cycle still allows saving and '
        'says no recorded cycle is eligible yet', (WidgetTester tester) async {
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );
      await openAddDialog(tester);

      await pickDate(tester, 20);
      final previewText = textOf(tester, preview())!;
      expect(
        previewText,
        contains('kein aufgezeichneter Zyklus'),
        reason: 'no existing cycle starts at or after the chosen date yet',
      );
      expect(previewText, contains('Gültigkeitsdatum'));
      expect(previewText, contains('neuerer Eintrag'));

      await tester.enterText(daysField(), '4');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.effectiveFrom, DateTime.utc(2026, 3, 20));
      expect(stored.single.days, 4);
    });

    testWidgets('editing a past entry previews its governed cycle and warns '
        'that past charts and PDFs may change', (WidgetTester tester) async {
      final earlierCycleStart = DateTime.utc(2026, 2, 1);
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, earlierCycleStart);
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(
              effectiveFrom: earlierCycleStart,
              days: 6,
              note: 'Alt',
            ),
          ]);
        },
        now: () => today,
      );
      await openEditDialog(tester, earlierCycleStart);
      await tester.enterText(noteField(), 'Neu');
      await tester.pump();
      expect(textOf(tester, preview()), contains(dateText(earlierCycleStart)));
      expect(pastWarning(), findsOneWidget);
      expect(
        textOf(tester, pastWarning()),
        contains('vergangene Zyklen'),
        reason: 'a candidate governing an ended/historical cycle warns',
      );
    });

    testWidgets('moving a past entry to a date that no longer governs its '
        'past cycle still warns', (WidgetTester tester) async {
      final earlierCycleStart = DateTime.utc(2026, 2, 1);
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, earlierCycleStart);
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: earlierCycleStart, days: 6),
          ]);
        },
        now: () => today,
      );
      await openEditDialog(tester, earlierCycleStart);
      await pickDate(tester, 20);

      expect(dateButtonText(tester), dateText(DateTime.utc(2026, 2, 20)));
      expect(
        pastWarning(),
        findsOneWidget,
        reason: 'the February cycle loses its entry when the date moves',
      );
    });
  });

  group('replacement confirmation', () {
    testWidgets('saving onto an occupied date asks before replacing and '
        'cancel keeps the existing entry', (WidgetTester tester) async {
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(
              effectiveFrom: cycleStart,
              days: 6,
              note: 'Alt',
            ),
          ]);
        },
        now: () => today,
      );
      await openAddDialog(tester);

      await tester.enterText(daysField(), '4');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      expect(replaceConfirmButton(), findsOneWidget);

      await tester.tap(replaceCancelButton());
      await tester.pumpAndSettle();
      expect(replaceConfirmButton(), findsNothing);
      expect(dialog(), findsOneWidget);
      final unchanged = await db.infertileStartEntriesDao.allEntries();
      expect(unchanged.single.days, 6);
      expect(unchanged.single.note, 'Alt');

      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      await tester.tap(replaceConfirmButton());
      await tester.pumpAndSettle();

      expect(dialog(), findsNothing);
      final replaced = await db.infertileStartEntriesDao.allEntries();
      expect(replaced, hasLength(1));
      expect(replaced.single.effectiveFrom, cycleStart);
      expect(replaced.single.days, 4);
      expect(replaced.single.note, isNull);
    });

    testWidgets('editing an entry while keeping its own date does not ask to '
        'replace it', (WidgetTester tester) async {
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 6),
          ]);
        },
        now: () => today,
      );
      await openEditDialog(tester, cycleStart);

      await tester.enterText(daysField(), '5');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      expect(replaceConfirmButton(), findsNothing);
      expect(dialog(), findsNothing);
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.days, 5);
    });

    testWidgets('moving an entry onto another entry’s date asks before '
        'replacing the other entry', (WidgetTester tester) async {
      final occupied = DateTime.utc(2026, 3, 20);
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 6),
            InfertileStartEntry(effectiveFrom: occupied, days: 8),
          ]);
        },
        now: () => today,
      );
      await openEditDialog(tester, cycleStart);
      await pickDate(tester, 20);
      await tester.enterText(daysField(), '4');

      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      expect(replaceConfirmButton(), findsOneWidget);

      await tester.tap(replaceConfirmButton());
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored, hasLength(1));
      expect(stored.single.effectiveFrom, occupied);
      expect(stored.single.days, 4);
    });
  });

  group('input availability', () {
    testWidgets('a failed history read disables Save and offers a retry '
        'that restores a saveable form', (WidgetTester tester) async {
      final historyRetry = StreamRetryFixture<InfertileStartEntry>(const []);
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
        overrides: [
          infertileStartEntriesProvider.overrideWith(
            (ref) => historyRetry.stream(),
          ),
        ],
      );
      await openAddDialog(tester);

      const errorKey = ValueKey('infertileStartEntriesStreamLoadError');
      final loadError = inDialog(errorKey);
      expect(loadError, findsOneWidget);
      expect(tester.widget<FilledButton>(saveButton()).onPressed, isNull);

      await tester.tap(
        inDialog(const ValueKey('infertileStartEntriesStreamRetryButton')),
      );
      await tester.pumpAndSettle();

      expect(historyRetry.attempts, 2);
      expect(loadError, findsNothing);
      expect(tester.widget<FilledButton>(saveButton()).onPressed, isNotNull);
      await tester.enterText(daysField(), '5');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.days, 5);
    });

    testWidgets('a failed cycle-input read disables Save and offers a retry', (
      WidgetTester tester,
    ) async {
      final marksRetry = StreamRetryFixture<CycleMark>(const []);
      await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
        overrides: [marksProvider.overrideWith((ref) => marksRetry.stream())],
      );
      await openAddDialog(tester);

      const errorKey = ValueKey('marksStreamLoadError');
      final loadError = inDialog(errorKey);
      expect(loadError, findsOneWidget);
      expect(tester.widget<FilledButton>(saveButton()).onPressed, isNull);

      await tester.tap(inDialog(const ValueKey('marksStreamRetryButton')));
      await tester.pumpAndSettle();

      expect(marksRetry.attempts, 2);
      expect(loadError, findsNothing);
      expect(tester.widget<FilledButton>(saveButton()).onPressed, isNotNull);
      expect(daysField(), findsOneWidget);
    });

    testWidgets('pending reads keep Save disabled until successful empty '
        'data arrives', (WidgetTester tester) async {
      final history = StreamController<List<InfertileStartEntry>>();
      addTearDown(history.close);
      await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
        overrides: [
          infertileStartEntriesProvider.overrideWith((ref) => history.stream),
        ],
        settle: false,
      );
      await tester.tap(addButton());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(dialog(), findsOneWidget);
      expect(tester.widget<FilledButton>(saveButton()).onPressed, isNull);

      history.add(const []);
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(saveButton()).onPressed, isNotNull);
      expect(daysField(), findsOneWidget);
    });
  });

  group('editing and deletion', () {
    testWidgets('editing preserves the seeded days and note and the dialog '
        'allows deleting the entry', (WidgetTester tester) async {
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(
              effectiveFrom: cycleStart,
              days: 7,
              note: 'Alt',
            ),
          ]);
        },
        now: () => today,
      );
      await openEditDialog(tester, cycleStart);

      expect(tester.widget<TextField>(daysField()).controller?.text, '7');
      expect(tester.widget<TextField>(noteField()).controller?.text, 'Alt');
      expect(dateButtonText(tester), dateText(cycleStart));

      await tester.tap(deleteDialogButton());
      await tester.pumpAndSettle();

      expect(dialog(), findsNothing);
      expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
      expect(row(iso(cycleStart)), findsNothing);
    });
  });

  group('validation and note normalization', () {
    testWidgets('zero days is allowed and an empty note is stored as null', (
      WidgetTester tester,
    ) async {
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );
      await openAddDialog(tester);

      await tester.enterText(daysField(), '0');
      await tester.enterText(noteField(), '   ');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      expect(dialog(), findsNothing);
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.days, 0);
      expect(stored.single.note, isNull);
    });

    testWidgets('negative days is rejected and keeps the dialog open without '
        'writing anything', (WidgetTester tester) async {
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );
      await openAddDialog(tester);

      await tester.enterText(daysField(), '-1');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      expect(dialog(), findsOneWidget);
      expect(daysError(), findsOneWidget);
      final msg = de.settingsInfertileStartDaysError(maxInfertileStartDays);
      expect(textOf(tester, daysError()), msg);
      expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
    });

    testWidgets('a non-numeric days value is rejected like a negative one', (
      WidgetTester tester,
    ) async {
      await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );
      await openAddDialog(tester);

      await tester.enterText(daysField(), 'abc');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      expect(dialog(), findsOneWidget);
      expect(daysError(), findsOneWidget);
    });

    testWidgets('the optional note is trimmed on save', (
      WidgetTester tester,
    ) async {
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );
      await openAddDialog(tester);

      await tester.enterText(daysField(), '5');
      await tester.enterText(noteField(), '  Begründung  ');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.note, 'Begründung');
    });
  });

  group('rule helper and calculated suggestion', () {
    testWidgets('the dialog shows one visible rule helper and the calculated '
        'suggestion names the governed rule', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
      );
      await openAddDialog(tester);

      expect(ruleHelper(), findsOneWidget);
      final helperText = textOf(tester, ruleHelper())!;
      expect(helperText, contains('MDR · Minus-20 · 6-Tage'));
      expect(
        helperText,
        contains(
          'Die App unterstützt dich mit Hinweisen, entscheidet aber nicht',
        ),
      );
      expect(helperText, contains('nach den NER-Regeln nicht 100 % sicher'));
      expect(helperText, isNot(contains('gibt nur Hinweise')));
      expect(helperText, isNot(contains('ausdrücklich')));
      expect(helperText, isNot(contains('SUZ')));
      expect(helperText, isNot(contains('Buch')));
      expect(helperText, isNot(contains('Kurs')));
      expect(helperText, isNot(contains('fragt es nicht mehr ab')));
      expect(helperText, isNot(contains('Berechneter Vorschlag')));
      expect(helperText, isNot(contains('Regelvorschlag')));
      expect(helperText, isNot(contains('Live-Prüfung')));
      expect(
        find.descendant(
          of: dialog(),
          matching: find.byWidgetPredicate(
            (widget) => widget is Tooltip && widget.message == helperText,
          ),
        ),
        findsNothing,
        reason: 'the helper is not repeated in a tooltip',
      );
      expect(
        find.descendant(of: dialog(), matching: find.text(helperText)),
        findsOneWidget,
        reason: 'the helper appears once in the dialog',
      );
      expect(
        textOf(tester, liveCheck()),
        'Berechneter Vorschlag: '
        '${ruleText(de.settingsInfertileStartRuleMinus20, 6)}',
      );
      expect(textOf(tester, liveCheck()), contains('Minus-20-Regel'));
      expect(find.textContaining('Live-Prüfung'), findsNothing);
    });

    testWidgets('English helper and suggestion use calculated-suggestion '
        'wording', (WidgetTester tester) async {
      final en = lookupAppLocalizations(const Locale('en'));
      await openCard(
        tester,
        locale: const Locale('en'),
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
      );
      await openAddDialog(tester);

      final helperText = textOf(tester, ruleHelper())!;
      expect(
        helperText,
        contains(
          'How many days at the beginning of a cycle you assume to be '
          'infertile',
        ),
      );
      expect(helperText, contains('MDR · Minus-20 · 6-Tage'));
      expect(
        helperText,
        contains('The app supports you with hints but does not decide'),
      );
      expect(helperText, contains('not 100% safe under the NER rules'));
      expect(helperText, isNot(contains('only gives hints')));
      expect(helperText, isNot(contains('explicitly')));
      expect(helperText, isNot(contains('SUZ')));
      expect(helperText, isNot(contains('book')));
      expect(helperText, isNot(contains('course')));
      expect(helperText, isNot(contains('no longer asks')));
      expect(helperText, isNot(contains('Calculated suggestion')));
      expect(helperText, isNot(contains('Rule suggestion')));
      expect(
        textOf(tester, liveCheck()),
        'Calculated suggestion: ${en.settingsInfertileStartRuleMinus20} — '
        '${en.settingsInfertileStartRuleBound(6)}',
      );
      expect(textOf(tester, liveCheck()), isNot(contains('Live rule check')));
    });

    testWidgets('uses evaluated outside cycles and outside earliest in the '
        'live suggestion and stores them in the snapshot', (
      WidgetTester tester,
    ) async {
      final first = DateTime.utc(2026, 1, 1);
      final currentStart = DateOnly.addDays(first, 11 * 28);
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedEvaluatedCycles(db, count: 11, firstStart: first);
          await seedCycleStart(db, currentStart);
        },
        now: () => DateOnly.addDays(currentStart, 5),
        evaluatedCyclesOutsideApp: 1,
        earliestFirstHigherCycleDayOutsideApp: 13,
      );
      await openAddDialog(tester);

      await tester.enterText(daysField(), '8');
      await tester.pumpAndSettle();

      expect(
        textOf(tester, liveCheck()),
        'Berechneter Vorschlag: Modifizierte Döring-Regel (MDR) — '
        'höchstens 6 Tage',
      );
      expect(warning(), findsOneWidget);
      expect(
        textOf(tester, warning()),
        contains('Modifizierte Döring-Regel (MDR)'),
      );
      expect(
        tester.widget<FilledButton>(saveButton()).onPressed,
        isNotNull,
        reason: 'a rule warning never disables saving',
      );

      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      final stored = (await db.infertileStartEntriesDao.allEntries()).single;
      expect(stored.days, 8);
      expect(stored.ruleKind, InfertileStartRuleKind.doring.name);
      expect(stored.ruleBound, 6);
      expect(stored.ruleInputs, contains('"evaluated_cycles_outside_app":1'));
      expect(stored.ruleInputs, contains('"earliest_first_higher_day":13'));

      await openEditDialog(tester, currentStart);
      await tester.enterText(daysField(), '7');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      final edited = (await db.infertileStartEntriesDao.allEntries()).single;
      expect(edited.days, 7);
      expect(edited.ruleKind, InfertileStartRuleKind.doring.name);
      expect(edited.ruleBound, 6);
      expect(edited.ruleInputs, contains('"evaluated_cycles_outside_app":1'));
      expect(edited.ruleInputs, contains('"earliest_first_higher_day":13'));
    });

    testWidgets('outside evaluated cycles without an outside earliest leave '
        'the dialog suggestion not established', (WidgetTester tester) async {
      final first = DateTime.utc(2026, 1, 1);
      final currentStart = DateOnly.addDays(first, 11 * 28);
      await openCard(
        tester,
        seed: (db) async {
          await seedEvaluatedCycles(db, count: 11, firstStart: first);
          await seedCycleStart(db, currentStart);
        },
        now: () => DateOnly.addDays(currentStart, 5),
        evaluatedCyclesOutsideApp: 1,
      );
      await openAddDialog(tester);

      await tester.enterText(daysField(), '8');
      await tester.pumpAndSettle();

      final text = textOf(tester, liveCheck())!;
      expect(text, 'Berechneter Vorschlag: nicht gesichert');
      expect(text.contains('6'), isFalse);
      expect(warning(), findsNothing);
    });

    testWidgets('a value above the live bound warns but Save stays enabled, '
        'stores the original days and records the rule snapshot', (
      WidgetTester tester,
    ) async {
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
      );
      await openAddDialog(tester);

      await tester.enterText(daysField(), '8');
      await tester.pumpAndSettle();

      expect(warning(), findsOneWidget);
      expect(
        textOf(tester, warning()),
        contains(de.settingsInfertileStartDays(8)),
      );
      expect(textOf(tester, warning()), contains('Minus-20-Regel'));
      expect(
        textOf(tester, warning()),
        contains('über dem berechneten Vorschlag'),
      );
      expect(textOf(tester, warning()), isNot(contains('Regelvorschlag')));
      expect(
        tester.widget<FilledButton>(saveButton()).onPressed,
        isNotNull,
        reason: 'a rule warning never disables saving',
      );

      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      expect(dialog(), findsNothing);
      final stored = (await db.infertileStartEntriesDao.allEntries()).single;
      expect(stored.days, 8, reason: 'the original days value is stored');
      expect(stored.ruleKind, InfertileStartRuleKind.minus20.name);
      expect(stored.ruleBound, 6);
      expect(stored.ruleInputs, contains('"observed_cycles_outside_app":12'));
    });
  });

  group('busy state', () {
    testWidgets('save disables the date and write controls until the write '
        'completes', (WidgetTester tester) async {
      final faulty = FaultyCycleDatabase();
      final gate = Completer<void>();
      faulty.infertileStartWriteGate = gate;
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
        builder: () => faulty,
      );
      await openAddDialog(tester);
      await tester.enterText(daysField(), '5');

      await tester.tap(saveButton());
      await tester.pump();

      expect(tester.widget<FilledButton>(saveButton()).onPressed, isNull);
      expect(tester.widget<TextButton>(dateButton()).onPressed, isNull);
      expect(tester.widget<TextField>(daysField()).enabled, isFalse);
      expect(tester.widget<TextField>(noteField()).enabled, isFalse);

      gate.complete();
      await tester.pumpAndSettle();

      expect(dialog(), findsNothing);
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.days, 5);
    });

    testWidgets('delete shares the busy guard and disables the date and write '
        'controls while it runs', (WidgetTester tester) async {
      final faulty = FaultyCycleDatabase();
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 6),
          ]);
        },
        now: () => today,
        builder: () => faulty,
      );
      await openEditDialog(tester, cycleStart);
      final gate = Completer<void>();
      faulty.infertileStartWriteGate = gate;

      await tester.tap(deleteDialogButton());
      await tester.pump();

      expect(tester.widget<FilledButton>(saveButton()).onPressed, isNull);
      expect(tester.widget<TextButton>(dateButton()).onPressed, isNull);
      expect(tester.widget<TextButton>(deleteDialogButton()).onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();

      expect(dialog(), findsNothing);
      expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
    });
  });

  group('save failure', () {
    testWidgets('a failed save shows saveFailed, keeps the dialog open and '
        'allows retrying', (WidgetTester tester) async {
      final faulty = FaultyCycleDatabase();
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
        builder: () => faulty,
      );
      await openAddDialog(tester);
      await tester.enterText(daysField(), '5');

      faulty.failInfertileStartUpsert = true;
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      expect(find.text(de.saveFailed), findsOneWidget);
      expect(
        dialog(),
        findsOneWidget,
        reason: 'a failed save must not close the dialog',
      );
      expect(
        tester.widget<FilledButton>(saveButton()).onPressed,
        isNotNull,
        reason: 'the busy flag clears on failure so Save can retry',
      );
      expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);

      faulty.failInfertileStartUpsert = false;
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      expect(dialog(), findsNothing);
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.days, 5);
    });
  });
}
