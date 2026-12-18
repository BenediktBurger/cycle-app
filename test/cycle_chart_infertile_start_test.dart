import 'dart:async';

import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/providers.dart';
import 'package:cycle_app/ui/cycle_marks.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/chart_pump.dart';
import 'support/finders.dart';
import 'support/viewport.dart';

// Widget tests of the „Unfruchtbare Zeit am Zyklusanfang“ glyph on the cycle
// chart: the top annotation span in the evaluation color, the vertical end
// tick when the limit is reached (including a clamped completed-cycle end;
// no tick on a trailing cycle before its limit), the localized day-count
// label at day 1, and the warning state that keeps the geometry intact.

final _jan1 = DateTime.utc(2026, 1, 1);
final _jan15 = DateTime.utc(2026, 1, 15);

String _iso(DateTime date) => formatIsoDate(date);

InfertileStartEntry _entry(DateTime effectiveFrom, int days) =>
    InfertileStartEntry(effectiveFrom: effectiveFrom, days: days);

List<DailyEntry> _dailyEntries(DateTime start, int count) => [
  for (var i = 0; i < count; i++)
    DailyEntry(date: start.add(Duration(days: i)), bbtC: 36.5),
];

List<CycleMark> _cycleStarts(List<DateTime> starts) => [
  for (final start in starts)
    CycleMark(date: start, type: CycleMarkTypes.cycleStart),
];

Finder _line(DateTime cycleStart) =>
    find.byKey(ValueKey('infertileStartLine-${_iso(cycleStart)}'));

Finder _tick(DateTime cycleStart) =>
    find.byKey(ValueKey('infertileStartTick-${_iso(cycleStart)}'));

Finder _label(DateTime cycleStart) =>
    find.byKey(ValueKey('infertileStartLabel-${_iso(cycleStart)}'));

Finder _warning(DateTime cycleStart) =>
    find.byKey(ValueKey('infertileStartWarning-${_iso(cycleStart)}'));

String _labelText(WidgetTester tester, DateTime cycleStart) =>
    tester.widget<Text>(_label(cycleStart)).data!;

bool _hasSuzArrowPainter(WidgetTester tester) {
  for (final bar in dotBars(tester)) {
    for (var i = 0; i < bar.spots.length; i++) {
      final painter = bar.dotData.getDotPainter(bar.spots[i], 0, bar, i);
      if (painter is SuzArrowDotPainter) return true;
    }
  }
  return false;
}

