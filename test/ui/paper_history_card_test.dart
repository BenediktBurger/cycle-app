// The paper-history card's "evaluated cycles outside this app" field:
// localized label and honesty helpers, hydration, validation and persistence
// write-through.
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
Finder evaluatedField() =>
    find.byKey(const ValueKey('evaluatedCyclesOutsideAppField'));
Finder evaluatedError() =>
    find.byKey(const ValueKey('evaluatedCyclesOutsideAppFieldError'));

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

void main() {
  testWidgets('shows the evaluated-cycles field with explicit/no-inference/'
      'MDR helper and updated paper-history caption', (
    WidgetTester tester,
  ) async {
    await pumpPaperCard(tester);

    expect(paperCard(), findsOneWidget);
    expect(evaluatedField(), findsOneWidget);
    final field = tester.widget<TextField>(evaluatedField());
    expect(field.decoration?.labelText, de.settingsEvaluatedCyclesOutsideApp);
    expect(
      de.settingsEvaluatedCyclesOutsideApp,
      'Ausgewertete Zyklen außerhalb dieser App',
    );
    expect(field.controller?.text, '0');

    final helper = de.settingsEvaluatedCyclesOutsideAppHelper;
    expect(find.text(helper), findsOneWidget);
    expect(helper, contains('Temperatur'));
    expect(helper, contains('S-Auswertung'));
    expect(helper, contains('ausdrücklich'));
    expect(helper, contains('nicht aus anderen Angaben ab'));
    expect(helper, contains('Teilmenge'));
    expect(helper, contains('12-Zyklen-Grenze'));
    expect(helper, contains('MDR'));

    final caption = de.settingsPaperHistoryHelper;
    expect(find.text(caption), findsOneWidget);
    expect(caption, contains('abgeschlossene'));
    expect(caption, contains('ausgewertete'));
    expect(caption, contains('ausdrücklich'));
    expect(caption, isNot(contains('Alle drei')));

    final earliestHelper = de.settingsPaperEarliestFirstHigherHelper;
    expect(find.text(earliestHelper), findsOneWidget);
    expect(earliestHelper, contains('nur'));
    expect(earliestHelper, contains('ausgewertete'));
    expect(earliestHelper, contains('fehlt'));
    expect(earliestHelper, contains('unbekannt'));
  });

  testWidgets('English field label and helpers state explicit temperature+S '
      'evaluation, no inference and the MDR threshold', (
    WidgetTester tester,
  ) async {
    await pumpPaperCard(tester, locale: const Locale('en'));

    final field = tester.widget<TextField>(evaluatedField());
    expect(field.decoration?.labelText, 'Evaluated cycles outside this app');
    expect(en.settingsEvaluatedCyclesOutsideAppHelper, contains('temperature'));
    expect(en.settingsEvaluatedCyclesOutsideAppHelper, contains('with S'));
    expect(en.settingsEvaluatedCyclesOutsideAppHelper, contains('explicitly'));
    expect(
      en.settingsEvaluatedCyclesOutsideAppHelper,
      contains('does not infer'),
    );
    expect(en.settingsEvaluatedCyclesOutsideAppHelper, contains('subset'));
    expect(en.settingsEvaluatedCyclesOutsideAppHelper, contains('MDR'));
    expect(en.settingsEvaluatedCyclesOutsideAppHelper, contains('12-cycle'));

    expect(en.settingsPaperHistoryHelper, contains('completed'));
    expect(en.settingsPaperHistoryHelper, contains('evaluated'));
    expect(en.settingsPaperHistoryHelper, contains('explicitly'));
    expect(en.settingsPaperEarliestFirstHigherHelper, contains('only'));
    expect(en.settingsPaperEarliestFirstHigherHelper, contains('missing'));
    expect(en.settingsPaperEarliestFirstHigherHelper, contains('unknown'));
  });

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
