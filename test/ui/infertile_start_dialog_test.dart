// Widget tests of the add/edit dialog for "Unfruchtbare Zeit am
// Zyklusanfang": default effective date, explicit date override with the
// governed-cycle preview, past-cycle warning, days validation, optional
// trimmed note, helper and calculated suggestion names, warning save
// semantics, stored rule snapshot and the shared save-failure feedback.
import 'dart:async';

import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/database.dart';
import '../support/faulty_db.dart';
import '../support/infertile_start_harness.dart';
import '../support/provider_fixtures.dart';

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
    testWidgets('add defaults to the current cycle start before or on the '
        'governing limit day', (WidgetTester tester) async {
      for (final days in [8, 5]) {
        await openCard(
          tester,
          seed: (db) async {
            await seedCycleStart(db, cycleStart);
            await seedCycleStart(db, nextCycleStart);
            await seedInfertileStartEntries(db, [
              InfertileStartEntry(effectiveFrom: cycleStart, days: days),
            ]);
          },
          now: () => today,
        );
        await openAddDialog(tester);

        expect(
          dateButtonText(tester),
          dateText(cycleStart),
          reason: '$days days',
        );
      }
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
        tester.widget<Text>(pastWarning()).style!.color,
        Theme.of(tester.element(dialog())).colorScheme.error,
      );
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

    testWidgets('editing a past entry without changing date, days or note '
        'does not warn even when a rule snapshot is stored', (
      WidgetTester tester,
    ) async {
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
              ruleAtEntry: storedSnapshot(),
            ),
          ]);
        },
        now: () => today,
      );
      await openEditDialog(tester, earlierCycleStart);

      expect(pastWarning(), findsNothing);
    });

    testWidgets('an imported old or future entry opens the date picker', (
      WidgetTester tester,
    ) async {
      for (final day in [
        DateTime.utc(1990, 5, 15),
        DateTime.utc(2200, 5, 15),
      ]) {
        await openCard(
          tester,
          seed: (db) => seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: day, days: 4),
          ]),
          now: () => today,
        );
        await openEditDialog(tester, day);
        await tester.tap(dateButton());
        await tester.pumpAndSettle();

        expect(find.byType(DatePickerDialog), findsOneWidget);
      }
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

    testWidgets('invalid days are rejected without writing while the upper '
        'boundary value saves', (WidgetTester tester) async {
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );
      await openAddDialog(tester);
      final msg = deL10n.settingsInfertileStartDaysError(maxInfertileStartDays);

      for (final invalid in ['-1', 'abc', '401']) {
        await tester.enterText(daysField(), invalid);
        await tester.tap(saveButton());
        await tester.pumpAndSettle();

        expect(dialog(), findsOneWidget, reason: '$invalid keeps the dialog');
        expect(daysError(), findsOneWidget, reason: invalid);
        expect(textOf(tester, daysError()), msg, reason: invalid);
        expect(
          await db.infertileStartEntriesDao.allEntries(),
          isEmpty,
          reason: '$invalid writes nothing',
        );
      }

      await tester.enterText(daysField(), '400');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      expect(dialog(), findsNothing);
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.days, 400);
    });

    testWidgets('the note field caps input at the shared note length bound', (
      WidgetTester tester,
    ) async {
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );
      await openAddDialog(tester);

      expect(
        tester.widget<TextField>(noteField()).maxLength,
        maxInfertileStartNoteLength,
      );
      await tester.enterText(
        noteField(),
        'x' * (maxInfertileStartNoteLength + 50),
      );
      await tester.pump();
      expect(
        tester.widget<TextField>(noteField()).controller!.text.length,
        maxInfertileStartNoteLength,
      );
      await tester.enterText(daysField(), '5');
      await tester.tap(saveButton());
      await tester.pumpAndSettle();

      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.note, 'x' * maxInfertileStartNoteLength);
    });
  });

  group('rule helper and calculated suggestion', () {
    for (final (locale, l10n, helperLead, hintCopy, safetyCopy) in [
      (
        const Locale('de'),
        deL10n,
        'Wie viele Tage du am Anfang eines Zyklus als unfruchtbar annimmst',
        'Die App unterstützt dich mit Hinweisen, entscheidet aber nicht',
        'nach den NER-Regeln nicht 100 % sicher',
      ),
      (
        const Locale('en'),
        enL10n,
        'How many days at the beginning of a cycle you assume to be infertile',
        'The app supports you with hints but does not decide',
        'not 100% safe under the NER rules',
      ),
    ]) {
      testWidgets('${locale.languageCode} dialog shows one visible rule '
          'helper and the calculated suggestion names the governed rule', (
        WidgetTester tester,
      ) async {
        await openCard(
          tester,
          locale: locale,
          seed: (db) => seedCycleStart(db, cycleStart),
          now: () => today,
          observedCyclesOutsideApp: 12,
          shortestCycleLengthOutsideApp: 30,
        );
        await openAddDialog(tester);

        expect(ruleHelper(), findsOneWidget);
        final helperText = textOf(tester, ruleHelper())!;
        expect(helperText, contains(helperLead));
        expect(helperText, contains('MDR · Minus-20 · 6-Tage'));
        expect(helperText, contains(hintCopy));
        expect(helperText, contains(safetyCopy));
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
          textOf(tester, dialogLiveCheck()),
          l10n.settingsInfertileStartLiveRuleCheck(
            ruleText(l10n.settingsInfertileStartRuleMinus20, 6, l10n: l10n),
          ),
        );
        expect(
          textOf(tester, dialogLiveCheck()),
          contains(l10n.settingsInfertileStartRuleMinus20),
        );
      });
    }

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
        textOf(tester, dialogLiveCheck()),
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
        tester.widget<Text>(warning()).style!.color,
        Theme.of(tester.element(dialog())).colorScheme.error,
      );
      expect(
        textOf(tester, warning()),
        contains(deL10n.settingsInfertileStartDays(8)),
      );
      expect(textOf(tester, warning()), contains('Minus-20-Regel'));
      expect(
        textOf(tester, warning()),
        contains('über dem berechneten Vorschlag'),
      );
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

      expect(find.text(deL10n.saveFailed), findsOneWidget);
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
