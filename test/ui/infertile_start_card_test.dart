// The dedicated "Unfruchtbare Zeit am Zyklusanfang" settings card: prominent
// current value, effective-dated history with stored rule snapshots,
// add/edit/delete actions through the provider CRUD seam, the read-only
// paper-history honesty note and the calculated suggestion with its
// persistent warning that never rewrites the stored value.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/l10n/app_localizations.dart';
import 'package:cycle_app/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../support/database.dart';
import '../support/viewport.dart';

final de = lookupAppLocalizations(const Locale('de'));

Finder card() => find.byKey(const ValueKey('infertileStartCard'));
Finder helper() => find.byKey(const ValueKey('infertileStartRuleHelper'));
Finder currentValue() =>
    find.byKey(const ValueKey('infertileStartCurrentValue'));
Finder validSince() => find.byKey(const ValueKey('infertileStartValidSince'));
Finder currentNote() => find.byKey(const ValueKey('infertileStartCurrentNote'));
Finder liveCheck() => find.byKey(const ValueKey('infertileStartLiveRuleCheck'));
Finder liveWarning() => find.byKey(const ValueKey('infertileStartLiveWarning'));
Finder paperHistoryNote() =>
    find.byKey(const ValueKey('infertileStartPaperHistoryNote'));
Finder addButton() => find.byKey(const ValueKey('infertileStartAddButton'));
Finder row(String iso) => find.byKey(ValueKey('infertileStartRow-$iso'));
Finder rowDate(String iso) =>
    find.byKey(ValueKey('infertileStartRowDate-$iso'));
Finder rowDays(String iso) =>
    find.byKey(ValueKey('infertileStartRowDays-$iso'));
Finder rowNote(String iso) =>
    find.byKey(ValueKey('infertileStartRowNote-$iso'));
Finder rowRule(String iso) =>
    find.byKey(ValueKey('infertileStartRowRule-$iso'));
Finder editButton(String iso) =>
    find.byKey(ValueKey('infertileStartRowEdit-$iso'));
Finder deleteButton(String iso) =>
    find.byKey(ValueKey('infertileStartRowDelete-$iso'));
Finder dialog() => find.byType(AlertDialog);
Finder dialogDaysField() =>
    find.byKey(const ValueKey('infertileStartDialogDaysField'));
Finder dialogNoteField() =>
    find.byKey(const ValueKey('infertileStartDialogNoteField'));
Finder dialogSaveButton() =>
    find.byKey(const ValueKey('infertileStartDialogSave'));

String iso(DateTime date) => formatIsoDate(date);
String dateText(DateTime date) => DateFormat.yMd('de').format(date);

String ruleText(String name, int? bound) => bound == null
    ? name
    : '$name — ${de.settingsInfertileStartRuleBound(bound)}';

RuleSnapshot storedSnapshot({
  InfertileStartRuleKind kind = InfertileStartRuleKind.doring,
  int? bound = 5,
}) => RuleSnapshot(
  kind: kind,
  bound: bound,
  evaluatedCycles: 14,
  inAppCompletedCycles: 16,
  observedCyclesOutsideApp: 3,
  shortestCycle: 27,
  earliestFirstHigherDay: 13,
);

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
}) async {
  useTallSurface(tester, width: 900, height: 4200);
  CycleDatabase? db;
  await tester.pumpWidget(
    settingsHarness(
      locale: locale,
      seed: (database) async {
        db = database;
        await seed?.call(database);
      },
      now: now,
      observedCyclesOutsideApp: observedCyclesOutsideApp,
      evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
      shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
      earliestFirstHigherCycleDayOutsideApp:
          earliestFirstHigherCycleDayOutsideApp,
    ),
  );
  await tester.pumpAndSettle();
  await scrollSettingsCardIntoView(tester, card());
  return db!;
}

String? textOf(WidgetTester tester, Finder finder) =>
    tester.widget<Text>(finder).data;

