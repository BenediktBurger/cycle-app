// The paper-history card: compact visible labels/hints, one localized info
// affordance opening the full explanation, and field hydration, validation and
// persistence write-through.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/settings_store.dart';
import 'package:cycle_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/database.dart';
import '../support/viewport.dart';

final de = lookupAppLocalizations(const Locale('de'));
final en = lookupAppLocalizations(const Locale('en'));

Finder paperCard() => find.byKey(const ValueKey('paperHistoryCard'));
Finder infoButton() => find.byKey(const ValueKey('paperHistoryInfo'));
Finder evaluatedField() =>
    find.byKey(const ValueKey('evaluatedCyclesOutsideAppField'));
Finder evaluatedError() =>
    find.byKey(const ValueKey('evaluatedCyclesOutsideAppFieldError'));

const deInfoFragments = [
  'Beobachtete Zyklen',
  'Ausgewertet',
  'Statistik und PDF-Export',
  'Hinweise zur unfruchtbaren Zeit am Zyklusanfang',
  'kürzeste Zyklus',
  'früheste erste höhere Messung',
  'erste umrandete höhere Messung nach dem Schleimhöhepunkt',
  'Modifizierte Döring-Regel (MDR)',
  'zwölf ausgewerteten Zyklen',
  'nicht automatisch auch ausgewertet',
  'Natürlichen Empfängnisregelung (NER)',
  'Temperaturkurve',
  'kann die App den kürzesten Zyklus nicht kennen',
  'kann die App den MDR-Wert nicht berechnen',
];

const enInfoFragments = [
  'Observed cycles',
  'Evaluated',
  'statistics and the PDF export',
  'beginning-of-cycle infertility hints',
  'shortest cycle',
  'earliest first higher measurement',
  'first circled higher measurement after the mucus peak',
  'Modified Döring rule (MDR)',
  'twelve evaluated cycles',
  'does not automatically count as evaluated',
  'Natural Family Planning rules (NER)',
  'temperature curve',
  'app cannot know the shortest cycle',
  'app cannot calculate the MDR value',
];

const deRemovedFragments = [
  'ausdrücklich',
  'explizit',
  'Außenwerte',
  'Schwelle',
];

const enRemovedFragments = [
  'explicitly',
  'explicit',
  'outside values',
  'threshold',
];

Future<void> pumpPaperCard(
  WidgetTester tester, {
  Locale locale = const Locale('de'),
  Future<void> Function(CycleDatabase db)? seed,
}) async {
  useTallSurface(tester, width: 900, height: 4200);
  await tester.pumpWidget(settingsHarness(locale: locale, seed: seed));
  await tester.pumpAndSettle();
  await scrollSettingsCardIntoView(tester, paperCard());
}

Future<void> openPaperHistoryInfo(WidgetTester tester) async {
  await tester.ensureVisible(infoButton());
  await tester.pumpAndSettle();
  await tester.tap(infoButton());
  await tester.pumpAndSettle();
}

void expectInfoSheetContains(List<String> fragments) {
  final sheet = find.byType(BottomSheet);
  expect(sheet, findsOneWidget);
  for (final fragment in fragments) {
    expect(
      find.descendant(of: sheet, matching: find.textContaining(fragment)),
      findsOneWidget,
      reason: 'the sheet body states "$fragment"',
    );
  }
}

void expectInfoSheetDoesNotContain(List<String> fragments) {
  final sheet = find.byType(BottomSheet);
  expect(sheet, findsOneWidget);
  for (final fragment in fragments) {
    expect(
      find.descendant(of: sheet, matching: find.textContaining(fragment)),
      findsNothing,
      reason: 'the sheet body does not state "$fragment"',
    );
  }
}

