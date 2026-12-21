import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/statistics_harness.dart';

void main() {
  testWidgets('ONE recorded cycle: the table row shows, but no no-data '
      'note and nothing about lengths', (tester) async {
    await pumpStats(
      tester,
      entries: [
        DailyEntry(date: m(3, 1), bbtC: 36.4, bleeding: Bleeding.heavy),
        DailyEntry(date: m(3, 2), bbtC: 36.4, bleeding: Bleeding.medium),
      ],
      marks: [CycleMark(date: m(3, 1), type: CycleMarkTypes.cycleStart)],
    );

    // One mark-opened cycle — the table's row rule.
    expect(find.byKey(const ValueKey('statisticsRowStart-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('statisticsRowLength-0')), findsOneWidget);
    // No "no-data" note: a cycle start IS recorded — the note's own
    // wording promises exactly that threshold.
    expect(find.textContaining('once a first cycle start'), findsNothing);
    // The lengths surfaces stay hidden: the still-open cycle has no
    // countable length yet.
    for (final id in ['shortest', 'distribution']) {
      expect(
        find.byKey(ValueKey('statisticsCard-$id')),
        findsNothing,
        reason: '$id is a lengths surface, untouched by the one-cycle case',
      );
    }
  });

  group('memoized derived data', () {
    testWidgets('a year-2000 cycle-start mark settles with sane totals '
        'and no exception', (tester) async {
      await pumpStats(
        tester,
        entries: [
          DailyEntry(
            date: DateTime(2000, 1, 5),
            bbtC: 36.4,
            bleeding: Bleeding.medium,
          ),
        ],
        marks: [
          CycleMark(
            date: DateTime(2000, 1, 5),
            type: CycleMarkTypes.cycleStart,
          ),
        ],
      );
      await tester.pumpAndSettle();

      // The screen settles into the count card with the one recorded
      // mark-driven cycle — no grey screen, no far-past blow-up.
      expect(countCard(), findsOneWidget);
      expect(
        find.descendant(of: countCard(), matching: find.text('1')),
        findsOneWidget,
      );
    });
  });
}
