import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/statistics_harness.dart';

void main() {
  testWidgets('a paper-only shortest value renders on the summary row even '
      'with no in-app lengths (paper-only user)', (tester) async {
    await pumpStats(
      tester,
      entries: [DailyEntry(date: m(3, 1), bbtC: 36.4)],
      marks: [CycleMark(date: m(3, 1), type: CycleMarkTypes.cycleStart)],
      paperShortestCycleLength: 21,
    );

    // One open in-app cycle: no countable in-app length — the summary row
    // still renders (the paper-only-shortest gate), with the in-app main
    // figure dashing and the paper figure only on the outside line.
    expect(metricCard('shortest'), findsOneWidget);
    expect(
      find.descendant(of: metricCard('shortest'), matching: find.text('—')),
      findsOneWidget,
      reason: 'the in-app main figure has no value to show',
    );
    expect(
      find.descendant(
        of: metricCard('shortest'),
        matching: find.text(enL10n.statisticsShortestOutsideApp(21)),
      ),
      findsOneWidget,
      reason: 'the paper figure lives on the outside line',
    );
    expect(
      find.descendant(of: metricCard('cycleLength'), matching: find.text('21')),
      findsNothing,
      reason: 'the paper value folds into the summary row only',
    );
    expect(
      find.descendant(of: metricCard('cycleLength'), matching: find.text('—')),
      findsNWidgets(4),
      reason: 'no countable in-app length — every metric row dashes',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.textContaining(RegExp('from \\d+ cycles?')),
      ),
      findsNothing,
      reason: 'the all-dash card carries no count caption',
    );
    // Single recorded facts do NOT enter the distribution machinery.
    expect(
      find.byKey(const ValueKey('statisticsCard-distribution')),
      findsNothing,
    );
  });

  testWidgets('the shortest summary card keeps the in-app minimum as the '
      'main figure and surfaces the paper figure on the outside line, and '
      'the count card stays out of the summary row', (tester) async {
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      paperShortestCycleLength: 21,
    );
    // The count card lives only on the top cycles-count surface; the
    // summary row holds shortest + earliest.
    expect(find.byKey(const ValueKey('statisticsCard-count')), findsNothing);
    expect(countCard(), findsOneWidget);
    // Shortest card: the in-app minimum stays the main figure untouched,
    // the paper figure shows on its own outside line.
    expect(
      find.descendant(of: metricCard('shortest'), matching: find.text('28')),
      findsOneWidget,
      reason: 'the in-app minimum is the main figure',
    );
    expect(
      find.descendant(
        of: metricCard('shortest'),
        matching: find.text(enL10n.statisticsShortestOutsideApp(21)),
      ),
      findsOneWidget,
      reason: 'the paper figure lives on the outside line',
    );
    expect(
      find.descendant(
        of: metricCard('shortest'),
        matching: find.textContaining(RegExp('from \\d+ cycles?')),
      ),
      findsNothing,
      reason: 'summary cards carry no count caption',
    );
    expect(
      find.descendant(of: metricCard('shortest'), matching: find.text('21')),
      findsNothing,
      reason: 'the paper figure is never a bare second figure',
    );
    expect(
      find.descendant(
        of: metricCard('cycleLength'),
        matching: find.text('Maximum'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: metricCard('cycleLength'), matching: find.text('28')),
      findsNWidgets(2),
      reason: 'the in-app minimum and maximum stay untouched by the paper 21',
    );
  });

  testWidgets('a paper shortest above the in-app minimum still surfaces on '
      'the outside line (no participation gate)', (tester) async {
    // Paper 30 loses against the in-app 28: the main figure stays the
    // plain in-app minimum, and the outside line shows the paper figure
    // anyway — the line is a recorded fact, not a better minimum.
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      paperShortestCycleLength: 30,
    );
    expect(
      find.descendant(of: metricCard('shortest'), matching: find.text('28')),
      findsOneWidget,
      reason: 'the smaller in-app minimum stays the main figure',
    );
    expect(
      find.descendant(
        of: metricCard('shortest'),
        matching: find.text(enL10n.statisticsShortestOutsideApp(30)),
      ),
      findsOneWidget,
      reason: 'the paper figure shows even when it adds nothing to the minimum',
    );
    // The paper 30 touches nothing on the metric card: min and max both
    // read the in-app 28.
    expect(
      find.descendant(of: metricCard('cycleLength'), matching: find.text('28')),
      findsNWidgets(2),
      reason: 'minimum and maximum duplicate the single value again',
    );
  });
}
