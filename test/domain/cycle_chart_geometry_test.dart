// Pure-Dart pins for the cycle chart's value→pixel and day-column geometry.
// Expected numbers are derived by hand from the chart's contract, not by
// calling the code under test.
import 'package:cycle_app/domain/cycle_chart_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CycleChartScale', () {
    const scale = CycleChartScale(min: 36, max: 38, plotHeight: 260);

    test('pixelFor puts the scale bounds on the plot top and bottom edges', () {
      expect(scale.pixelFor(38), 0);
      expect(scale.pixelFor(36), 260);
    });

    test('pixelFor halves the plot height at the scale midpoint', () {
      expect(scale.pixelFor(37), 130);
      expect(scale.pixelFor(37.5), closeTo(65, 1e-9));
      expect(scale.pixelFor(36.5), closeTo(195, 1e-9));
    });

    test('ticks step every half degree across 36–38 °C inclusive', () {
      expect(scale.ticks, [36, 36.5, 37, 37.5, 38]);
    });

    test(
      'ticks cover a half-degree-aligned sub-range without overshooting',
      () {
        const subRange = CycleChartScale(min: 36.5, max: 37.5, plotHeight: 260);
        expect(subRange.ticks, [36.5, 37, 37.5]);
      },
    );
  });

  group('chartHeightFor', () {
    test('a two-degree span uses the 260 px base height', () {
      expect(chartHeightFor(min: 36, max: 38), 260);
    });

    test('a three-degree span still uses the 260 px base height', () {
      expect(chartHeightFor(min: 35, max: 38), 260);
    });

    test('a four-degree span grows to 340 px', () {
      expect(chartHeightFor(min: 34, max: 38), 340);
    });

    test('a fractional span beyond three degrees grows linearly', () {
      expect(chartHeightFor(min: 34.5, max: 38), 300);
    });

    test('a six-degree span is capped at 400 px', () {
      expect(chartHeightFor(min: 32, max: 38), 400);
    });
  });

  group('chartDayColumns', () {
    test('five days fitting a 752 px viewport split it evenly', () {
      final columns = chartDayColumns(
        dayCount: 5,
        scrollViewport: 752,
        minColumnWidth: 21,
      );
      expect(columns.columnWidth, closeTo(150.4, 1e-9));
      expect(columns.contentWidth, 752);
    });

    test('sixty days overflow at the minimum width and keep 1260 px', () {
      final columns = chartDayColumns(
        dayCount: 60,
        scrollViewport: 752,
        minColumnWidth: 21,
      );
      expect(columns.columnWidth, 21);
      expect(columns.contentWidth, 1260);
    });

    test('a range exactly filling the viewport at 21 px still fits', () {
      final columns = chartDayColumns(
        dayCount: 36,
        scrollViewport: 756,
        minColumnWidth: 21,
      );
      expect(columns.columnWidth, 21);
      expect(columns.contentWidth, 756);
    });
  });

  group('firstVisibleDay', () {
    test('a zero offset starts at day 0', () {
      expect(
        firstVisibleDay(scrollOffset: 0, columnWidth: 21, dayCount: 10),
        0,
      );
    });

    test('an offset into the second column reports day 1', () {
      expect(
        firstVisibleDay(scrollOffset: 21.9, columnWidth: 21, dayCount: 10),
        1,
      );
    });

    test('an offset past the content clamps to the last day', () {
      expect(
        firstVisibleDay(scrollOffset: 1000, columnWidth: 21, dayCount: 10),
        9,
      );
    });

    test('a negative offset clamps to day 0', () {
      expect(
        firstVisibleDay(scrollOffset: -5, columnWidth: 21, dayCount: 10),
        0,
      );
    });
  });

  group('windowMarginDays', () {
    test('a 752 px viewport over 21 px columns rounds up to 36 columns', () {
      expect(windowMarginDays(viewportWidth: 752, columnWidth: 21), 36);
    });

    test('an exact column multiple yields that many margin columns', () {
      expect(windowMarginDays(viewportWidth: 63, columnWidth: 21), 3);
    });

    test('a viewport narrower than one column rounds up to one column', () {
      expect(windowMarginDays(viewportWidth: 10, columnWidth: 21), 1);
    });

    test('a zero column width yields no margin', () {
      expect(windowMarginDays(viewportWidth: 752, columnWidth: 0), 0);
    });
  });

  group('chartDayWindow', () {
    test(
      'a fresh offset-0 window spans the visible columns plus one screen',
      () {
        final window = chartDayWindow(
          dayCount: 40,
          viewportWidth: 100,
          columnWidth: 21,
          scrollOffset: 0,
          parkedStart: 0,
          parkedEnd: 0,
        );
        expect(window.start, 0);
        expect(window.end, 10);
      },
    );

    test('the max-extent offset parks the window against the last day', () {
      final window = chartDayWindow(
        dayCount: 40,
        viewportWidth: 100,
        columnWidth: 21,
        scrollOffset: 740,
        parkedStart: 0,
        parkedEnd: 0,
      );
      expect(window.start, 29);
      expect(window.end, 39);
    });

    test(
      'a parked window that still covers visible plus one seam is reused',
      () {
        final window = chartDayWindow(
          dayCount: 40,
          viewportWidth: 100,
          columnWidth: 21,
          scrollOffset: 0,
          parkedStart: 0,
          parkedEnd: 10,
        );
        expect(window.start, 0);
        expect(window.end, 10);
      },
    );

    test('parked edges exactly meeting visible plus one seam are reused', () {
      final window = chartDayWindow(
        dayCount: 40,
        viewportWidth: 100,
        columnWidth: 21,
        scrollOffset: 0,
        parkedStart: 0,
        parkedEnd: 5,
      );
      expect(window.start, 0);
      expect(window.end, 5);
    });

    test('a parked window shorter than one column re-parks', () {
      final window = chartDayWindow(
        dayCount: 40,
        viewportWidth: 100,
        columnWidth: 21,
        scrollOffset: 0,
        parkedStart: 5,
        parkedEnd: 5,
      );
      expect(window.start, 0);
      expect(window.end, 10);
    });

    test('scrolling past the parked edge re-parks with fresh margins', () {
      final window = chartDayWindow(
        dayCount: 40,
        viewportWidth: 100,
        columnWidth: 21,
        scrollOffset: 200,
        parkedStart: 0,
        parkedEnd: 10,
      );
      expect(window.start, 3);
      expect(window.end, 20);
    });

    test('a viewport wider than the content clamps both ends to the days', () {
      final window = chartDayWindow(
        dayCount: 4,
        viewportWidth: 1000,
        columnWidth: 21,
        scrollOffset: 0,
        parkedStart: 0,
        parkedEnd: 0,
      );
      expect(window.start, 0);
      expect(window.end, 3);
    });
  });

  group('dayIndexAtPlotX', () {
    test('a tap at the plot origin maps to day 0', () {
      expect(dayIndexAtPlotX(localX: 0, plotWidth: 1260, dayCount: 60), 0);
    });

    test('a tap at the first column center maps to day 0', () {
      expect(dayIndexAtPlotX(localX: 10.5, plotWidth: 1260, dayCount: 60), 0);
    });

    test('a tap at column 58 center of a 60-day plot maps to day 58', () {
      expect(
        dayIndexAtPlotX(localX: 1228.5, plotWidth: 1260, dayCount: 60),
        58,
      );
    });

    test('a tap past the right edge clamps to the last day', () {
      expect(dayIndexAtPlotX(localX: 5000, plotWidth: 1260, dayCount: 60), 59);
    });

    test('a tap left of the plot clamps to day 0', () {
      expect(dayIndexAtPlotX(localX: -50, plotWidth: 1260, dayCount: 60), 0);
    });
  });

  group('scrollOffsetCenteringDay', () {
    test('day 0 clamps to the start of the scroll extent', () {
      expect(
        scrollOffsetCenteringDay(
          dayIndex: 0,
          columnWidth: 21,
          viewportWidth: 100,
          maxScrollExtent: 1000,
        ),
        0,
      );
    });

    test('an interior day centers its column in the viewport', () {
      expect(
        scrollOffsetCenteringDay(
          dayIndex: 10,
          columnWidth: 21,
          viewportWidth: 100,
          maxScrollExtent: 1000,
        ),
        closeTo(170.5, 1e-9),
      );
    });

    test('a far day clamps to the maximum scroll extent', () {
      expect(
        scrollOffsetCenteringDay(
          dayIndex: 100,
          columnWidth: 21,
          viewportWidth: 100,
          maxScrollExtent: 500,
        ),
        500,
      );
    });
  });

  group('weekendBandSpan', () {
    test('day 0 spans half a column before the origin and half after', () {
      final span = weekendBandSpan(dayIndex: 0, dayCount: 10);
      expect(span.x1, -0.5);
      expect(span.x2, 0.5);
    });

    test('the last day reaches half a column past the content end', () {
      final span = weekendBandSpan(dayIndex: 9, dayCount: 10);
      expect(span.x1, 8.5);
      expect(span.x2, 9.5);
    });

    test('an interior day spans one column centered on its index', () {
      final span = weekendBandSpan(dayIndex: 3, dayCount: 10);
      expect(span.x1, 2.5);
      expect(span.x2, 3.5);
    });
  });

  group('ordinalBadgeTop', () {
    const scale = CycleChartScale(min: 36, max: 38, plotHeight: 260);

    test('a normal range centers the badge on the given row', () {
      expect(
        ordinalBadgeTop(scale: scale, rowCenterOffsetK: 0.15, badgeHeight: 14),
        closeTo(12.5, 1e-9),
      );
    });

    test('the mucus-sign row centers the chip below the peak row', () {
      expect(
        ordinalBadgeTop(scale: scale, rowCenterOffsetK: 0.25, badgeHeight: 14),
        closeTo(25.5, 1e-9),
      );
    });

    test('a degenerate range clamps the chip top inside the plot', () {
      const narrow = CycleChartScale(min: 37.9, max: 38, plotHeight: 260);
      expect(
        ordinalBadgeTop(scale: narrow, rowCenterOffsetK: 0.15, badgeHeight: 14),
        246,
      );
    });

    test('a row above the scale max clamps the chip top to the plot top', () {
      expect(
        ordinalBadgeTop(scale: scale, rowCenterOffsetK: -0.15, badgeHeight: 14),
        0,
      );
    });
  });

  group('nextCycleBoundaryIndex', () {
    bool isBoundary(int day) => const {2, 5, 8}.contains(day);

    test('the next boundary after day 0 is the first boundary day', () {
      expect(
        nextCycleBoundaryIndex(index: 0, dayCount: 10, isBoundary: isBoundary),
        2,
      );
    });

    test('a boundary day reports the following boundary, not itself', () {
      expect(
        nextCycleBoundaryIndex(index: 2, dayCount: 10, isBoundary: isBoundary),
        5,
      );
    });

    test('the last boundary falls back to dayCount when none follows', () {
      expect(
        nextCycleBoundaryIndex(index: 8, dayCount: 10, isBoundary: isBoundary),
        10,
      );
    });

    test('a boundary immediately after the index is returned', () {
      expect(
        nextCycleBoundaryIndex(
          index: 3,
          dayCount: 10,
          isBoundary: (day) => day == 4,
        ),
        4,
      );
    });
  });

  group('ordinalBadgeSpan', () {
    bool boundaries(int day) => const {5, 10}.contains(day);

    test(
      'a chip starts one inset into its column and runs to the next boundary',
      () {
        final span = ordinalBadgeSpan(
          boundaryIndex: 5,
          windowEnd: 15,
          dayCount: 20,
          columnWidth: 21,
          columnInset: 2,
          isBoundary: boundaries,
        );
        expect(span.left, 107);
        expect(span.maxWidth, 101);
      },
    );

    test('the window end limits a chip whose next boundary lies beyond it', () {
      final span = ordinalBadgeSpan(
        boundaryIndex: 5,
        windowEnd: 7,
        dayCount: 20,
        columnWidth: 21,
        columnInset: 2,
        isBoundary: boundaries,
      );
      expect(span.left, 107);
      expect(span.maxWidth, 59);
    });

    test('with no following boundary the chip runs to dayCount', () {
      final span = ordinalBadgeSpan(
        boundaryIndex: 5,
        windowEnd: 9,
        dayCount: 10,
        columnWidth: 21,
        columnInset: 2,
        isBoundary: (day) => day == 5,
      );
      expect(span.left, 107);
      expect(span.maxWidth, 101);
    });
  });

  group('topAnchoredGlyphTop', () {
    const scale = CycleChartScale(min: 36, max: 38, plotHeight: 260);

    test('a row 0.15 K below the max with a 12 px glyph starts at 13.5', () {
      expect(
        topAnchoredGlyphTop(scale: scale, centerOffsetK: 0.15, glyphHeight: 12),
        closeTo(13.5, 1e-9),
      );
    });

    test('a row at the scale max starts its glyph half above the plot top', () {
      expect(
        topAnchoredGlyphTop(scale: scale, centerOffsetK: 0, glyphHeight: 12),
        -6,
      );
    });
  });

  group('bottomAnchoredGlyphTop', () {
    const scale = CycleChartScale(min: 36, max: 38, plotHeight: 260);

    test('a row 0.05 K above the min with a 12 px glyph starts at 247.5', () {
      expect(
        bottomAnchoredGlyphTop(
          scale: scale,
          centerOffsetK: 0.05,
          glyphHeight: 12,
        ),
        closeTo(247.5, 1e-9),
      );
    });
  });

  group('glyphTopBelowValue', () {
    const scale = CycleChartScale(min: 36, max: 38, plotHeight: 260);

    test('a 0.2 K drop below a 36.5 °C point starts the glyph at 215', () {
      expect(
        glyphTopBelowValue(
          scale: scale,
          value: 36.5,
          offsetK: 0.2,
          glyphHeight: 12,
        ),
        closeTo(215, 1e-9),
      );
    });
  });

  group('centeredGlyphTopForValue', () {
    const scale = CycleChartScale(min: 36, max: 38, plotHeight: 260);

    test(
      'a label at the scale max overhangs the plot top by half its height',
      () {
        expect(
          centeredGlyphTopForValue(scale: scale, value: 38, glyphHeight: 12),
          -6,
        );
      },
    );

    test(
      'a label at the scale min sits half its height inside the plot bottom',
      () {
        expect(
          centeredGlyphTopForValue(scale: scale, value: 36, glyphHeight: 12),
          254,
        );
      },
    );
  });

  group('centeredGlyphLeft', () {
    // Day 3 starts at 63 px; the 12 px glyph adds (21 − 12) / 2 = 4.5.
    test('day 3 in 21 px columns centers a 12 px glyph at 67.5', () {
      expect(
        centeredGlyphLeft(dayIndex: 3, columnWidth: 21, glyphWidth: 12),
        67.5,
      );
    });

    test('a glyph as wide as the column starts at the column edge', () {
      expect(
        centeredGlyphLeft(dayIndex: 3, columnWidth: 21, glyphWidth: 21),
        63,
      );
    });
  });

  group('fractionGlyphLeft', () {
    test('the 1/6 start slot of day 3 sits left of the column center', () {
      expect(
        fractionGlyphLeft(
          dayIndex: 3,
          columnWidth: 21,
          columnFraction: 1 / 6,
          glyphWidth: 14,
        ),
        closeTo(59.5, 1e-9),
      );
    });

    test(
      'the 1/2 middle slot is the column center shifted by half the glyph',
      () {
        expect(
          fractionGlyphLeft(
            dayIndex: 3,
            columnWidth: 21,
            columnFraction: 1 / 2,
            glyphWidth: 14,
          ),
          closeTo(66.5, 1e-9),
        );
      },
    );

    test('the 5/6 end slot of day 3 sits right of the column center', () {
      expect(
        fractionGlyphLeft(
          dayIndex: 3,
          columnWidth: 21,
          columnFraction: 5 / 6,
          glyphWidth: 14,
        ),
        closeTo(73.5, 1e-9),
      );
    });
  });
}