void main() {
  final cycleStart = DateTime.utc(2026, 3, 1);
  final today = DateTime.utc(2026, 3, 5);

  group('card structure and honesty', () {
    testWidgets('renders the dedicated title, rule helper and read-only '
        'paper-history note while the paper-history card stays', (
      WidgetTester tester,
    ) async {
      await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );

      expect(card(), findsOneWidget);
      expect(find.text('Unfruchtbare Zeit am Zyklusanfang'), findsOneWidget);
      expect(helper(), findsOneWidget);
      final helperText = textOf(tester, helper())!;
      expect(
        helperText,
        contains('MDR · Minus-20 · 6-Tage'),
        reason: 'the helper names the three rule families',
      );
      expect(helperText, contains('Berechneter Vorschlag'));
      expect(helperText, contains('Buch'));
      expect(helperText, contains('Kurs'));
      expect(helperText, contains('nicht 100 % sicher'));
      expect(helperText, isNot(contains('Regelvorschlag')));
      expect(helperText, isNot(contains('Live-Prüfung')));
      expect(
        find.descendant(
          of: card(),
          matching: find.byWidgetPredicate(
            (widget) => widget is Tooltip && widget.message == helperText,
          ),
        ),
        findsNothing,
        reason: 'the helper text is not repeated in a tooltip',
      );
      expect(
        find.descendant(of: card(), matching: find.text(helperText)),
        findsOneWidget,
        reason: 'the helper appears once on the card',
      );
      expect(find.textContaining('Regelvorschlag'), findsNothing);
      expect(find.textContaining('Live-Prüfung'), findsNothing);
      expect(paperHistoryNote(), findsOneWidget);
      final noteText = textOf(tester, paperHistoryNote())!;
      expect(
        noteText,
        de.settingsInfertileStartPaperHistoryNote,
        reason: 'the card explains the read-only paper-history stance',
      );
      expect(noteText, contains('abgeschlossene'));
      expect(noteText, contains('ausgewertete'));
      expect(noteText, contains('ausdrücklich'));
      expect(noteText, contains('12-Zyklen-Grenze'));
      expect(noteText, contains('nur'));
      expect(noteText, contains('fehlt'));
      expect(noteText, contains('unbekannt'));
      expect(noteText, contains('nicht 100 % sicher'));
      expect(
        find.byKey(const ValueKey('paperHistoryCard')),
        findsOneWidget,
        reason: 'the existing paper-history card stays in place',
      );
    });

    testWidgets('renders the current value and history rows with date, days, '
        'note and stored rule snapshot', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(
              effectiveFrom: cycleStart,
              days: 8,
              note: 'Postpill',
              ruleAtEntry: storedSnapshot(),
            ),
          ]);
        },
        now: () => today,
      );

      expect(
        textOf(tester, currentValue()),
        'Aktueller Wert: 8 Tage (nicht gesichert)',
      );
      expect(
        textOf(tester, validSince()),
        'Gültig seit ${dateText(cycleStart)}',
      );
      expect(textOf(tester, currentNote()), 'Postpill');

      final isoDay = iso(cycleStart);
      expect(row(isoDay), findsOneWidget);
      expect(textOf(tester, rowDate(isoDay)), dateText(cycleStart));
      expect(textOf(tester, rowDays(isoDay)), de.settingsInfertileStartDays(8));
      expect(textOf(tester, rowNote(isoDay)), 'Postpill');
      expect(
        textOf(tester, rowRule(isoDay)),
        de.settingsInfertileStartHistoryStoredRule(
          ruleText(de.settingsInfertileStartRuleDoring, 5),
        ),
        reason: 'the history shows the rule snapshot recorded at save time',
      );
    });

    testWidgets('renders no current value when no entry governs the current '
        'cycle', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );

      expect(currentValue(), findsOneWidget);
      expect(
        textOf(tester, currentValue()),
        'Aktueller Wert: Kein Eintrag',
        reason: 'a seeded current cycle exists, so the state is no entry',
      );
      expect(validSince(), findsNothing);
    });

    testWidgets('renders no current cycle state without a valid-since line', (
      WidgetTester tester,
    ) async {
      await openCard(tester, now: () => today);

      expect(currentValue(), findsOneWidget);
      expect(
        textOf(tester, currentValue()),
        'Aktueller Wert: Noch kein Zyklus vorhanden.',
      );
      expect(validSince(), findsNothing);
    });

    testWidgets('renders a prominent current value with rule name and '
        'valid-since date', (WidgetTester tester) async {
      final first = DateTime.utc(2026, 1, 1);
      final currentStart = DateOnly.addDays(first, 12 * 28);
      await openCard(
        tester,
        seed: (db) async {
          await seedEvaluatedCycles(db, count: 12, firstStart: first);
          await seedCycleStart(db, currentStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: currentStart, days: 6),
          ]);
        },
        now: () => DateOnly.addDays(currentStart, 5),
      );

      expect(textOf(tester, currentValue()), 'Aktueller Wert: 6 Tage (MDR)');
      expect(
        textOf(tester, validSince()),
        'Gültig seit ${dateText(currentStart)}',
      );
      final text = tester.widget<Text>(currentValue());
      final bodySmall = Theme.of(tester.element(card())).textTheme.bodySmall!;
      expect(
        text.style?.fontSize,
        greaterThan(bodySmall.fontSize!),
        reason: 'the current value is a prominent summary, not small print',
      );
    });

    testWidgets('fits a narrow phone viewport without overflow', (
      WidgetTester tester,
    ) async {
      useNarrowPhoneViewport(tester);
      await tester.pumpWidget(settingsHarness());
      await tester.pumpAndSettle();
      await scrollSettingsCardIntoView(tester, card());

      expect(card(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('calculated suggestion', () {
    testWidgets('labels MDR for enough evaluated cycles', (
      WidgetTester tester,
    ) async {
      final first = DateTime.utc(2026, 1, 1);
      final currentStart = DateOnly.addDays(first, 12 * 28);
      await openCard(
        tester,
        seed: (db) async {
          await seedEvaluatedCycles(db, count: 12, firstStart: first);
          await seedCycleStart(db, currentStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: currentStart, days: 8),
          ]);
        },
        now: () => DateOnly.addDays(currentStart, 5),
      );

      expect(
        textOf(tester, liveCheck()),
        'Berechneter Vorschlag: '
        '${ruleText(de.settingsInfertileStartRuleDoring, 12)}',
      );
      expect(textOf(tester, liveCheck()), isNot(contains('Live-Prüfung')));
      expect(liveWarning(), findsNothing);
    });

    testWidgets('labels Minus-20 from paper completed cycles and shortest '
        'cycle', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 5),
          ]);
        },
        now: () => today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
      );

      expect(
        textOf(tester, liveCheck()),
        'Berechneter Vorschlag: '
        '${ruleText(de.settingsInfertileStartRuleMinus20, 6)}',
      );
    });

    testWidgets('labels not established without silently suggesting 6 days', (
      WidgetTester tester,
    ) async {
      await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );

      final text = textOf(tester, liveCheck())!;
      expect(text, 'Berechneter Vorschlag: nicht gesichert');
      expect(text.contains('6'), isFalse);
      expect(text, isNot(contains('Live-Prüfung')));
      expect(liveWarning(), findsNothing);
    });

    testWidgets('warns when stored days exceed the live bound and keeps the '
        'entry', (WidgetTester tester) async {
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 8),
          ]);
        },
        now: () => today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
      );

      expect(liveWarning(), findsOneWidget);
      expect(
        textOf(tester, liveWarning()),
        contains(de.settingsInfertileStartDays(8)),
      );
      expect(
        textOf(tester, liveWarning()),
        contains('über dem berechneten Vorschlag'),
      );
      expect(textOf(tester, liveWarning()), isNot(contains('Regelvorschlag')));
      final isoDay = iso(cycleStart);
      expect(
        textOf(tester, rowDays(isoDay)),
        de.settingsInfertileStartDays(8),
        reason: 'the stored value is never rewritten or clipped',
      );
      expect(
        (await db.infertileStartEntriesDao.allEntries()).single.days,
        8,
        reason: 'the warning does not modify the stored row',
      );
      expect(
        tester.widget<IconButton>(editButton(isoDay)).onPressed,
        isNotNull,
        reason: 'the entry stays editable despite the warning',
      );
      expect(
        tester.widget<IconButton>(deleteButton(isoDay)).onPressed,
        isNotNull,
        reason: 'the entry stays deletable despite the warning',
      );
    });

    testWidgets('uses evaluated outside cycles and outside earliest in the '
        'live suggestion and warning without rewriting the stored entry', (
      WidgetTester tester,
    ) async {
      final first = DateTime.utc(2026, 1, 1);
      final currentStart = DateOnly.addDays(first, 11 * 28);
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedEvaluatedCycles(db, count: 11, firstStart: first);
          await seedCycleStart(db, currentStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: currentStart, days: 8),
          ]);
        },
        now: () => DateOnly.addDays(currentStart, 5),
        evaluatedCyclesOutsideApp: 1,
        earliestFirstHigherCycleDayOutsideApp: 13,
      );

      expect(
        textOf(tester, liveCheck()),
        'Berechneter Vorschlag: '
        '${ruleText(de.settingsInfertileStartRuleDoring, 6)}',
      );
      expect(liveWarning(), findsOneWidget);
      expect(textOf(tester, currentValue()), 'Aktueller Wert: 8 Tage (MDR)');
      final isoDay = iso(currentStart);
      expect(textOf(tester, rowDays(isoDay)), de.settingsInfertileStartDays(8));
      expect(
        (await db.infertileStartEntriesDao.allEntries()).single.days,
        8,
        reason: 'the warning never rewrites the stored entry',
      );
    });

    testWidgets('outside evaluated cycles without an outside earliest leave '
        'the live suggestion not established', (WidgetTester tester) async {
      final first = DateTime.utc(2026, 1, 1);
      final currentStart = DateOnly.addDays(first, 11 * 28);
      await openCard(
        tester,
        seed: (db) async {
          await seedEvaluatedCycles(db, count: 11, firstStart: first);
          await seedCycleStart(db, currentStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: currentStart, days: 8),
          ]);
        },
        now: () => DateOnly.addDays(currentStart, 5),
        evaluatedCyclesOutsideApp: 1,
      );

      final text = textOf(tester, liveCheck())!;
      expect(text, 'Berechneter Vorschlag: nicht gesichert');
      expect(text.contains('6'), isFalse);
      expect(liveWarning(), findsNothing);
    });

    testWidgets('a setting change to evaluated outside cycles adds a '
        'persistent warning without rewriting the stored entry', (
      WidgetTester tester,
    ) async {
      final first = DateTime.utc(2026, 1, 1);
      final currentStart = DateOnly.addDays(first, 11 * 28);
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedEvaluatedCycles(db, count: 11, firstStart: first);
          await seedCycleStart(db, currentStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: currentStart, days: 8),
          ]);
        },
        now: () => DateOnly.addDays(currentStart, 5),
        earliestFirstHigherCycleDayOutsideApp: 13,
      );
      final isoDay = iso(currentStart);
      expect(textOf(tester, liveCheck()), contains('nicht gesichert'));
      expect(liveWarning(), findsNothing);

      final container = ProviderScope.containerOf(tester.element(card()));
      container.read(evaluatedCyclesOutsideAppProvider.notifier).set(1);
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();

      expect(
        textOf(tester, liveCheck()),
        'Berechneter Vorschlag: '
        '${ruleText(de.settingsInfertileStartRuleDoring, 6)}',
      );
      expect(liveWarning(), findsOneWidget);
      expect(textOf(tester, currentValue()), 'Aktueller Wert: 8 Tage (MDR)');
      expect(textOf(tester, rowDays(isoDay)), de.settingsInfertileStartDays(8));
      expect(
        (await db.infertileStartEntriesDao.allEntries()).single.days,
        8,
        reason: 'the warning never rewrites the stored row',
      );
      expect(
        tester.widget<IconButton>(editButton(isoDay)).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<IconButton>(deleteButton(isoDay)).onPressed,
        isNotNull,
      );
    });

    testWidgets('a settings change adds a persistent warning without '
        'rewriting, disabling or deleting the stored entry', (
      WidgetTester tester,
    ) async {
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 6),
          ]);
        },
        now: () => today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
      );
      final isoDay = iso(cycleStart);
      expect(liveWarning(), findsNothing);

      final container = ProviderScope.containerOf(tester.element(card()));
      container.read(shortestCycleLengthOutsideAppProvider.notifier).set(24);
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();

      expect(liveWarning(), findsOneWidget);
      expect(
        textOf(tester, liveCheck()),
        'Berechneter Vorschlag: '
        '${ruleText(de.settingsInfertileStartRuleMinus20, 4)}',
      );
      expect(
        textOf(tester, rowDays(isoDay)),
        de.settingsInfertileStartDays(6),
        reason: 'the stored value stays on screen unchanged',
      );
      expect(
        (await db.infertileStartEntriesDao.allEntries()).single.days,
        6,
        reason: 'the warning never rewrites the stored row',
      );
      expect(
        tester.widget<IconButton>(editButton(isoDay)).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<IconButton>(deleteButton(isoDay)).onPressed,
        isNotNull,
      );
      expect(
        row(isoDay),
        findsOneWidget,
        reason: 'a warning never deletes the stored entry',
      );
    });
  });

  group('history actions', () {
    testWidgets('add opens the editor and stores a new entry through the '
        'provider seam', (WidgetTester tester) async {
      final db = await openCard(
        tester,
        seed: (db) => seedCycleStart(db, cycleStart),
        now: () => today,
      );

      await tester.tap(addButton());
      await tester.pumpAndSettle();
      expect(dialog(), findsOneWidget);

      await tester.enterText(dialogDaysField(), '5');
      await tester.enterText(dialogNoteField(), '  Begründung  ');
      await tester.tap(dialogSaveButton());
      await tester.pumpAndSettle();

      final isoDay = iso(cycleStart);
      expect(row(isoDay), findsOneWidget);
      expect(textOf(tester, rowDays(isoDay)), de.settingsInfertileStartDays(5));
      expect(textOf(tester, rowNote(isoDay)), 'Begründung');
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored, hasLength(1));
      expect(stored.single.effectiveFrom, cycleStart);
      expect(stored.single.days, 5);
      expect(stored.single.note, 'Begründung');
    });

    testWidgets('edit opens prefilled fields and saves the update', (
      WidgetTester tester,
    ) async {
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
      final isoDay = iso(cycleStart);

      await tester.tap(editButton(isoDay));
      await tester.pumpAndSettle();
      expect(dialog(), findsOneWidget);
      expect(tester.widget<TextField>(dialogDaysField()).controller?.text, '6');
      expect(
        tester.widget<TextField>(dialogNoteField()).controller?.text,
        'Alt',
      );

      await tester.enterText(dialogDaysField(), '4');
      await tester.enterText(dialogNoteField(), 'Neu');
      await tester.tap(dialogSaveButton());
      await tester.pumpAndSettle();

      expect(textOf(tester, rowDays(isoDay)), de.settingsInfertileStartDays(4));
      expect(textOf(tester, rowNote(isoDay)), 'Neu');
      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored.single.days, 4);
      expect(stored.single.note, 'Neu');
    });

    testWidgets('delete removes the entry', (WidgetTester tester) async {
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
      final isoDay = iso(cycleStart);

      await tester.tap(deleteButton(isoDay));
      await tester.pumpAndSettle();

      expect(row(isoDay), findsNothing);
      expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
    });

    testWidgets('renders a filled add action above history and compact muted '
        'row actions', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 6),
          ]);
        },
        now: () => today,
      );
      final isoDay = iso(cycleStart);
      final add = tester.widget<FilledButton>(addButton());
      expect(add.onPressed, isNotNull);
      expect(
        find.descendant(
          of: addButton(),
          matching: find.text('Neuen Eintrag anlegen'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(addButton()).dy,
        lessThan(tester.getTopLeft(row(isoDay)).dy),
        reason: 'the primary add action sits above the history rows',
      );
      expect(
        find.descendant(of: card(), matching: find.byType(FilledButton)),
        findsOneWidget,
        reason: 'only the primary add action is filled',
      );

      final theme = Theme.of(tester.element(card()));
      final edit = tester.widget<IconButton>(editButton(isoDay));
      final delete = tester.widget<IconButton>(deleteButton(isoDay));
      expect(edit.onPressed, isNotNull);
      expect(delete.onPressed, isNotNull);
      expect(edit.visualDensity, VisualDensity.compact);
      expect(delete.visualDensity, VisualDensity.compact);
      expect(edit.color, theme.colorScheme.onSurfaceVariant);
      expect(delete.color, theme.colorScheme.onSurfaceVariant);
      expect(
        find.descendant(of: row(isoDay), matching: find.byType(FilledButton)),
        findsNothing,
        reason: 'row edit/delete are not competing primary actions',
      );
    });

    testWidgets('renders history newest effective date first while storage '
        'stays ascending', (WidgetTester tester) async {
      final earlier = DateTime.utc(2026, 2, 1);
      final db = await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: earlier, days: 4),
            InfertileStartEntry(effectiveFrom: cycleStart, days: 6),
          ]);
        },
        now: () => today,
      );
      final earlierIso = iso(earlier);
      final laterIso = iso(cycleStart);
      expect(row(earlierIso), findsOneWidget);
      expect(row(laterIso), findsOneWidget);
      expect(
        tester.getTopLeft(row(laterIso)).dy,
        lessThan(tester.getTopLeft(row(earlierIso)).dy),
        reason: 'newer effective date renders above the older row',
      );
      expect(
        (await db.infertileStartEntriesDao.allEntries())
            .map((row) => row.effectiveFrom)
            .toList(),
        [earlier, cycleStart],
        reason: 'storage and export ordering stay ascending',
      );
    });
  });
}
