// The dedicated "Unfruchtbare Zeit am Zyklusanfang" settings card: title with
// info affordance and short safety hint, current value with inline user note,
// effective-dated history with stored rule snapshots, add/edit/delete actions
// through the provider CRUD seam and the calculated suggestion with its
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
final en = lookupAppLocalizations(const Locale('en'));

const deSafetyHint =
    'Die App unterstützt dich mit Hinweisen, entscheidet aber nicht. '
    'Die unfruchtbare Zeit am Zyklusanfang ist nach den NER-Regeln '
    'nicht 100 % sicher.';
const enSafetyHint =
    'The app supports you with hints but does not decide. '
    'Beginning-of-cycle infertile time is not 100% safe under the NER rules.';

const deInfoFragments = [
  'MDR · Minus-20 · 6-Tage',
  'Modifizierte Döring-Regel (MDR)',
  '6-Tage-Regel begrenzt die Minus-20-Regel',
  'zwölf ausgewerteten Zyklen',
  'Natürlichen Empfängnisregelung (NER)',
  'früheste erste höhere Messung',
  'erste umrandete höhere Messung nach dem Schleimhöhepunkt',
  'mehr als sechs Tage',
  'kürzesten Zyklus',
  'Beobachtete Zyklen außerhalb der App',
  'Papierhistorie',
  'Die App unterstützt dich mit Hinweisen',
  'entscheidet aber nicht',
  'nicht 100 % sicher',
  'nach den NER-Regeln',
];

const enInfoFragments = [
  'MDR · Minus-20 · 6-Tage',
  'Modified Döring rule (MDR)',
  '6-day rule caps the Minus-20 rule',
  'evaluated cycles',
  'Natural Family Planning rules (NER)',
  'earliest first higher measurement',
  'first circled higher measurement after the mucus peak',
  'more than six days',
  'shortest cycle',
  'Observed cycles outside the app',
  'paper history',
  'The app supports you with hints',
  'does not decide',
  'not 100% safe',
  'under the NER rules',
];

const deRemovedFragments = [
  'gibt nur Hinweise',
  'nur Hinweise, aber entscheidet nicht',
  'ausdrücklich',
  'explizit',
  'Außenwerte',
  'Schwelle',
  'SUZ',
  'sicher unfruchtbare',
];

const enRemovedFragments = [
  'only gives hints',
  'explicitly',
  'explicit',
  'outside values',
  'threshold',
  'SUZ',
  'safely infertile',
];

Finder card() => find.byKey(const ValueKey('infertileStartCard'));
Finder infoButton() => find.byKey(const ValueKey('infertileStartInfo'));
Finder safetyHint() => find.byKey(const ValueKey('infertileStartSafetyHint'));
Finder currentValue() =>
    find.byKey(const ValueKey('infertileStartCurrentValue'));
Finder standaloneCurrentNote() =>
    find.byKey(const ValueKey('infertileStartCurrentNote'));
Finder validSince() => find.byKey(const ValueKey('infertileStartValidSince'));
Finder liveCheck() => find.byKey(const ValueKey('infertileStartLiveRuleCheck'));
Finder liveWarning() => find.byKey(const ValueKey('infertileStartLiveWarning'));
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

String? textOf(WidgetTester tester, Finder finder) {
  final text = tester.widget<Text>(finder);
  return text.data ?? text.textSpan?.toPlainText();
}

TextSpan noteSpan(WidgetTester tester, String note) {
  final root = tester.widget<Text>(currentValue()).textSpan! as TextSpan;
  return root.children!.whereType<TextSpan>().singleWhere(
    (span) => (span.text ?? '').contains(note),
  );
}

Iterable<String> cardTextContents(WidgetTester tester) sync* {
  for (final text in tester.widgetList<Text>(
    find.descendant(of: card(), matching: find.byType(Text)),
  )) {
    yield text.data ?? text.textSpan?.toPlainText() ?? '';
  }
}

Future<void> openInfoSheet(WidgetTester tester) async {
  await tester.ensureVisible(infoButton());
  await tester.pumpAndSettle();
  await tester.tap(infoButton());
  await tester.pumpAndSettle();
}

