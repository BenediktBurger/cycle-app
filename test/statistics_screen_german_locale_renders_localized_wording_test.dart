import 'package:cycle_app/domain/marks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/statistics_harness.dart';

void main() {
  testWidgets('the German wording renders on the de surface', (tester) async {
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      observedOutsideApp: 3,
      locale: const Locale('de'),
    );

    for (final label in [
      'Beobachtete Zyklen',
      'in dieser App: 2',
      'außerhalb: 3',
      'Zykluslänge (Tage)',
      'Standardabweichung',
      'Früheste umrandete höhere Messung',
      'Zyklustag 14',
    ]) {
      expect(find.textContaining(label), findsWidgets, reason: 'de: "$label"');
    }

    // Titles shared with cycle-table headers are scoped to their card so the
    // header alone cannot satisfy them.
    for (final (card, title) in [
      (metricCard('bleedingDays'), 'Blutungstage'),
      (metricCard('firstHigher'), 'Erste umrandete höhere Messung (Zyklustag)'),
      (
        find.byKey(const ValueKey('statisticsMetric-firstHigherUntilEnd')),
        'Dauer der Hochlage (Tage)',
      ),
    ]) {
      expect(
        find.descendant(of: card, matching: find.text(title)),
        findsOneWidget,
        reason: 'de: the card title "$title"',
      );
    }

    final table = find.byKey(const ValueKey('statisticsCycleTable'));
    for (final header in [
      'Zyklusbeginn',
      'Blutungstage',
      'Erste umrandete höhere Messung (Zyklustag)',
      'Dauer der Hochlage (Tage)',
      'Länge (Tage)',
    ]) {
      expect(
        find.descendant(of: table, matching: find.text(header)),
        findsOneWidget,
        reason: 'de: the cycle table header "$header"',
      );
    }
    // The two length/duration titles carry their "(Tage)" unit; their bare
    // forms appear nowhere.
    expect(find.text('Zykluslänge'), findsNothing);
    expect(find.text('Dauer der Hochlage'), findsNothing);
    expect(
      tester.widget<Text>(cycleTableCell('HighPhaseDuration', 0)).data,
      '15',
      reason: 'de: the first cycle renders its rise-to-end span',
    );
    // The count captions in German: the singular wording on the three
    // single-fact metric cards, the plural on the two-bleeding-cycle card.
    expect(find.text('aus 1 Zyklus'), findsNWidgets(3));
    expect(find.text('aus 2 Zyklen'), findsOneWidget);
  });

  testWidgets(
    'de locale: the fraction rows render the German comma separator',
    (tester) async {
      await pumpStats(
        tester,
        entries: screenEntries(),
        marks: screenMarks(),
        locale: const Locale('de'),
      );

      // Same fixtures as the en descriptive card: one-decimal aggregates —
      // only the separator flips with the effective locale.
      expect(
        find.descendant(
          of: metricCard('cycleLength'),
          matching: find.text('28,0'),
        ),
        findsOneWidget,
        reason: 'the cycle-length average renders comma in de',
      );
      expect(
        find.descendant(
          of: metricCard('cycleLength'),
          matching: find.text('0,0'),
        ),
        findsOneWidget,
        reason: 'the cycle-length standard deviation renders comma in de',
      );
      expect(
        find.descendant(
          of: metricCard('bleedingDays'),
          matching: find.text('2,5'),
        ),
        findsOneWidget,
        reason: 'the bleeding-days average renders comma in de',
      );
    },
  );

  testWidgets('the retry surface speaks the German wording in the de '
      'locale', (tester) async {
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      locale: const Locale('de'),
      marksStreamFactory: () =>
          Stream<List<CycleMark>>.error(StateError('injected error')),
    );

    // The German wording is authoritative (language policy).
    expect(find.text('Laden fehlgeschlagen'), findsOneWidget);
    expect(find.text('Erneut versuchen'), findsOneWidget);
  });
}