void main() {
  for (final (locale, l10n) in [
    (const Locale('de'), de),
    (const Locale('en'), en),
  ]) {
    testWidgets('card title exposes one localized ${locale.languageCode} info '
        'affordance with tooltip and 48 dp tap target', (
      WidgetTester tester,
    ) async {
      await pumpPaperCard(tester, locale: locale);

      expect(paperCard(), findsOneWidget);
      expect(
        find.descendant(
          of: paperCard(),
          matching: find.byIcon(Icons.info_outline),
        ),
        findsOneWidget,
      );
      expect(infoButton(), findsOneWidget);
      final tooltip = l10n.sectionInfoTooltip(l10n.settingsPaperHistory);
      expect(find.byTooltip(tooltip), findsOneWidget);
      expect(
        tester.getSemantics(infoButton()).getSemanticsData().tooltip,
        tooltip,
      );

      final size = tester.getSize(infoButton());
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  }

  testWidgets(
    'before tapping, the German card shows only the short caption, compact '
    'per-field hints and no long helper paragraphs',
    (WidgetTester tester) async {
      await pumpPaperCard(tester);

      expect(find.text(de.settingsPaperHistory), findsOneWidget);

      final caption = de.settingsPaperHistoryHelper;
      expect(find.text(caption), findsOneWidget);
      expect(caption, contains('Optional'));
      expect(caption, isNot(contains('Minus-20')));
      expect(caption, isNot(contains('Statistik')));

      expect(find.text(de.settingsEvaluatedCyclesOutsideApp), findsOneWidget);
      expect(
        find.descendant(
          of: paperCard(),
          matching: find.textContaining('ausdrücklich'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: paperCard(),
          matching: find.textContaining('leitet nichts ab'),
        ),
        findsNothing,
      );

      final shortestHelper = de.settingsPaperShortestCycleLengthHelper;
      expect(find.text(shortestHelper), findsOneWidget);
      expect(shortestHelper, contains('Tagen'));
      expect(shortestHelper, isNot(contains('Papierformular')));

      final earliestHelper = de.settingsPaperEarliestFirstHigherHelper;
      expect(find.text(earliestHelper), findsOneWidget);
      expect(earliestHelper, contains('Zyklustag'));
      expect(earliestHelper, contains('ab 1'));
      expect(earliestHelper, isNot(contains('MDR')));

      expect(
        find.descendant(
          of: paperCard(),
          matching: find.textContaining('12-Zyklen-Grenze'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: paperCard(),
          matching: find.textContaining('Teilmenge'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'before tapping, the English card shows only the short caption, compact '
    'per-field hints and no long helper paragraphs',
    (WidgetTester tester) async {
      await pumpPaperCard(tester, locale: const Locale('en'));

      expect(find.text(en.settingsPaperHistory), findsOneWidget);

      final caption = en.settingsPaperHistoryHelper;
      expect(find.text(caption), findsOneWidget);
      expect(caption, contains('Optional'));
      expect(caption, isNot(contains('Minus-20')));
      expect(caption, isNot(contains('statistics')));

      expect(find.text(en.settingsEvaluatedCyclesOutsideApp), findsOneWidget);
      expect(
        find.descendant(
          of: paperCard(),
          matching: find.textContaining('explicitly'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: paperCard(),
          matching: find.textContaining('does not infer'),
        ),
        findsNothing,
      );

      final shortestHelper = en.settingsPaperShortestCycleLengthHelper;
      expect(find.text(shortestHelper), findsOneWidget);
      expect(shortestHelper, contains('days'));
      expect(shortestHelper, isNot(contains('paper charts')));

      final earliestHelper = en.settingsPaperEarliestFirstHigherHelper;
      expect(find.text(earliestHelper), findsOneWidget);
      expect(earliestHelper, contains('counting from 1'));
      expect(earliestHelper, isNot(contains('MDR')));

      expect(
        find.descendant(
          of: paperCard(),
          matching: find.textContaining('12-cycle threshold'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: paperCard(),
          matching: find.textContaining('subset'),
        ),
        findsNothing,
      );
    },
  );

  for (final (locale, l10n, fragments, removed) in [
    (const Locale('de'), de, deInfoFragments, deRemovedFragments),
    (const Locale('en'), en, enInfoFragments, enRemovedFragments),
  ]) {
    testWidgets(
      'tapping the ${locale.languageCode} info affordance opens a scrollable '
      'bottom sheet with the complete explanation, and dismissing leaves no '
      'state behind',
      (WidgetTester tester) async {
        await pumpPaperCard(tester, locale: locale);
        await openPaperHistoryInfo(tester);

        final sheet = find.byType(BottomSheet);
        expect(sheet, findsOneWidget);
        expect(
          find.descendant(of: sheet, matching: find.byType(Scrollable)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sheet,
            matching: find.text(l10n.settingsPaperHistory),
          ),
          findsOneWidget,
        );
        expectInfoSheetContains(fragments);
        expectInfoSheetDoesNotContain(removed);

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        expect(find.byType(BottomSheet), findsNothing);
        expect(infoButton(), findsOneWidget);
        expect(find.text(l10n.settingsPaperHistory), findsOneWidget);
        expect(evaluatedField(), findsOneWidget);
      },
    );
  }

  testWidgets('persisted count hydrates and field entries validate and write '
      'through, keeping an explicit 0 row', (WidgetTester tester) async {
    useTallSurface(tester, width: 900, height: 4200);
    CycleDatabase? db;
    await tester.pumpWidget(
      appScope(
        locale: const Locale('de'),
        onCreated: (created) => db = created,
        seed: (database) => SettingsStore(
          database.settingsDao,
        ).persistEvaluatedCyclesOutsideApp(4),
      ),
    );
    await tester.pumpAndSettle();
    await openSettingsTab(tester);
    await scrollSettingsCardIntoView(tester, evaluatedField());

    expect(tester.widget<TextField>(evaluatedField()).controller?.text, '4');
    final store = SettingsStore(db!.settingsDao);

    await tester.enterText(evaluatedField(), '7');
    await tester.pumpAndSettle();
    expect(
      await store.readSetting(SettingKeys.evaluatedCyclesOutsideApp),
      7,
      reason: 'a valid count writes through to app_settings',
    );
    expect(evaluatedError(), findsNothing);

    for (final rejected in ['-1', '2.5']) {
      await tester.enterText(evaluatedField(), rejected);
      await tester.pumpAndSettle();
      expect(
        evaluatedError(),
        findsOneWidget,
        reason: 'the invalid entry "$rejected" shows the validation error',
      );
      expect(
        await store.readSetting(SettingKeys.evaluatedCyclesOutsideApp),
        7,
        reason:
            'the invalid entry "$rejected" leaves the stored value standing',
      );
    }

    await tester.enterText(evaluatedField(), '0');
    await tester.pumpAndSettle();
    expect(evaluatedError(), findsNothing);
    expect(
      await db!.settingsDao.readValue(SettingKeys.evaluatedCyclesOutsideApp),
      '0',
      reason: 'an explicit zero stays as a stored row',
    );
  });
}