void main() {
  final cycleStart = DateTime.utc(2026, 3, 1);
  final today = DateTime.utc(2026, 3, 5);

  group('card structure and honesty', () {
    testWidgets(
      'renders the dedicated title, short safety hint and no long '
      'rule helper or paper-history note while the paper-history card stays',
      (WidgetTester tester) async {
        await openCard(
          tester,
          seed: (db) => seedCycleStart(db, cycleStart),
          now: () => today,
        );

        expect(card(), findsOneWidget);
        expect(find.text('Unfruchtbare Zeit am Zyklusanfang'), findsOneWidget);
        expect(safetyHint(), findsOneWidget);
        expect(textOf(tester, safetyHint()), deSafetyHint);
        expect(
          find.byKey(const ValueKey('infertileStartRuleHelper')),
          findsNothing,
        );
        expect(find.text(de.settingsInfertileStartRuleHelper), findsNothing);
        expect(
          find.byKey(const ValueKey('infertileStartPaperHistoryNote')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: card(),
            matching: find.textContaining(
              'Papierhistorie wird hier nur gelesen',
            ),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: card(),
            matching: find.textContaining('MDR · Minus-20 · 6-Tage'),
          ),
          findsNothing,
          reason: 'the full rule list lives in the info sheet, not the card',
        );
        expect(
          find.descendant(
            of: card(),
            matching: find.textContaining('12-Zyklen-Grenze'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('paperHistoryCard')),
          findsOneWidget,
          reason: 'the existing paper-history card stays in place',
        );
      },
    );

    for (final (locale, l10n, fragments, removed, fullRuleName) in [
      (
        const Locale('de'),
        de,
        deInfoFragments,
        deRemovedFragments,
        'Modifizierte Döring-Regel (MDR)',
      ),
      (
        const Locale('en'),
        en,
        enInfoFragments,
        enRemovedFragments,
        'Modified Döring rule (MDR)',
      ),
    ]) {
      testWidgets('card title exposes one localized ${locale.languageCode} '
          'info affordance with tooltip and 48 dp tap target opening the '
          'full rule sheet, and dismissing leaves no state behind', (
        WidgetTester tester,
      ) async {
        await openCard(tester, locale: locale);

        expect(
          find.descendant(
            of: card(),
            matching: find.byIcon(Icons.info_outline),
          ),
          findsOneWidget,
        );
        expect(infoButton(), findsOneWidget);
        final tooltip = l10n.sectionInfoTooltip(
          l10n.settingsInfertileStartTitle,
        );
        expect(find.byTooltip(tooltip), findsOneWidget);
        expect(
          tester.getSemantics(infoButton()).getSemanticsData().tooltip,
          tooltip,
        );
        final size = tester.getSize(infoButton());
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(
          find.descendant(
            of: card(),
            matching: find.textContaining(fullRuleName),
          ),
          findsNothing,
          reason: 'the full rule explanation is hidden until the sheet opens',
        );

        await openInfoSheet(tester);

        final sheet = find.byType(BottomSheet);
        expect(sheet, findsOneWidget);
        expect(
          find.descendant(of: sheet, matching: find.byType(Scrollable)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sheet,
            matching: find.text(l10n.settingsInfertileStartTitle),
          ),
          findsOneWidget,
        );
        for (final fragment in fragments) {
          expect(
            find.descendant(of: sheet, matching: find.textContaining(fragment)),
            findsOneWidget,
            reason: 'the sheet states "$fragment"',
          );
        }
        for (final fragment in removed) {
          expect(
            find.descendant(of: sheet, matching: find.textContaining(fragment)),
            findsNothing,
            reason: 'the sheet does not state "$fragment"',
          );
        }

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        expect(find.byType(BottomSheet), findsNothing);
        expect(infoButton(), findsOneWidget);
        expect(safetyHint(), findsOneWidget);
      });
    }

    for (final (locale, expectedSafety, safetyCopy, longCopy) in [
      (
        const Locale('de'),
        deSafetyHint,
        'nicht 100 % sicher',
        '12-Zyklen-Grenze',
      ),
      (const Locale('en'), enSafetyHint, 'not 100% safe', '12-cycle threshold'),
    ]) {
      testWidgets('${locale.languageCode} card shows exactly one short '
          'safety hint carrying the hint-only/not-100%-safe caveat', (
        WidgetTester tester,
      ) async {
        await openCard(tester, locale: locale);

        expect(safetyHint(), findsOneWidget);
        expect(textOf(tester, safetyHint()), expectedSafety);
        expect(
          cardTextContents(
            tester,
          ).where((text) => text.contains(safetyCopy)).toList(),
          [expectedSafety],
          reason: 'the 100%-safety caveat appears once on the visible card',
        );
        expect(
          find.byKey(const ValueKey('infertileStartRuleHelper')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('infertileStartPaperHistoryNote')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: card(),
            matching: find.textContaining('MDR · Minus-20 · 6-Tage'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(of: card(), matching: find.textContaining(longCopy)),
          findsNothing,
        );
      });
    }

    testWidgets('renders English safety hint, inline current note and full '
        'Döring rule name in suggestion, warning and history', (
      WidgetTester tester,
    ) async {
      final first = DateTime.utc(2026, 1, 1);
      final currentStart = DateOnly.addDays(first, 12 * 28);
      await openCard(
        tester,
        locale: const Locale('en'),
        seed: (db) async {
          await seedEvaluatedCycles(db, count: 12, firstStart: first);
          await seedCycleStart(db, currentStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(
              effectiveFrom: currentStart,
              days: 13,
              note: 'Note',
              ruleAtEntry: storedSnapshot(bound: 12),
            ),
          ]);
        },
        now: () => DateOnly.addDays(currentStart, 5),
      );

      expect(textOf(tester, safetyHint()), enSafetyHint);
      expect(textOf(tester, currentValue()), 'Current value: 13 days (Note)');
      expect(textOf(tester, currentValue()), isNot(contains('MDR')));
      expect(standaloneCurrentNote(), findsNothing);
      expect(
        textOf(tester, liveCheck()),
        'Calculated suggestion: Modified Döring rule (MDR) — '
        'at most 12 days',
      );
      expect(
        textOf(tester, liveWarning()),
        contains('Modified Döring rule (MDR)'),
      );
      expect(
        textOf(tester, rowRule(iso(currentStart))),
        'At save: Modified Döring rule (MDR) — at most 12 days',
      );
      expect(textOf(tester, rowNote(iso(currentStart))), 'Note');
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
        'Aktueller Wert: 8 Tage (Postpill)',
      );
      expect(
        textOf(tester, currentValue()),
        isNot(contains('nicht gesichert')),
      );
      expect(textOf(tester, currentValue()), isNot(contains('MDR')));
      expect(
        textOf(tester, validSince()),
        'Gültig seit ${dateText(cycleStart)}',
      );
      expect(standaloneCurrentNote(), findsNothing);

      final isoDay = iso(cycleStart);
      expect(row(isoDay), findsOneWidget);
      expect(textOf(tester, rowDate(isoDay)), dateText(cycleStart));
      expect(textOf(tester, rowDays(isoDay)), de.settingsInfertileStartDays(8));
      expect(textOf(tester, rowNote(isoDay)), 'Postpill');
      expect(
        textOf(tester, rowRule(isoDay)),
        'Beim Speichern: Modifizierte Döring-Regel (MDR) — höchstens 5 Tage',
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

    testWidgets('renders a current value without rule suffix and '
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

      expect(textOf(tester, currentValue()), 'Aktueller Wert: 6 Tage');
      expect(textOf(tester, currentValue()), isNot(contains('MDR')));
      expect(
        textOf(tester, validSince()),
        'Gültig seit ${dateText(currentStart)}',
      );
    });

    testWidgets('renders the current value at bodyMedium size no larger than '
        'the card title and the inline note as a secondary italic span', (
      WidgetTester tester,
    ) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(
              effectiveFrom: cycleStart,
              days: 6,
              note: 'Postpill',
            ),
          ]);
        },
        now: () => today,
      );

      final theme = Theme.of(tester.element(card()));
      final current = tester.widget<Text>(currentValue());
      final title = tester.widget<Text>(
        find.descendant(
          of: card(),
          matching: find.text(de.settingsInfertileStartTitle),
        ),
      );
      final valid = tester.widget<Text>(validSince());
      final note = noteSpan(tester, 'Postpill');
      final bodyMedium = theme.textTheme.bodyMedium!;
      final bodySmall = theme.textTheme.bodySmall!;

      expect(current.textSpan, isNotNull, reason: 'the value uses Text.rich');
      expect(current.style?.fontSize, bodyMedium.fontSize);
      expect(current.style?.fontWeight, bodyMedium.fontWeight);
      expect(
        current.style?.fontSize,
        lessThanOrEqualTo(title.style!.fontSize!),
        reason: 'the current value does not exceed the card title size',
      );
      expect(
        current.style?.fontSize,
        isNot(theme.textTheme.titleMedium!.fontSize),
        reason: 'the current value does not use the larger titleMedium size',
      );
      expect(valid.style?.fontSize, bodySmall.fontSize);
      expect(note.text, '(Postpill)');
      expect(note.style?.fontSize, bodySmall.fontSize);
      expect(note.style?.fontStyle, FontStyle.italic);
      expect(note.style?.color, theme.colorScheme.onSurfaceVariant);
      expect(
        current.style?.fontSize,
        greaterThan(bodySmall.fontSize!),
        reason: 'the current value remains distinct from secondary text',
      );
    });

    testWidgets('renders the German user note inline in parentheses with no '
        'standalone current-note widget while the history row keeps it', (
      WidgetTester tester,
    ) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(
              effectiveFrom: cycleStart,
              days: 8,
              note: 'Postpill',
            ),
          ]);
        },
        now: () => today,
      );

      expect(
        textOf(tester, currentValue()),
        'Aktueller Wert: 8 Tage (Postpill)',
      );
      expect(standaloneCurrentNote(), findsNothing);
      final note = noteSpan(tester, 'Postpill');
      expect(note.style?.fontStyle, FontStyle.italic);
      expect(textOf(tester, rowNote(iso(cycleStart))), 'Postpill');
    });

    testWidgets('renders the no-note current value exactly without '
        'parentheses or trailing whitespace', (WidgetTester tester) async {
      await openCard(
        tester,
        seed: (db) async {
          await seedCycleStart(db, cycleStart);
          await seedInfertileStartEntries(db, [
            InfertileStartEntry(effectiveFrom: cycleStart, days: 8),
          ]);
        },
        now: () => today,
      );

      expect(textOf(tester, currentValue()), 'Aktueller Wert: 8 Tage');
      expect(
        tester.widget<Text>(currentValue()).textSpan,
        isNotNull,
        reason: 'the current-value line is built as Text.rich',
      );
      expect(textOf(tester, currentValue()), isNot(contains('(')));
      expect(
        textOf(tester, currentValue()),
        equals(textOf(tester, currentValue())!.trimRight()),
      );
      expect(standaloneCurrentNote(), findsNothing);
    });

    testWidgets('keeps a user note "MDR" as a parenthetical annotation while '
        'the calculated suggestion names the full Döring rule', (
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
            InfertileStartEntry(
              effectiveFrom: currentStart,
              days: 8,
              note: 'MDR',
            ),
          ]);
        },
        now: () => DateOnly.addDays(currentStart, 5),
      );

      expect(textOf(tester, currentValue()), 'Aktueller Wert: 8 Tage (MDR)');
      final note = noteSpan(tester, 'MDR');
      expect(note.style?.fontStyle, FontStyle.italic);
      expect(
        textOf(tester, liveCheck()),
        'Berechneter Vorschlag: Modifizierte Döring-Regel (MDR) — '
        'höchstens 12 Tage',
      );
      expect(textOf(tester, rowNote(iso(currentStart))), 'MDR');
    });

    testWidgets('wraps a long inline note at a narrow viewport without '
        'overflow, truncation or ellipsis', (WidgetTester tester) async {
      useNarrowPhoneViewport(tester);
      final longNote = List.filled(14, 'ausführliche Begründung').join(' ');
      await tester.pumpWidget(
        settingsHarness(
          seed: (db) async {
            await seedCycleStart(db, cycleStart);
            await seedInfertileStartEntries(db, [
              InfertileStartEntry(
                effectiveFrom: cycleStart,
                days: 8,
                note: longNote,
              ),
            ]);
          },
          now: () => today,
        ),
      );
      await tester.pumpAndSettle();
      await scrollSettingsCardIntoView(tester, card());

      expect(
        textOf(tester, currentValue()),
        'Aktueller Wert: 8 Tage ($longNote)',
      );
      final current = tester.widget<Text>(currentValue());
      expect(current.maxLines, isNull);
      expect(current.overflow, isNull);
      expect(current.softWrap, isNot(false));
      final note = noteSpan(tester, longNote);
      expect(note.text, '($longNote)');
      expect(standaloneCurrentNote(), findsNothing);
      final fontSize = Theme.of(
        tester.element(card()),
      ).textTheme.bodyMedium!.fontSize!;
      expect(
        tester.getSize(currentValue()).height,
        greaterThan(fontSize * 2),
        reason: 'the long note wraps onto multiple visible lines',
      );
      expect(tester.takeException(), isNull);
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
        'Berechneter Vorschlag: Modifizierte Döring-Regel (MDR) — '
        'höchstens 12 Tage',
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
        'Berechneter Vorschlag: Modifizierte Döring-Regel (MDR) — '
        'höchstens 6 Tage',
      );
      expect(liveWarning(), findsOneWidget);
      expect(
        textOf(tester, liveWarning()),
        contains('Modifizierte Döring-Regel (MDR)'),
      );
      expect(textOf(tester, currentValue()), 'Aktueller Wert: 8 Tage');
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
        'Berechneter Vorschlag: Modifizierte Döring-Regel (MDR) — '
        'höchstens 6 Tage',
      );
      expect(liveWarning(), findsOneWidget);
      expect(textOf(tester, currentValue()), 'Aktueller Wert: 8 Tage');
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
