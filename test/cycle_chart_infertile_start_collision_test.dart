// The beginning-of-cycle label avoids a mucus-peak dot on any day covered by
// the label, not only a peak dot in the cycle's first column.
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/chart_pump.dart';

final _jan1 = DateTime.utc(2026, 1, 1);
final _jan15 = DateTime.utc(2026, 1, 15);

List<DailyEntry> _dailyEntries(DateTime start, int count) => [
  for (var i = 0; i < count; i++)
    DailyEntry(date: start.add(Duration(days: i)), bbtC: 36.5),
];

void main() {
  testWidgets('a peak dot on the adjacent day does not overlap the label', (
    WidgetTester tester,
  ) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 20),
        marks: [
          CycleMark(date: _jan1, type: CycleMarkTypes.cycleStart),
          CycleMark(date: _jan15, type: CycleMarkTypes.cycleStart),
          CycleMark(
            date: DateOnly.addDays(_jan1, 1),
            type: CycleMarkTypes.mucusPeakDay,
          ),
        ],
        infertileStartEntries: [
          InfertileStartEntry(effectiveFrom: _jan1, days: 8),
        ],
      ),
    );

    final label = tester.getRect(
      find.byKey(ValueKey('infertileStartLabel-${formatIsoDate(_jan1)}')),
    );
    final peakDot = tester.getRect(
      find.byKey(const ValueKey('inPlotPeakDot-1')),
    );
    final peakHalo = tester.getRect(
      find.byKey(const ValueKey('inPlotHaloPeakDot-1')),
    );
    expect(label.overlaps(peakDot), isFalse);
    expect(label.overlaps(peakHalo), isFalse);
  });
}
