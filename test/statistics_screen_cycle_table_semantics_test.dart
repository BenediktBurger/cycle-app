import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/statistics_harness.dart';

String _cellLabel(WidgetTester tester, String column, int index) => tester
    .getSemantics(find.byKey(ValueKey('statisticsRow$column-$index')))
    .getSemanticsData()
    .label;

void main() {
  testWidgets('every data cell announces its column header and value', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpStats(tester, entries: screenEntries(), marks: screenMarks());

    expect(
      _cellLabel(tester, 'Start', 0),
      '${enL10n.termCycleStart}, 3/1/2026',
    );
    expect(
      _cellLabel(tester, 'Bleeding', 0),
      '${enL10n.statisticsBleedingDays}, 3',
    );
    expect(
      _cellLabel(tester, 'FirstHigher', 0),
      '${enL10n.statisticsTableCircledHigher}, 14',
    );
    expect(
      _cellLabel(tester, 'HighPhaseDuration', 0),
      '${enL10n.statisticsTableHighPhaseDuration}, 15',
    );
    expect(
      _cellLabel(tester, 'Length', 0),
      '${enL10n.statisticsTableLength}, 28',
    );

    // Row 1 has no circle, no rise and no length yet: the dash is the value,
    // so the header still anchors the announcement.
    expect(
      _cellLabel(tester, 'FirstHigher', 1),
      '${enL10n.statisticsTableCircledHigher}, —',
    );
    expect(
      _cellLabel(tester, 'HighPhaseDuration', 1),
      '${enL10n.statisticsTableHighPhaseDuration}, —',
    );
    expect(
      _cellLabel(tester, 'Length', 1),
      '${enL10n.statisticsTableLength}, —',
    );
    semantics.dispose();
  });

  testWidgets('the de surface announces the German headers', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpStats(
      tester,
      entries: screenEntries(),
      marks: screenMarks(),
      locale: const Locale('de'),
    );

    expect(
      _cellLabel(tester, 'Bleeding', 0),
      '${deL10n.statisticsBleedingDays}, 3',
    );
    expect(
      _cellLabel(tester, 'FirstHigher', 0),
      '${deL10n.statisticsTableCircledHigher}, 14',
    );
    expect(
      _cellLabel(tester, 'HighPhaseDuration', 1),
      '${deL10n.statisticsTableHighPhaseDuration}, —',
    );
    semantics.dispose();
  });
}
