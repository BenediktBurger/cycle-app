import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/statistics_harness.dart';

void main() {
  testWidgets('the cycle-count card totals in-app and outside-app cycles '
      'with the meaning on the surface', (tester) async {
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      observedOutsideApp: 3,
    );

    // The card title and the total: 2 mark-opened cycles in the app + the
    // 3 outside-app cycles from the setting = 5 observed cycles.
    expect(
      find.descendant(of: countCard(), matching: find.text('Observed cycles')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: countCard(), matching: find.text('5')),
      findsOneWidget,
    );
    // The meaning stays on the surface: how the total is composed (one
    // composed caption line: "in this app: n · outside: m").
    expect(
      find.descendant(
        of: countCard(),
        matching: find.textContaining('in this app: 2'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: countCard(),
        matching: find.textContaining('outside: 3'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('per-metric min/max/average/std-dev cards for cycle length, '
      'bleeding duration and the circled higher measurement', (tester) async {
    await pumpStats(tester, entries: screenEntries(), marks: screenMarks());

    // Cycle length: one counted length (28 days, the open cycle 2 has
    // none) -> min/max 28, average 28.0, std-dev of one value 0.0.
    expect(metricCard('cycleLength'), findsOneWidget);
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.textContaining('(days)'),
      ),
      findsOneWidget,
      reason: 'the unit sits once in the card header',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('Cycle length'),
      ),
      findsNothing,
      reason: 'the header carries the unit instead',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('Minimum'),
      ),
      findsOneWidget,
      reason: 'the minimum row is present',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('Maximum'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('Average'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('Standard deviation'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: metricCard('cycleLength'), matching: find.text('28')),
      findsNWidgets(2),
      reason: 'min and max both carry the bare value',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('28 days'),
      ),
      findsNothing,
      reason: 'metric-card rows carry no unit',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('28.0'),
      ),
      findsOneWidget,
      reason: 'the average value',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('0.0'),
      ),
      findsOneWidget,
      reason: 'the std-dev of the single value',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text(enL10n.statisticsMetricFromCycles(1)),
      ),
      findsOneWidget,
      reason: 'only the closed cycle has a length — the caption says so',
    );

    // Bleeding duration: spans 3 (cycle 1) and 2 (cycle 2) -> min 2, max 3,
    // average 2.5, POPULATION std-dev 0.5.
    expect(
      find.descendant(
        of: metricCard('bleedingDuration'),
        matching: find.textContaining('(days)'),
      ),
      findsOneWidget,
      reason: 'the unit sits once in the card header',
    );
    expect(
      find.descendant(
        of: metricCard('bleedingDuration'),
        matching: find.text('Bleeding duration'),
      ),
      findsNothing,
      reason: 'the header carries the unit instead',
    );
    expect(
      find.descendant(
        of: metricCard('bleedingDuration'),
        matching: find.text('2'),
      ),
      findsOneWidget,
      reason: 'the minimum span, bare',
    );
    expect(
      find.descendant(
        of: metricCard('bleedingDuration'),
        matching: find.text('3'),
      ),
      findsOneWidget,
      reason: 'the maximum span, bare',
    );
    expect(
      find.descendant(
        of: metricCard('bleedingDuration'),
        matching: find.text('2.5'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: metricCard('bleedingDuration'),
        matching: find.text('0.5'),
      ),
      findsOneWidget,
      reason: 'population std-dev: sqrt(0.25)',
    );
    expect(
      find.descendant(
        of: metricCard('bleedingDuration'),
        matching: find.text(enL10n.statisticsMetricFromCycles(2)),
      ),
      findsOneWidget,
      reason: 'both bleeding cycles feed the card',
    );

    // The when-card keyed statisticsCard-firstHigher: cycle-day numbers,
    // not durations, so the header carries the cycle-day unit; the exact
    // text pins the circled wording.
    expect(metricCard('riseSpan'), findsNothing);
    final firstHigherCard = metricCard('firstHigher');
    expect(firstHigherCard, findsOneWidget);
    expect(
      find.descendant(
        of: firstHigherCard,
        matching: find.textContaining(
          RegExp(r'\(cycle day\)', caseSensitive: false),
        ),
      ),
      findsOneWidget,
      reason: 'the header carries the cycle-day unit',
    );
    expect(
      find.descendant(
        of: firstHigherCard,
        matching: find.text('First circled higher measurement (cycle day)'),
      ),
      findsOneWidget,
      reason: 'the header names the circled measurement',
    );
    // Cycle 1's first circle Mar 14 (measured 36.7 above the 36.4 low,
    // after the Mar 12 peak) resolves the when-figure — cycle day 14;
    // cycle 2 carries no circle. Single value: min and max duplicate it,
    // no spread.
    expect(
      find.descendant(of: firstHigherCard, matching: find.text('14')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: firstHigherCard, matching: find.text('14.0')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstHigherCard, matching: find.text('0.0')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: firstHigherCard,
        matching: find.text(enL10n.statisticsMetricFromCycles(1)),
      ),
      findsOneWidget,
      reason: 'only cycle 1 carries a circle',
    );
  });

  testWidgets('the shared rise-mark-until-end metric keeps the upstream '
      'counting rule on the shared card shape', (tester) async {
    await pumpStats(tester, entries: screenEntries(), marks: screenMarks());

    // The upstream metric: cycle 1's rise mark (Mar 14) counts to the
    // NEXT marked start (Mar 29) -> 15 — the same inclusive rule the
    // cycle table's column uses, so the metric and the table cannot
    // disagree. The trailing cycle has no known end here -> no value.
    final untilEnd = find.byKey(
      const ValueKey('statisticsMetric-firstHigherUntilEnd'),
    );
    expect(untilEnd, findsOneWidget);
    expect(
      find.descendant(of: untilEnd, matching: find.textContaining('(days)')),
      findsOneWidget,
      reason: 'the unit sits once in the card header',
    );
    expect(
      find.descendant(of: untilEnd, matching: find.text('15')),
      findsNWidgets(2),
      reason: 'min and max duplicate the single span, bare',
    );
    expect(
      find.descendant(of: untilEnd, matching: find.text('15.0')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: untilEnd, matching: find.text('0.0')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: untilEnd,
        matching: find.text(enL10n.statisticsMetricFromCycles(1)),
      ),
      findsOneWidget,
      reason: 'the one qualified span feeds the card',
    );
  });

  testWidgets('the per-cycle table renders below all other statistics', (
    tester,
  ) async {
    await pumpStats(tester, entries: screenEntries(), marks: screenMarks());

    final table = find.byKey(const ValueKey('statisticsCycleTable'));
    expect(table, findsOneWidget);
    // Two rows: one per mark-opened cycle (start-cell keyed).
    expect(find.byKey(const ValueKey('statisticsRowStart-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('statisticsRowStart-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('statisticsRowStart-2')), findsNothing);

    for (final header in [
      'Cycle start',
      'Bleeding days',
      'First circled higher measurement (cycle day)',
      'Duration of the higher phase (days)',
      'Length (days)',
    ]) {
      expect(
        find.descendant(of: table, matching: find.text(header)),
        findsOneWidget,
      );
    }

    // Row 0 (cycle Mar 1..Mar 28): bleeding days 3 (Mar 1-3), first
    // higher on day 14 of the cycle, a 15-day higher phase from the Mar 14
    // rise to the Mar 29 cycle end, length 28 days.
    expect(
      tester.widget<Text>(cycleTableCell('Start', 0)).data,
      '3/1/2026',
      reason: 'the start column carries the cycle start date',
    );
    expect(tester.widget<Text>(cycleTableCell('Bleeding', 0)).data, '3');
    expect(tester.widget<Text>(cycleTableCell('FirstHigher', 0)).data, '14');
    expect(
      tester.widget<Text>(cycleTableCell('HighPhaseDuration', 0)).data,
      '15',
      reason: 'the row carries its own rise-to-end span',
    );
    expect(tester.widget<Text>(cycleTableCell('Length', 0)).data, '28');

    // Row 1 (the trailing cycle): no length, no circle yet, and no rise of
    // its own, so no higher phase either. The other cells carry their
    // values (bleeding days 2, start date).
    expect(tester.widget<Text>(cycleTableCell('Start', 1)).data, '3/29/2026');
    expect(tester.widget<Text>(cycleTableCell('Bleeding', 1)).data, '2');
    expect(
      tester.widget<Text>(cycleTableCell('FirstHigher', 1)).data,
      '—',
      reason: 'the trailing cycle carries no circle yet',
    );
    expect(
      tester.widget<Text>(cycleTableCell('HighPhaseDuration', 1)).data,
      '—',
      reason: 'the trailing cycle carries no rise of its own',
    );
    expect(
      tester.widget<Text>(cycleTableCell('Length', 1)).data,
      '—',
      reason: 'the trailing cycle carries no length yet',
    );

    // Below ALL other statistics: the table sits lower than the count
    // card and lower than the rise-mark-until-end metric card.
    final countCardTop = tester.getTopLeft(
      find.byKey(const ValueKey('statisticsCard-cyclesCount')),
    );
    final untilEndTop = tester.getTopLeft(
      find.byKey(const ValueKey('statisticsMetric-firstHigherUntilEnd')),
    );
    expect(tester.getTopLeft(table).dy, greaterThan(countCardTop.dy));
    expect(tester.getTopLeft(table).dy, greaterThan(untilEndTop.dy));
  });

  testWidgets('the earliest summary card shows ONE figure: the earliest '
      'circled higher measurement', (tester) async {
    await pumpStats(tester, entries: screenEntries(), marks: screenMarks());

    final summaryEarliest = find.byKey(
      const ValueKey('statisticsCard-earliest'),
    );
    expect(summaryEarliest, findsOneWidget);
    // Cycle 1's first circle Mar 14 lies after its Mar 12 peak, start
    // Mar 1: cycle day 14, the card's single figure.
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.textContaining('cycle day 14'),
      ),
      findsOneWidget,
      reason: 'exactly one figure: the in-app circled day',
    );
  });

  testWidgets('a divergent record keeps the one circled figure on the '
      'summary card', (tester) async {
    await pumpStats(tester, entries: screenEntries(), marks: divergentMarks());

    final summaryEarliest = find.byKey(
      const ValueKey('statisticsCard-earliest'),
    );
    expect(summaryEarliest, findsOneWidget);
    // Cycle 1's first circle is cycle day 14 and cycle 2 adds none: its
    // rise has no measurable circle.
    final figures = tester
        .widgetList<Text>(
          find.descendant(
            of: summaryEarliest,
            matching: find.textContaining('cycle day'),
          ),
        )
        .map((t) => t.data!)
        .toList();
    expect(figures, [
      'cycle day 14',
    ], reason: 'the single figure is the circled day alone');
  });

  testWidgets('the bleeding card counts bleeding days per cycle and agrees '
      'with the table', (tester) async {
    // Cycle 1 (Mar 1..Apr 19, 50 days) bleeds on Mar 1 and has late
    // spotting on Apr 8 (cycle day 39) -> 2 bleeding days, not a 39-day
    // span. Cycle 2 (start Apr 20) has no bleeding days -> 0.
    await pumpStats(
      tester,
      entries: [
        DailyEntry(date: m(3, 1), bleeding: Bleeding.heavy),
        DailyEntry(date: m(4, 8), bleeding: Bleeding.spotting),
      ],
      marks: [
        CycleMark(date: m(3, 1), type: CycleMarkTypes.cycleStart),
        CycleMark(date: m(4, 20), type: CycleMarkTypes.cycleStart),
      ],
    );

    final card = metricCard('bleedingDuration');
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('0')),
      findsOneWidget,
      reason: 'minimum over [2, 0] is 0',
    );
    expect(
      find.descendant(of: card, matching: find.text('2')),
      findsOneWidget,
      reason: 'maximum over [2, 0] is 2',
    );
    expect(
      find.descendant(of: card, matching: find.text('1.0')),
      findsNWidgets(2),
      reason: 'average and population std-dev of [2, 0] are both 1.0',
    );
    expect(
      find.descendant(
        of: card,
        matching: find.text(enL10n.statisticsMetricFromCycles(2)),
      ),
      findsOneWidget,
      reason: 'both mark-driven cycles feed the card',
    );
    expect(
      find.descendant(of: card, matching: find.textContaining('39')),
      findsNothing,
      reason: 'late spotting never inflates the card to a span',
    );

    final tableBleeding = [
      tester.widget<Text>(cycleTableCell('Bleeding', 0)).data!,
      tester.widget<Text>(cycleTableCell('Bleeding', 1)).data!,
    ];
    expect(tableBleeding, [
      '2',
      '0',
    ], reason: 'the table carries the same per-cycle counts');
    for (final cell in tableBleeding) {
      expect(
        find.descendant(of: card, matching: find.text(cell)),
        findsOneWidget,
        reason: 'the card reports the same values as the table column',
      );
    }
  });

  testWidgets('a rise without a measurable circle dashes in the table and '
      'the circle-less cycle feeds no metric value', (tester) async {
    await pumpStats(tester, entries: screenEntries(), marks: divergentMarks());

    expect(
      tester.widget<Text>(cycleTableCell('FirstHigher', 1)).data,
      '—',
      reason: 'cycle 2 marks a peak and a rise on one day — no circle exists',
    );
    // The duration column is anchored on the rise mark, so the same cycle
    // still reports its own two-day span (Mar 29 rise to the Mar 31
    // observed end) — the two columns are not the same fact.
    expect(
      tester.widget<Text>(cycleTableCell('HighPhaseDuration', 1)).data,
      '2',
      reason: 'cycle 2 owns a rise even though it has no circle',
    );
    expect(
      find.descendant(
        of: metricCard('firstHigher'),
        matching: find.text(enL10n.statisticsMetricFromCycles(1)),
      ),
      findsOneWidget,
      reason: 'only cycle 1 contributes a circled cycle day',
    );
    // The single value 14: min and max duplicate it, mean 14.0, std-dev
    // 0.0.
    expect(
      find.descendant(of: metricCard('firstHigher'), matching: find.text('14')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(
        of: metricCard('firstHigher'),
        matching: find.text('14.0'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: metricCard('firstHigher'),
        matching: find.text('0.0'),
      ),
      findsOneWidget,
    );
  });
}
