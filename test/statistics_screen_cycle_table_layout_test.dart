// The cycle table's layout contract on a 360 dp phone: five columns fit,
// only the header row wraps, every data row stays on one line.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/statistics_harness.dart';

void main() {
  testWidgets('the cycle table keeps every data row on one line at 360 dp', (
    tester,
  ) async {
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      surfaceSize: const Size(360, 1800),
    );

    final table = tester.renderObject<RenderTable>(
      find.descendant(
        of: find.byKey(const ValueKey('statisticsCycleTable')),
        matching: find.byType(Table),
      ),
    );
    expect(table.columns, 5);
    // The header row plus one row per mark-opened cycle.
    expect(table.rows, 3);

    const columns = [
      'Start',
      'Bleeding',
      'FirstHigher',
      'HighPhaseDuration',
      'Length',
    ];
    for (var fact = 0; fact < table.rows - 1; fact++) {
      // The bleeding cell holds a single digit, so its height is the shared
      // cell style's one-line height: a wrapped sibling cell is taller.
      final singleLine = tester
          .getSize(cycleTableCell('Bleeding', fact))
          .height;
      for (final column in columns) {
        expect(
          tester.getSize(cycleTableCell(column, fact)).height,
          singleLine,
          reason: 'row $fact: the $column cell stays on one line',
        );
      }
    }

    // The row bands come from the table's own geometry: the header band is
    // taller than every data band, so the header is the only wrapping row.
    final headerHeight = table.getRowBox(0).height;
    for (var row = 1; row < table.rows; row++) {
      expect(
        table.getRowBox(row).height,
        lessThan(headerHeight),
        reason: 'data row ${row - 1} stays shorter than the header row',
      );
    }
  });
}
