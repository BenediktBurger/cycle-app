// Widget tests of the settings pane's layout: the card order (general
// information -> paper history -> the remaining settings -> the export
// action card), the field grouping (name + birth date live in the general
// card, not under a "PDF-Export" title), the temperature-range note, and
// the anonymization note's home (inside the export card, at its switch).
//
// German locale + direct settings-screen pump;
// the pane is a lazy ListView, so the tests enlarge the surface
// (useTallSurface, like settings_persistence_test.dart) and assert
// the built children directly — never on compact-view assumptions.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';
import 'support/finders.dart';
import 'support/viewport.dart';

void main() {
  Future<void> pumpGermanSettingsPane(WidgetTester tester) async {
    await tester.pumpWidget(settingsHarness());
    await tester.pumpAndSettle();
  }

  /// The pane's card widgets in tree order. Called only when the enlarged
  /// surface has built the whole list (see the per-test useTallSurface).
  Iterable<Card> cards(WidgetTester tester) =>
      tester.widgetList<Card>(find.byType(Card));

  /// The settings pane's cards sit flat (no nested Cards), so a keyed
  /// descendant resolves each card unambiguously.
  Finder cardOf(Finder inner) =>
      find.ancestor(of: inner, matching: find.byType(Card));

  int indexOfCard(WidgetTester tester, Finder cardFinder) {
    final target = cardFinder.evaluate().single;
    final list = find.byType(Card).evaluate().toList();
    return list.indexOf(target);
  }

  group('card order', () {
    testWidgets('general information first, paper history next to it, language '
        'card after them, delete data stays the last card', (
      WidgetTester tester,
    ) async {
      // Tall enough that the lazy pane builds its WHOLE card list — the
      // delete-data card must be built to be found as the last card.
      useTallSurface(tester, width: 900, height: 4200);
      await pumpGermanSettingsPane(tester);

      final generalCard = find.byKey(const ValueKey('generalInfoCard'));
      final paperCard = find.byKey(const ValueKey('paperHistoryCard'));
      final infertileStartCard = find.byKey(
        const ValueKey('infertileStartCard'),
      );
      expect(
        generalCard,
        findsOneWidget,
        reason: 'the general-information card carries a test key',
      );
      expect(
        paperCard,
        findsOneWidget,
        reason: 'the paper-history card carries a test key',
      );
      expect(
        infertileStartCard,
        findsOneWidget,
        reason: 'the dedicated infertile-start card carries a test key',
      );
      final languageCard = cardOf(
        find.byKey(const ValueKey('languageSwitcher')),
      );
      final deleteCard = cardOf(
        find.byKey(const ValueKey('settingsDeleteDataButton')),
      );

      final positionGeneral = indexOfCard(tester, generalCard);
      final positionPaper = indexOfCard(tester, paperCard);
      final positionInfertileStart = indexOfCard(tester, infertileStartCard);
      final positionLanguage = indexOfCard(tester, languageCard);
      final positionDelete = indexOfCard(tester, deleteCard);

      expect(
        positionGeneral < positionPaper &&
            positionPaper < positionInfertileStart &&
            positionInfertileStart < positionLanguage,
        isTrue,
        reason:
            'the general-information card is followed directly by the '
            'paper-history card (the owner-ordered top of the pane), then '
            'the dedicated infertile-start card, and the language card '
            'comes only after them (got general @$positionGeneral, '
            'paper @$positionPaper, infertile start @$positionInfertileStart, '
            'language @$positionLanguage of ${cards(tester).length} cards)',
      );
      expect(
        positionDelete,
        cards(tester).length - 1,
        reason: 'the delete-data (danger) card stays the pane\'s last card',
      );
    });
  });

  group('general information card', () {
    testWidgets(
      'carries the name and birth-date fields plus the optional/usage '
      'caption, and no PDF-titled identifying card remains',
      (WidgetTester tester) async {
        useTallSurface(tester, width: 900, height: 4200);
        await pumpGermanSettingsPane(tester);

        final generalCard = find.byKey(const ValueKey('generalInfoCard'));
        expect(
          find.descendant(
            of: generalCard,
            matching: find.byKey(const ValueKey('pdfExportNameField')),
          ),
          findsOneWidget,
          reason: 'the name field moved into the general-information card',
        );
        expect(
          find.descendant(
            of: generalCard,
            matching: find.byKey(const ValueKey('pdfExportBirthDateField')),
          ),
          findsOneWidget,
          reason: 'the birth-date field moved into the card too',
        );
        expect(
          find.descendant(
            of: generalCard,
            matching: find.text(
              'Optional. Die Angaben werden für die Exportfunktion und die '
              'Statistik verwendet.',
            ),
          ),
          findsOneWidget,
          reason:
              'the card says right under its title that the entries are '
              'optional and what they are used for',
        );

        expect(
          find.text('PDF-Export'),
          findsOneWidget,
          reason:
              'the PDF-Export title belongs to the export ACTION card '
              'only — the identifying-values card is untitled',
        );
      },
    );
  });

  group('temperature-range note', () {
    testWidgets('the temperature-range card explains that the range bounds the '
        'cycle-tab chart and names the default', (WidgetTester tester) async {
      useTallSurface(tester, width: 900, height: 4200);
      await pumpGermanSettingsPane(tester);

      expect(
        find.text(
          'Sichtbarer Bereich des Temperaturdiagramms im Zyklus-Tab. '
          'Standard: 36–38 °C.',
        ),
        findsOneWidget,
        reason: 'the range setting states its effect and its 36–38 °C default',
      );
    });
  });

  group('anonymization note', () {
    testWidgets(
      'the note sits inside the export card, together with the anonymize '
      'switch (not at the data entry)',
      (WidgetTester tester) async {
        useTallSurface(tester, width: 900, height: 4200);
        await pumpGermanSettingsPane(tester);

        final note = find.text(
          'Blendet eingeschaltet Name und Geburtsdatum aus dem Kopfbereich '
          'des jeweiligen Exports aus, ohne die Speicherung zu ändern.',
        );
        expect(
          find.descendant(
            of: cardOf(pdfExportAnonymizeSwitch().first),
            matching: note,
          ),
          findsOneWidget,
          reason:
              'the anonymization explanation lives at the control it '
              'explains — the anonymize switch inside the export card',
        );
      },
    );
  });
}
