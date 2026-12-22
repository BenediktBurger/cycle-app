import 'dart:async';

import 'package:cycle_app/domain/chart_marks.dart';
import 'package:cycle_app/domain/cycle_chart_geometry.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/providers.dart';
import 'package:cycle_app/ui/cycle_marks.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/chart_pump.dart';
import 'support/finders.dart';
import 'support/provider_fixtures.dart';
import 'support/viewport.dart';

// Widget tests of the „Unfruchtbare Zeit am Zyklusanfang“ glyph on the cycle
// chart: the annotation span on the shared lane in the reference gray role,
// the vertical end tick spanning the full sex and mucus-peak rows when the
// limit is reached (including a clamped completed-cycle end; no tick on a
// trailing cycle before its limit), the localized day-count label at day 1,
// and the warning state that keeps the geometry intact.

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

({List<DailyEntry> entries, List<CycleMark> marks}) _evaluatedCycleHistory({
  required DateTime firstStart,
  required int count,
  int length = 28,
  int circleDay = 20,
}) {
  final entries = <DailyEntry>[];
  final marks = <CycleMark>[];
  for (var i = 0; i < count; i++) {
    final start = DateOnly.addDays(firstStart, i * length);
    final high = DateOnly.addDays(start, circleDay - 1);
    final low = DateOnly.previousDay(high);
    entries
      ..add(DailyEntry(date: low, bbtC: 36.4))
      ..add(DailyEntry(date: high, bbtC: 36.7));
    marks
      ..add(CycleMark(date: start, type: CycleMarkTypes.cycleStart))
      ..add(CycleMark(date: low, type: CycleMarkTypes.mucusPeakDay))
      ..add(CycleMark(date: high, type: CycleMarkTypes.temperatureRise));
  }
  return (entries: entries, marks: marks);
}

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

FlSpot? _suzArrowSpot(WidgetTester tester) {
  for (final bar in dotBars(tester)) {
    for (var i = 0; i < bar.spots.length; i++) {
      final painter = bar.dotData.getDotPainter(bar.spots[i], 0, bar, i);
      if (painter is SuzArrowDotPainter) return bar.spots[i];
    }
  }
  return null;
}

bool _hasSuzArrowPainter(WidgetTester tester) => _suzArrowSpot(tester) != null;

Rect _plotRect(WidgetTester tester) => tester.getRect(find.byType(LineChart));

CycleChartScale _chartScale(WidgetTester tester) {
  final data = chartData(tester);
  return CycleChartScale(
    min: data.minY,
    max: data.maxY,
    plotHeight: _plotRect(tester).height,
  );
}

double _rowY(WidgetTester tester, double offsetFromMaxK) {
  final scale = _chartScale(tester);
  return _plotRect(tester).top + scale.pixelFor(scale.max - offsetFromMaxK);
}

double _laneCenterY(WidgetTester tester) =>
    _rowY(tester, suzArrowTopInsetDegrees);

Future<void> _expectWarningAppearsWithoutMovingLine(
  WidgetTester tester,
  DateTime cycleStart,
  void Function(ProviderContainer container) change,
) async {
  expect(_warning(cycleStart), findsNothing);
  final before = tester.getRect(_line(cycleStart));
  final container = ProviderScope.containerOf(
    tester.element(find.byType(LineChart)),
    listen: false,
  );
  change(container);
  await tester.pumpAndSettle();

  expect(_warning(cycleStart), findsOneWidget);
  expect(tester.getRect(_line(cycleStart)), before);
}

