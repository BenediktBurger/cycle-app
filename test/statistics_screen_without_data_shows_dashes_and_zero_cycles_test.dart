import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/statistics_harness.dart';

void main() {
  testWidgets('no data: the dash surfaces and the zero cycle count', (
    tester,
  ) async {
    await pumpStats(tester);

    // The upstream wording: the mark-driven statistics appear from the
    // first recorded cycle start, not from two.
    expect(
      find.textContaining('once a first cycle start'),
      findsOneWidget,
      reason: 'the no-data note states the first-cycle-start threshold',
    );
    expect(
      find.descendant(of: countCard(), matching: find.text('0')),
      findsOneWidget,
    );
    for (final id in ['cycleLength', 'bleedingDuration', 'firstHigher']) {
      expect(
        find.descendant(of: metricCard(id), matching: find.text('Minimum')),
        findsOneWidget,
        reason: '$id keeps its rows',
      );
      // All four metric rows render the dash.
      expect(
        find.descendant(of: metricCard(id), matching: find.text('—')),
        findsNWidgets(4),
      );
      expect(
        find.descendant(
          of: metricCard(id),
          matching: find.textContaining(RegExp('from \\d+ cycles?')),
        ),
        findsNothing,
        reason: '$id has no data — no count caption under the dashes',
      );
    }
    final emptyUntilEnd = find.byKey(
      const ValueKey('statisticsMetric-firstHigherUntilEnd'),
    );
    expect(emptyUntilEnd, findsOneWidget);
    expect(
      find.descendant(
        of: emptyUntilEnd,
        matching: find.textContaining(RegExp('from \\d+ cycles?')),
      ),
      findsNothing,
      reason: 'the empty Hochlage card carries no count caption',
    );
    // The earliest surfaces: the empty case keeps the summary row (and
    // its earliest card) hidden entirely.
    expect(
      find.byKey(const ValueKey('statisticsCard-earliest')),
      findsNothing,
      reason: 'no summary row renders without any countable data',
    );
    // The fact-gated per-cycle table: no cycle start recorded, no rows
    // (with ANY later data the table's row count is the
    // recorded-count gate, never the lengths').
    expect(find.byKey(const ValueKey('statisticsCycleTable')), findsNothing);
  });

  testWidgets('without surface data the paper values change nothing '
      '(default null keeps the no-data screen)', (tester) async {
    await pumpStats(tester);

    expect(
      find.byKey(const ValueKey('statisticsCard-shortest')),
      findsNothing,
      reason: 'no paper value set — the empty case keeps its gate',
    );
  });
}
