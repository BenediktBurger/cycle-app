import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/statistics_harness.dart';

void main() {
  testWidgets('the earliest summary card shows the one in-app figure '
      'and one outside line for the paper figure', (tester) async {
    // In-app the circled figure is cycle day 14; the paper figure on
    // cycle day 5 shows only on the outside line.
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      paperEarliestFirstHigherCycleDay: 5,
    );
    final summaryEarliest = find.byKey(
      const ValueKey('statisticsCard-earliest'),
    );
    expect(summaryEarliest, findsOneWidget);
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.text('Earliest circled higher measurement'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: summaryEarliest, matching: find.text('cycle day 14')),
      findsOneWidget,
      reason: 'the single figure: the verified in-app day',
    );
    expect(
      find.descendant(of: summaryEarliest, matching: find.text('cycle day 5')),
      findsNothing,
      reason: 'the paper figure is never the main figure',
    );
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.text(enL10n.statisticsFirstHigherOutsideApp(5)),
      ),
      findsOneWidget,
      reason: 'the paper figure lives on the outside line',
    );
  });

  testWidgets('the earliest summary card without a paper value: the one '
      'in-app figure and neither hint line nor outside line', (tester) async {
    await pumpStats(tester, entries: screenEntries(), marks: screenMarks());
    final summaryEarliest = find.byKey(
      const ValueKey('statisticsCard-earliest'),
    );
    expect(summaryEarliest, findsOneWidget);
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.text('Earliest circled higher measurement'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.textContaining('cycle day 14'),
      ),
      findsOneWidget,
      reason: 'the single figure: the verified in-app day',
    );
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.textContaining('outside:'),
      ),
      findsNothing,
      reason: 'no paper value — no outside line on the summary cards',
    );
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.textContaining(RegExp('from \\d+ cycles?')),
      ),
      findsNothing,
      reason: 'summary cards carry no count caption',
    );
    expect(
      find.textContaining('figures in parentheses'),
      findsNothing,
      reason: 'the summary figure carries neither a grouping nor a hint line',
    );
  });

  testWidgets('a paper earliest first higher surfaces on the summary '
      'card only', (tester) async {
    // In-app the circled figure is cycle day 14; a paper figure of cycle
    // day 5 exists only as the summary row's outside line.
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      paperEarliestFirstHigherCycleDay: 5,
    );
    expect(
      find.text('Earliest circled higher measurement'),
      findsOneWidget,
      reason: 'one on-screen card carries the earliest title',
    );
    final summaryEarliest = find.byKey(
      const ValueKey('statisticsCard-earliest'),
    );
    expect(summaryEarliest, findsOneWidget);
    expect(
      find.descendant(of: summaryEarliest, matching: find.text('cycle day 14')),
      findsOneWidget,
      reason: 'the single figure keeps the in-app day',
    );
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.text(enL10n.statisticsFirstHigherOutsideApp(5)),
      ),
      findsOneWidget,
      reason: 'the paper figure lives on the outside line',
    );
  });

  testWidgets('a divergent record with a paper earliest keeps the one true '
      'figure on the summary card plus the outside line', (tester) async {
    // The divergent in-app record (cycle 2's rise on cycle day 1, circled
    // figure = 14 — cycle 2 carries no measurable circle) with paper 5
    // pinned: the card keeps its single circled figure, the paper figure
    // shows on the one outside line.
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: divergentMarks(),
      paperEarliestFirstHigherCycleDay: 5,
    );
    final summaryEarliest = find.byKey(
      const ValueKey('statisticsCard-earliest'),
    );
    expect(summaryEarliest, findsOneWidget);
    expect(
      find.descendant(of: summaryEarliest, matching: find.text('cycle day 14')),
      findsOneWidget,
      reason: 'the single figure: the circled in-app day',
    );
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.text(enL10n.statisticsFirstHigherOutsideApp(5)),
      ),
      findsOneWidget,
      reason: 'the paper figure lives on the outside line',
    );
  });

  testWidgets('a paper earliest cannot qualify the circled figure in-app: '
      'the summary card shows the dash plus the outside line', (tester) async {
    // The narrow combination: the in-app cycle has a rise but NO marked
    // mucus peak, so no circled figure qualifies in-app. The follow-up
    // start (Mar 29) gives the cycle a countable length so the summary row
    // renders; the paper earliest value is pinned and surfaces as the
    // card's outside line.
    await pumpStats(
      tester,
      entries: [
        DailyEntry(date: m(3, 1), bbtC: 36.4),
        DailyEntry(date: m(3, 29), bbtC: 36.4),
      ],
      marks: [
        CycleMark(date: m(3, 1), type: CycleMarkTypes.cycleStart),
        CycleMark(date: m(3, 3), type: CycleMarkTypes.temperatureRise),
        CycleMark(date: m(3, 29), type: CycleMarkTypes.cycleStart),
      ],
      paperEarliestFirstHigherCycleDay: 5,
    );
    final summaryEarliest = find.byKey(
      const ValueKey('statisticsCard-earliest'),
    );
    expect(summaryEarliest, findsOneWidget);
    expect(
      find.descendant(of: summaryEarliest, matching: find.text('—')),
      findsOneWidget,
      reason:
          'the single figure dashes — the rise has no marked peak, so it '
          'is never a circled measurement in-app',
    );
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.text(enL10n.statisticsFirstHigherOutsideApp(5)),
      ),
      findsOneWidget,
      reason: 'the paper figure lives on the outside line',
    );
  });

  testWidgets('a rise without a marked peak dashes on the summary card '
      '(no outside line)', (tester) async {
    // The in-app cycle carries a rise mark but no mucus peak, so no circled
    // figure qualifies in-app. The follow-up start (Mar 29) gives the cycle
    // a countable length so the summary row renders.
    await pumpStats(
      tester,
      entries: [
        DailyEntry(date: m(3, 1), bbtC: 36.4),
        DailyEntry(date: m(3, 29), bbtC: 36.4),
      ],
      marks: [
        CycleMark(date: m(3, 1), type: CycleMarkTypes.cycleStart),
        CycleMark(date: m(3, 3), type: CycleMarkTypes.temperatureRise),
        CycleMark(date: m(3, 29), type: CycleMarkTypes.cycleStart),
      ],
    );
    final summaryEarliest = find.byKey(
      const ValueKey('statisticsCard-earliest'),
    );
    expect(summaryEarliest, findsOneWidget);
    expect(
      find.descendant(of: summaryEarliest, matching: find.text('—')),
      findsOneWidget,
      reason: 'the rise has no marked peak — no circle, no in-app figure',
    );
    expect(
      find.descendant(
        of: summaryEarliest,
        matching: find.textContaining('outside:'),
      ),
      findsNothing,
      reason: 'no paper value — no outside line on the summary cards',
    );
  });
}