void main() {
  testWidgets('a reached limit draws a horizontal line from day 1 to the limit '
      'column plus a vertical end tick and no arrow', (tester) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 20),
        marks: _cycleStarts([_jan1, _jan15]),
        infertileStartEntries: [_entry(_jan1, 8), _entry(_jan15, 0)],
      ),
    );

    final chartRect = tester.getRect(find.byType(LineChart));
    final horizontal = tester.getRect(_line(_jan1));
    expect(horizontal.left, closeTo(chartDotX(tester, 0), 0.5));
    expect(horizontal.right, closeTo(chartDotX(tester, 7), 0.5));
    expect(horizontal.top, closeTo(chartRect.top, 0.5));
    expect(horizontal.height, 2);
    expect(
      tester.widget<ColoredBox>(_line(_jan1)).color,
      chartScheme(tester).secondary,
    );

    final tickFinder = _tick(_jan1);
    expect(tickFinder, findsOneWidget);
    final tick = tester.getRect(tickFinder);
    expect(tick.center.dx, closeTo(chartDotX(tester, 7), 0.5));
    expect(tick.top, closeTo(chartRect.top, 0.5));
    expect(tick.width, 2);
    expect(tick.height, greaterThan(2));
    expect(tick.height, lessThan(chartRect.height));
    expect(
      tester.widget<ColoredBox>(tickFinder).color,
      chartScheme(tester).secondary,
    );
    expect(_hasSuzArrowPainter(tester), isFalse);
  });

  testWidgets(
    'a trailing cycle before its limit ends the line at today with no '
    'vertical tick and no future column',
    (tester) async {
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(_jan1, 5),
          marks: _cycleStarts([_jan1]),
          infertileStartEntries: [_entry(_jan1, 8)],
          locale: const Locale('de'),
        ),
      );

      final chartRect = tester.getRect(find.byType(LineChart));
      final horizontal = tester.getRect(_line(_jan1));
      expect(horizontal.left, closeTo(chartDotX(tester, 0), 0.5));
      expect(horizontal.right, closeTo(chartDotX(tester, 4), 0.5));
      expect(_tick(_jan1), findsNothing);
      expect(dayLabel(5), findsNothing);

      expect(_labelText(tester, _jan1), '8 Tage');
      expect(find.text('4 Tage'), findsNothing);
      final columnWidth = chartRect.width / 5;
      final labelRect = tester.getRect(_label(_jan1));
      expect(labelRect.left, greaterThanOrEqualTo(chartRect.left - 0.5));
      expect(labelRect.left, lessThan(chartRect.left + columnWidth));
    },
  );

  testWidgets(
    'a label at the rightmost cycle column stays inside its cycle span',
    (tester) async {
      useNarrowPhoneViewport(tester);
      final last = _jan1.add(const Duration(days: 19));
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(_jan1, 20),
          marks: _cycleStarts([_jan1, last]),
          infertileStartEntries: [_entry(last, 8)],
          locale: const Locale('de'),
        ),
      );

      final chartRect = tester.getRect(find.byType(LineChart));
      final labelRect = tester.getRect(_label(last));
      expect(labelRect.left, greaterThanOrEqualTo(chartRect.left - 0.5));
      expect(labelRect.right, lessThanOrEqualTo(chartRect.right + 0.5));
      expect(_labelText(tester, last), '8 Tage');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('zero days renders the localized label without a line', (
    tester,
  ) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 5),
        marks: _cycleStarts([_jan1]),
        infertileStartEntries: [_entry(_jan1, 0)],
        locale: const Locale('de'),
      ),
    );

    expect(_labelText(tester, _jan1), '0 Tage');
    expect(_line(_jan1), findsNothing);
    expect(_tick(_jan1), findsNothing);
  });

  testWidgets('the singular day label is localized', (tester) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 5),
        marks: _cycleStarts([_jan1]),
        infertileStartEntries: [_entry(_jan1, 1)],
        locale: const Locale('de'),
      ),
    );

    expect(_labelText(tester, _jan1), '1 Tag');
  });

  testWidgets('no entry renders no label and no glyph', (tester) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 5),
        marks: _cycleStarts([_jan1]),
      ),
    );

    expect(_label(_jan1), findsNothing);
    expect(_line(_jan1), findsNothing);
    expect(_tick(_jan1), findsNothing);
  });

  testWidgets('the glyph shares the SUZ color and bar weight', (tester) async {
    final suzDay = _jan1.add(const Duration(days: 3));
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 10),
        marks: [
          ..._cycleStarts([_jan1]),
          CycleMark(date: suzDay, type: CycleMarkTypes.suzMorning),
        ],
        infertileStartEntries: [_entry(_jan1, 4)],
      ),
    );

    final data = chartData(tester);
    final suzBars = data.lineBarsData
        .where(
          (bar) =>
              bar.color == chartScheme(tester).secondary &&
              bar.spots.length == 2 &&
              bar.spots.first.x == bar.spots.last.x &&
              bar.spots.first.y == data.maxY,
        )
        .toList();
    expect(suzBars, hasLength(1));
    final suzBar = suzBars.single;
    expect(suzBar.barWidth, 2);

    expect(tester.widget<ColoredBox>(_line(_jan1)).color, suzBar.color);
    expect(tester.widget<ColoredBox>(_tick(_jan1)).color, suzBar.color);
    expect(tester.getRect(_line(_jan1)).height, suzBar.barWidth);
    expect(tester.getRect(_tick(_jan1)).width, suzBar.barWidth);
  });

  testWidgets(
    'a live rule overrun marks the label and adds a warning icon while '
    'the line stays',
    (tester) async {
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(_jan1, 5),
          marks: _cycleStarts([_jan1]),
          infertileStartEntries: [_entry(_jan1, 8)],
          observedCyclesOutsideApp: 12,
          shortestCycleLengthOutsideApp: 30,
          locale: const Locale('de'),
        ),
      );

      final horizontal = tester.getRect(_line(_jan1));
      expect(horizontal.height, 2);
      expect(
        tester.widget<ColoredBox>(_line(_jan1)).color,
        chartScheme(tester).secondary,
      );
      expect(
        tester.widget<Text>(_label(_jan1)).style!.color,
        chartScheme(tester).error,
      );
      expect(_warning(_jan1), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel('Warnung: länger als der berechnete Vorschlag'),
        findsOneWidget,
      );
      semantics.dispose();
    },
  );

  testWidgets('changing a paper-history rule setting re-renders the warning '
      'without changing the line', (tester) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 5),
        marks: _cycleStarts([_jan1]),
        infertileStartEntries: [_entry(_jan1, 5)],
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
      ),
    );
    expect(_warning(_jan1), findsNothing);
    final before = tester.getRect(_line(_jan1));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LineChart)),
      listen: false,
    );
    container.read(shortestCycleLengthOutsideAppProvider.notifier).set(22);
    await tester.pumpAndSettle();

    expect(_warning(_jan1), findsOneWidget);
    expect(tester.getRect(_line(_jan1)), before);
  });

  testWidgets(
    'a limit crossing a completed cycle end clamps the line and tick to the '
    'cycle end and warns',
    (tester) async {
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(_jan1, 20),
          marks: _cycleStarts([_jan1, _jan15]),
          infertileStartEntries: [_entry(_jan1, 40)],
          locale: const Locale('de'),
        ),
      );

      final horizontal = tester.getRect(_line(_jan1));
      expect(horizontal.right, closeTo(chartDotX(tester, 13), 0.5));
      final tick = tester.getRect(_tick(_jan1));
      expect(tick.center.dx, closeTo(chartDotX(tester, 13), 0.5));
      expect(
        tester.widget<Text>(_label(_jan1)).style!.color,
        chartScheme(tester).error,
      );
      expect(_warning(_jan1), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel('Warnung: reicht über das Zyklusende hinaus'),
        findsOneWidget,
      );
      semantics.dispose();
      expect(
        tester.widget<ColoredBox>(_line(_jan1)).color,
        chartScheme(tester).secondary,
      );
    },
  );

  testWidgets('the glyph updates when the entries stream re-emits', (
    tester,
  ) async {
    final controller = StreamController<List<InfertileStartEntry>>();
    addTearDown(controller.close);
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 5),
        marks: _cycleStarts([_jan1]),
        infertileStartEntriesStream: controller.stream,
      ),
    );

    expect(_label(_jan1), findsNothing);

    controller.add([_entry(_jan1, 0)]);
    await tester.pumpAndSettle();
    expect(_labelText(tester, _jan1), '0 days');
    expect(_line(_jan1), findsNothing);

    controller.add([_entry(_jan1, 3)]);
    await tester.pumpAndSettle();
    expect(_labelText(tester, _jan1), '3 days');
    expect(_line(_jan1), findsOneWidget);
  });
}