void main() {
  testWidgets('a reached limit draws a horizontal line from the cycle first '
      'cell left border to the limit day right border plus a vertical tick '
      'spanning the full sex and mucus-peak rows and no arrow', (tester) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 20),
        marks: _cycleStarts([_jan1, _jan15]),
        infertileStartEntries: [_entry(_jan1, 8), _entry(_jan15, 0)],
      ),
    );

    final chartRect = _plotRect(tester);
    final laneCenterY = _laneCenterY(tester);
    final plotTopY = _rowY(tester, 0);
    final rowBandBottomY = _rowY(tester, suzBarHangSpanDegrees);
    final sexRowY = _rowY(tester, sexRowCenterOffsetK);
    final peakRowY = _rowY(tester, peakDotCenterOffsetK);
    final horizontal = tester.getRect(_line(_jan1));
    expect(horizontal.left, closeTo(chartDayLeftEdge(tester, 0), 0.5));
    expect(horizontal.right, closeTo(chartDayRightEdge(tester, 7), 0.5));
    expect(horizontal.center.dy, closeTo(laneCenterY, 0.5));
    expect(horizontal.top, greaterThan(chartRect.top));
    expect(horizontal.height, 2);
    expect(
      tester.widget<ColoredBox>(_line(_jan1)).color,
      chartScheme(tester).onSurfaceVariant,
    );
    expect(
      tester.widget<Text>(_label(_jan1)).style!.color,
      chartScheme(tester).onSurfaceVariant,
    );

    final tickFinder = _tick(_jan1);
    expect(tickFinder, findsOneWidget);
    final tick = tester.getRect(tickFinder);
    final dayEdge = chartDayRightEdge(tester, 7);
    expect(tick.center.dx, closeTo(dayEdge, 0.5));
    expect(tick.left, closeTo(dayEdge - 1, 0.5));
    expect(tick.right, closeTo(dayEdge + 1, 0.5));
    expect(tick.top, closeTo(plotTopY, 0.5));
    expect(tick.bottom, closeTo(rowBandBottomY, 0.5));
    expect(tick.center.dy, closeTo(laneCenterY, 0.5));
    expect(tick.width, 2);
    expect(tick.height, closeTo(rowBandBottomY - plotTopY, 0.5));
    expect(tick.top, lessThanOrEqualTo(sexRowY));
    expect(tick.bottom, greaterThanOrEqualTo(peakRowY));
    expect(
      tester.widget<ColoredBox>(tickFinder).color,
      chartScheme(tester).onSurfaceVariant,
    );
    expect(_hasSuzArrowPainter(tester), isFalse);
  });

  testWidgets('the beginning-of-cycle tick spans the same full row band as '
      'the SUZ vertical bar', (tester) async {
    final suzDay = _jan1.add(const Duration(days: 3));
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 12),
        marks: [
          ..._cycleStarts([_jan1]),
          CycleMark(date: suzDay, type: CycleMarkTypes.suzMorning),
        ],
        infertileStartEntries: [_entry(_jan1, 4)],
      ),
    );

    final data = chartData(tester);
    final suzBar = data.lineBarsData.singleWhere(
      (bar) =>
          bar.color == chartScheme(tester).onSurfaceVariant &&
          bar.spots.length == 2 &&
          bar.spots.first.x == bar.spots.last.x &&
          bar.spots.first.y == data.maxY,
    );
    expect(
      suzBar.spots.last.y,
      closeTo(data.maxY - suzBarHangSpanDegrees, 1e-9),
    );
    final suzTopY = _rowY(tester, data.maxY - suzBar.spots.first.y);
    final suzBottomY = _rowY(tester, data.maxY - suzBar.spots.last.y);
    final tick = tester.getRect(_tick(_jan1));

    expect(tick.top, closeTo(suzTopY, 0.5));
    expect(tick.bottom, closeTo(suzBottomY, 0.5));
    expect(tick.height, closeTo(suzBottomY - suzTopY, 0.5));
    expect(tick.center.dy, closeTo(_laneCenterY(tester), 0.5));
  });

  testWidgets('a limit-day sex X and peak dot stay clear of the full-row '
      'vertical limit tick', (tester) async {
    final limitDay = _jan1.add(const Duration(days: 7));
    final entries = [
      for (var i = 0; i < 10; i++)
        DailyEntry(
          date: _jan1.add(Duration(days: i)),
          bbtC: 36.5,
          sexTimings: i == 7 ? SexTiming.morning.bit : 0,
        ),
    ];
    await pumpChart(
      tester,
      chartHarness(
        entries: entries,
        marks: [
          ..._cycleStarts([_jan1]),
          CycleMark(date: limitDay, type: CycleMarkTypes.mucusPeakDay),
        ],
        infertileStartEntries: [_entry(_jan1, 8)],
      ),
    );

    final plotTopY = _rowY(tester, 0);
    final rowBandBottomY = _rowY(tester, suzBarHangSpanDegrees);
    final sexRowY = _rowY(tester, sexRowCenterOffsetK);
    final peakRowY = _rowY(tester, peakDotCenterOffsetK);
    final tick = tester.getRect(_tick(_jan1));
    final sexX = tester.getRect(
      find.byKey(const ValueKey('inPlotSex-7-morning')),
    );
    final peakDot = tester.getRect(
      find.byKey(const ValueKey('inPlotPeakDot-7')),
    );

    expect(tick.top, closeTo(plotTopY, 0.5));
    expect(tick.bottom, closeTo(rowBandBottomY, 0.5));
    expect(tick.top, lessThanOrEqualTo(sexRowY));
    expect(tick.bottom, greaterThanOrEqualTo(peakRowY));
    expect(tick.overlaps(sexX), isFalse);
    expect(tick.overlaps(peakDot), isFalse);
  });

  testWidgets(
    'an interior cycle start draws its horizontal line from its first '
    'cell left border to the limit day right border',
    (tester) async {
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(_jan1, 20),
          marks: _cycleStarts([_jan1, _jan15]),
          infertileStartEntries: [_entry(_jan1, 0), _entry(_jan15, 4)],
        ),
      );

      final horizontal = tester.getRect(_line(_jan15));
      expect(horizontal.left, closeTo(chartDayLeftEdge(tester, 14), 0.5));
      expect(horizontal.right, closeTo(chartDayRightEdge(tester, 17), 0.5));
      expect(horizontal.center.dy, closeTo(_laneCenterY(tester), 0.5));
    },
  );

  testWidgets('the beginning horizontal line and the SUZ arrow anchor on the '
      'same shared annotation lane', (tester) async {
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

    expect(suzArrowTopInsetDegrees, 0.1);
    final chartRect = _plotRect(tester);
    final data = chartData(tester);
    final scale = _chartScale(tester);
    final laneCenterY = _laneCenterY(tester);
    final horizontal = tester.getRect(_line(_jan1));
    expect(horizontal.center.dy, closeTo(laneCenterY, 0.5));
    expect(
      horizontal.center.dy,
      greaterThan(chartRect.top),
      reason: 'the shared lane is not the plot\'s top border',
    );

    final spot = _suzArrowSpot(tester);
    expect(spot, isNotNull);
    expect(spot!.y, closeTo(data.maxY - suzArrowTopInsetDegrees, 1e-9));
    final arrowCenterY = chartRect.top + scale.pixelFor(spot.y);
    expect(
      arrowCenterY,
      closeTo(horizontal.center.dy, 0.5),
      reason: 'the SUZ arrow and the beginning line share one lane',
    );
  });

  testWidgets('the day-count label sits on the mucus-peak row, the ordinal '
      'chip on the mucus-sign row, in collision-free order at the default '
      'range', (tester) async {
    final entries = [
      DailyEntry(
        date: _jan1,
        bbtC: 36.5,
        sexTimings: SexTiming.morning.bit,
        painMittelschmerz: true,
      ),
      ..._dailyEntries(_jan1.add(const Duration(days: 1)), 9),
    ];
    await pumpChart(
      tester,
      chartHarness(
        entries: entries,
        marks: _cycleStarts([_jan1]),
        infertileStartEntries: [_entry(_jan1, 8)],
      ),
    );

    final line = tester.getRect(_line(_jan1));
    final label = tester.getRect(_label(_jan1));
    final chip = tester.getRect(
      find.byKey(const ValueKey('cycleOrdinalChip-0')),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('cycleOrdinal-0')))
          .style!
          .color,
      chartScheme(tester).primary,
    );
    final sexX = tester.getRect(
      find.byKey(const ValueKey('inPlotSex-0-morning')),
    );
    final m = tester.getRect(find.byKey(const ValueKey('inPlotM-0')));
    final laneCenterY = _laneCenterY(tester);

    expect(
      label.center.dy,
      closeTo(_rowY(tester, peakDotCenterOffsetK), 0.5),
      reason: 'the day-count label sits on the mucus-peak row',
    );
    expect(
      chip.center.dy,
      closeTo(_rowY(tester, mucusRowCenterOffsetK), 0.5),
      reason: 'the ordinal chip sits on the mucus-sign row',
    );
    expect(sexX.center.dy, lessThan(laneCenterY));
    expect(line.center.dy, closeTo(laneCenterY, 0.5));
    expect(laneCenterY, lessThan(label.center.dy));
    expect(label.center.dy, lessThan(chip.center.dy));
    expect(chip.center.dy, lessThan(m.center.dy));
    expect(
      label.overlaps(sexX),
      isFalse,
      reason: 'the label clears the early-day sex X rects',
    );
    expect(
      label.overlaps(chip),
      isFalse,
      reason: 'the label and chip do not overlap',
    );
    expect(
      line.overlaps(label),
      isFalse,
      reason: 'the line clears the label below its lane',
    );
  });

  testWidgets(
    'the day-count label and ordinal chip painted text share the same '
    'cycle-boundary left inset and annotation style at the first and an '
    'interior boundary',
    (tester) async {
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(_jan1, 20),
          marks: _cycleStarts([_jan1, _jan15]),
          infertileStartEntries: [_entry(_jan1, 8), _entry(_jan15, 4)],
          locale: const Locale('de'),
        ),
      );

      for (final (index, cycleStart) in [(0, _jan1), (14, _jan15)]) {
        expectSharedChartAnnotationText(
          tester: tester,
          labelText: _label(cycleStart),
          chipText: find.byKey(ValueKey('cycleOrdinal-$index')),
          boundaryLeft: chartDayLeftEdge(tester, index),
          scenario: 'day-index $index',
        );
      }
    },
  );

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
      expect(horizontal.left, closeTo(chartDayLeftEdge(tester, 0), 0.5));
      expect(horizontal.left, closeTo(chartRect.left, 0.5));
      expect(horizontal.right, closeTo(chartDayRightEdge(tester, 4), 0.5));
      expect(horizontal.right, closeTo(chartRect.right, 0.5));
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
    'a future cycle-start mark does not make the current cycle look reached '
    'before its limit',
    (tester) async {
      final start = DateTime.utc(2026, 3, 1);
      final today = DateTime.utc(2026, 3, 5);
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(start, 5),
          marks: _cycleStarts([start, DateTime.utc(2026, 4, 1)]),
          infertileStartEntries: [_entry(start, 8)],
          now: () => today,
        ),
      );

      expect(_line(start), findsOneWidget);
      expect(_tick(start), findsNothing);
      final horizontal = tester.getRect(_line(start));
      expect(horizontal.right, closeTo(chartDayRightEdge(tester, 4), 0.5));
    },
  );

  testWidgets('a limit reached on today places the whole tick inside the plot '
      'at the chart\'s right border and needs no future column', (
    tester,
  ) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 6),
        marks: _cycleStarts([_jan1]),
        infertileStartEntries: [_entry(_jan1, 6)],
        locale: const Locale('de'),
      ),
    );

    final chartRect = _plotRect(tester);
    final horizontal = tester.getRect(_line(_jan1));
    expect(horizontal.right, closeTo(chartRect.right, 0.5));
    final tickFinder = _tick(_jan1);
    expect(tickFinder, findsOneWidget);
    final tick = tester.getRect(tickFinder);
    expect(tick.width, 2);
    expect(tick.left, greaterThanOrEqualTo(chartRect.left));
    expect(tick.right, lessThanOrEqualTo(chartRect.right + 0.5));
    expect(tick.right, closeTo(chartRect.right, 0.5));
    expect(tick.left, closeTo(chartRect.right - 2, 0.5));
    expect(dayLabel(6), findsNothing);
    expect(_labelText(tester, _jan1), '6 Tage');
  });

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
      final colW = chartRect.width / 20;
      final labelRect = tester.getRect(_label(last));
      expect(
        labelRect.left,
        closeTo(chartRect.left + 19 * colW + 4, 0.5),
        reason:
            'the label painted text uses the shared 4 px cycle-boundary inset',
      );
      expect(
        labelRect.right,
        lessThanOrEqualTo(chartRect.left + 20 * colW - 4 + 0.5),
        reason: 'the label stays clamped inside its cycle span',
      );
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
              bar.color == chartScheme(tester).onSurfaceVariant &&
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
        chartScheme(tester).error,
      );
      expect(
        tester.widget<Text>(_label(_jan1)).style!.color,
        chartScheme(tester).error,
      );
      expect(_warning(_jan1), findsOneWidget);
      expect(
        tester.widget<Icon>(_warning(_jan1)).color,
        chartScheme(tester).error,
      );
      final semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel('Warnung: länger als der berechnete Vorschlag'),
        findsOneWidget,
      );
      semantics.dispose();
    },
  );

  testWidgets(
    'a clamped limit above the live rule bound warns with both reasons '
    'under one warning icon',
    (tester) async {
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(_jan1, 20),
          marks: [
            ..._cycleStarts([_jan1, _jan15]),
            CycleMark(
              date: _jan1.add(const Duration(days: 5)),
              type: CycleMarkTypes.suzMorning,
            ),
          ],
          infertileStartEntries: [_entry(_jan1, 40)],
          observedCyclesOutsideApp: 12,
          shortestCycleLengthOutsideApp: 30,
          locale: const Locale('de'),
        ),
      );

      expect(_warning(_jan1), findsOneWidget);
      expect(
        tester.widget<Text>(_label(_jan1)).style!.color,
        chartScheme(tester).error,
      );
      final semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel(
          'Warnung: reicht über das Zyklusende hinaus und ist länger als '
          'der berechnete Vorschlag',
        ),
        findsOneWidget,
      );
      semantics.dispose();
      expect(
        tester.widget<ColoredBox>(_line(_jan1)).color,
        chartScheme(tester).error,
      );
      expect(
        tester.widget<ColoredBox>(_tick(_jan1)).color,
        chartScheme(tester).error,
      );
      expect(
        tester.widget<Icon>(_warning(_jan1)).color,
        chartScheme(tester).error,
      );
      final suzBars = chartData(tester).lineBarsData.where(
        (bar) =>
            bar.color == chartScheme(tester).onSurfaceVariant &&
            bar.spots.length == 2 &&
            bar.spots.first.x == bar.spots.last.x,
      );
      expect(suzBars, isNotEmpty, reason: 'SUZ stays reference gray');
    },
  );

  for (final days in [0, 8]) {
    testWidgets('a peak dot in the start column reserves label space without '
        'overlapping the $days-day label', (tester) async {
      await pumpChart(
        tester,
        chartHarness(
          entries: _dailyEntries(_jan1, 20),
          marks: [
            ..._cycleStarts([_jan1, _jan15]),
            CycleMark(date: _jan1, type: CycleMarkTypes.mucusPeakDay),
          ],
          infertileStartEntries: [_entry(_jan1, days)],
        ),
      );

      final peakDotFinder = find.byKey(const ValueKey('inPlotPeakDot-0'));
      final peakHaloFinder = find.byKey(const ValueKey('inPlotHaloPeakDot-0'));
      expect(peakDotFinder, findsOneWidget);
      final label = tester.getRect(_label(_jan1));
      final peakDot = tester.getRect(peakDotFinder);
      final peakHalo = tester.getRect(peakHaloFinder);
      expect(
        label.overlaps(peakDot),
        isFalse,
        reason: 'the day-count label clears the peak dot in day 1',
      );
      expect(
        label.overlaps(peakHalo),
        isFalse,
        reason: 'the day-count label clears the peak dot halo too',
      );
    });
  }

  testWidgets('a peak dot on the adjacent day does not overlap the label', (
    tester,
  ) async {
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 20),
        marks: [
          ..._cycleStarts([_jan1, _jan15]),
          CycleMark(
            date: DateOnly.addDays(_jan1, 1),
            type: CycleMarkTypes.mucusPeakDay,
          ),
        ],
        infertileStartEntries: [_entry(_jan1, 8)],
      ),
    );

    final label = tester.getRect(_label(_jan1));
    final peakDot = tester.getRect(
      find.byKey(const ValueKey('inPlotPeakDot-1')),
    );
    final peakHalo = tester.getRect(
      find.byKey(const ValueKey('inPlotHaloPeakDot-1')),
    );
    expect(label.overlaps(peakDot), isFalse);
    expect(label.overlaps(peakHalo), isFalse);
  });

  testWidgets('a history stream error keeps the chart and offers a retry that '
      'restores the annotation', (tester) async {
    final historyRetry = StreamRetryFixture<InfertileStartEntry>([
      _entry(_jan1, 8),
    ]);
    await pumpChart(
      tester,
      chartHarness(
        entries: _dailyEntries(_jan1, 5),
        marks: _cycleStarts([_jan1]),
        infertileStartEntriesStreamFactory: historyRetry.stream,
      ),
    );

    expect(find.byType(LineChart), findsOneWidget);
    expect(_label(_jan1), findsNothing);
    expect(
      find.byKey(const ValueKey('infertileStartEntriesStreamLoadError')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('infertileStartEntriesStreamRetryButton')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('infertileStartEntriesStreamLoadError')),
      findsNothing,
    );
    expect(_label(_jan1), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('changing a paper-history rule setting re-renders the warning '
      'without changing the line', (tester) async {
    await pumpFreshChart(
      tester,
      () => chartHarness(
        entries: _dailyEntries(_jan1, 5),
        marks: _cycleStarts([_jan1]),
        infertileStartEntries: [_entry(_jan1, 5)],
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
      ),
    );
    await _expectWarningAppearsWithoutMovingLine(tester, _jan1, (container) {
      container.read(shortestCycleLengthOutsideAppProvider.notifier).set(22);
    });

    final currentStart = DateOnly.addDays(_jan1, 11 * 28);
    final history = _evaluatedCycleHistory(firstStart: _jan1, count: 11);
    await pumpFreshChart(
      tester,
      () => chartHarness(
        entries: [...history.entries, ..._dailyEntries(currentStart, 8)],
        marks: [
          ...history.marks,
          ..._cycleStarts([currentStart]),
        ],
        infertileStartEntries: [_entry(currentStart, 8)],
        earliestFirstHigherCycleDayOutsideApp: 13,
        locale: const Locale('de'),
      ),
    );
    await _expectWarningAppearsWithoutMovingLine(tester, currentStart, (
      container,
    ) {
      container.read(evaluatedCyclesOutsideAppProvider.notifier).set(1);
    });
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
      expect(horizontal.right, closeTo(chartDayRightEdge(tester, 13), 0.5));
      final tick = tester.getRect(_tick(_jan1));
      expect(tick.center.dx, closeTo(chartDayRightEdge(tester, 13), 0.5));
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
        chartScheme(tester).error,
      );
      expect(
        tester.widget<ColoredBox>(_tick(_jan1)).color,
        chartScheme(tester).error,
      );
      expect(
        tester.widget<Icon>(_warning(_jan1)).color,
        chartScheme(tester).error,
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
