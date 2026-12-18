// Widget tests of the cycle ordinal on the cycle chart: every cycle
// boundary day (the same isCycleBoundary predicate that draws the thick
// separator line) renders the "Cycle N" ordinal as an in-plot badge on the
// mucus-sign row, pinned to the cycle's first column, with N shifted by the
// persisted "cycles observed outside this app" setting. The leading
// pre-mark group carries no ordinal (the shared ordinal rule,
// lib/domain/cycle_grouping.dart — the evaluation table numbers through the
// same helper so the two surfaces cannot drift).
//
// Harness: the shared chart pump (chart_pump.dart) with the
// observedCyclesOutsideApp provider pinned per test; nothing is written to
// any database here (pure render-time display, ADR-0001).
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/chart_pump.dart';
import 'support/fixtures.dart';

/// Twenty-one consecutive tracked days from 2026-01-01 with a repeating
/// temperature run (the shared long-range fixture's first 21 days); the
/// cycleStart mark on 2026-01-10 opens the first boundary at day index 9.
DateTime boundaryDay(int index) => longRangeDay(index);

final _entries = longRangeEntries(21);

CycleMark _cycleStartAt(int index) =>
    CycleMark(date: boundaryDay(index), type: CycleMarkTypes.cycleStart);

/// Twelve tracked days from 2026-01-01 whose FIRST tracked day already
/// carries the cycleStart mark — tracking began right on a cycle start
/// (e.g. continued from the paper sheet), so no leading pre-mark group
/// exists.
final _firstDayStartEntries = longRangeEntries(12);

final _firstDayStartMark = CycleMark(
  date: longRangeDay(0),
  type: CycleMarkTypes.cycleStart,
);

void main() {
  /// The rendered ordinal text of the boundary day at [index] (keyed on the
  /// Text itself).
  String ordinalText(WidgetTester tester, int index) =>
      tester.widget<Text>(find.byKey(ValueKey('cycleOrdinal-$index'))).data!;

  testWidgets('the first cycle boundary carries the ordinal 1 without any '
      'outside-app cycles', (tester) async {
    await tester.pumpWidget(
      chartHarness(entries: _entries, marks: [_cycleStartAt(9)]),
    );
    await tester.pumpAndSettle();

    final ordinal = find.byKey(const ValueKey('cycleOrdinal-9'));
    expect(
      ordinal,
      findsOneWidget,
      reason:
          'the boundary day renders its ordinal label inside the plot '
          'on the mucus-sign row',
    );
    expect(
      ordinalText(tester, 9),
      'Cycle 1',
      reason: 'the first mark-opened cycle is "Cycle 1"',
    );
    // The leading pre-mark group carries no ordinal.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('cycleOrdinal-'),
      ),
      findsOneWidget,
      reason: 'no ordinal anywhere before the first cycleStart mark',
    );
  });

  testWidgets(
    'the ordinal shifts by the persisted outside-app count: the first '
    'boundary after 2 prior cycles reads "Cycle 3"',
    (tester) async {
      await tester.pumpWidget(
        chartHarness(
          entries: _entries,
          marks: [_cycleStartAt(9)],
          observedCyclesOutsideApp: 2,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        ordinalText(tester, 9),
        'Cycle 3',
        reason:
            'outside-app cycles shift every ordinal: prior count 2 '
            'makes the first boundary "Cycle 3"',
      );
    },
  );

  testWidgets('a second boundary is numbered one higher than the first '
      '(1, 2, …)', (tester) async {
    await tester.pumpWidget(
      chartHarness(
        entries: _entries,
        marks: [_cycleStartAt(9), _cycleStartAt(18)],
        observedCyclesOutsideApp: 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      ordinalText(tester, 9),
      'Cycle 2',
      reason: 'first boundary: prior count 1 + 1',
    );
    expect(
      ordinalText(tester, 18),
      'Cycle 3',
      reason: 'second boundary: prior count 1 + 2',
    );
  });

  testWidgets('the ordinal label renders in German '
      '(the l10n key mirrors the evaluation-table wording)', (tester) async {
    await tester.pumpWidget(
      chartHarness(
        entries: _entries,
        marks: [_cycleStartAt(9)],
        observedCyclesOutsideApp: 2,
        locale: const Locale('de'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      ordinalText(tester, 9),
      'Zyklus 3',
      reason: 'the German ordinal wording renders on the chart',
    );
  });

  testWidgets('a cycle start on the FIRST tracked day is a cycle boundary: '
      'the ordinal chip renders at index 0 as "Cycle 1"', (tester) async {
    await tester.pumpWidget(
      chartHarness(entries: _firstDayStartEntries, marks: [_firstDayStartMark]),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('cycleOrdinal-0')),
      findsOneWidget,
      reason:
          'the first tracked day opens the first cycle in the recorded '
          'range — its ordinal renders inside the plot like every other '
          'mark-opened start',
    );
    expect(
      ordinalText(tester, 0),
      'Cycle 1',
      reason: 'the first mark-opened cycle is "Cycle 1"',
    );
  });

  testWidgets('the first tracked day\'s ordinal shifts by the outside-app '
      'count like every other boundary', (tester) async {
    await tester.pumpWidget(
      chartHarness(
        entries: _firstDayStartEntries,
        marks: [_firstDayStartMark],
        observedCyclesOutsideApp: 2,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      ordinalText(tester, 0),
      'Cycle 3',
      reason:
          'outside-app cycles shift every ordinal: prior count 2 '
          'makes the range\'s first day "Cycle 3"',
    );
  });

  testWidgets('the ordinal chip and the beginning-of-cycle label share the '
      'same left inset at a cycle boundary, including the first column', (
    tester,
  ) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _entries,
        marks: [_cycleStartAt(0), _cycleStartAt(9)],
        infertileStartEntries: [
          InfertileStartEntry(effectiveFrom: boundaryDay(0), days: 0),
          InfertileStartEntry(effectiveFrom: boundaryDay(9), days: 0),
        ],
        locale: const Locale('de'),
      ),
    );

    final plot = tester.getRect(find.byType(LineChart));
    final columnWidth = plot.width / 21;
    for (final index in [0, 9]) {
      final iso = formatIsoDate(boundaryDay(index));
      final chip = tester.getRect(
        find.byKey(ValueKey('cycleOrdinalChip-$index')),
      );
      final label = tester.getRect(
        find.byKey(ValueKey('infertileStartLabel-$iso')),
      );
      expect(
        label.left,
        closeTo(chip.left, 0.5),
        reason:
            'day-index $index: the label and chip share the same '
            'cycle-boundary left inset',
      );
      expect(
        label.left - plot.left,
        closeTo(index * columnWidth + 2, 0.5),
        reason: 'day-index $index: the shared left inset is 2 px',
      );
    }
  });
}
