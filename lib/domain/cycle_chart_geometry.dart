// Pure geometry for the cycle chart: scale, day columns/window, and placement.
import 'dart:math' as math;

typedef ChartDayColumns = ({double columnWidth, double contentWidth});

typedef ChartDayWindow = ({int start, int end});

typedef WeekendBandSpan = ({double x1, double x2});

typedef OrdinalBadgeSpan = ({double left, double maxWidth});

/// The temperature scale's linear value→pixel map over the plot height — the
/// same mapping fl_chart's painter applies.
final class CycleChartScale {
  const CycleChartScale({
    required this.min,
    required this.max,
    required this.plotHeight,
  });

  /// The chart's lower y bound in °C (the settings range's min).
  final double min;

  /// The chart's upper y bound in °C (the settings range's max).
  final double max;

  final double plotHeight;

  /// The pixel y (from the plot's TOP edge) of a temperature value.
  double pixelFor(double value) => (max - value) / (max - min) * plotHeight;

  /// Every half degree across the domain; the settings step granularity keeps
  /// both bounds half-degree-aligned.
  List<double> get ticks => [
    for (var k = 0; k <= ((max - min) * 2).round(); k++) min + k * 0.5,
  ];
}

/// The plot height for a y span: 260 px base, 80 px per degree beyond a
/// comfortable 3 K span, capped at 400 px.
double chartHeightFor({required double min, required double max}) {
  const baseHeight = 260.0;
  const heightCap = 400.0;
  const comfortableYSpan = 3.0;
  return (baseHeight + math.max(0.0, max - min - comfortableYSpan) * 80.0)
      .clamp(baseHeight, heightCap);
}

/// The day-column width and content width for the scroll viewport: a range
/// that does not fit at [minColumnWidth] keeps that width and scrolls.
ChartDayColumns chartDayColumns({
  required int dayCount,
  required double scrollViewport,
  required double minColumnWidth,
}) {
  final overflow = dayCount * minColumnWidth > scrollViewport;
  final columnWidth = overflow ? minColumnWidth : scrollViewport / dayCount;
  // The fitting case keeps the viewport as content width: recomputing
  // dayCount * columnWidth could introduce floating-point slack.
  return (
    columnWidth: columnWidth,
    contentWidth: overflow ? dayCount * columnWidth : scrollViewport,
  );
}

/// The leftmost day with any pixel on screen; day cell i spans
/// [i * columnWidth, (i + 1) * columnWidth).
int firstVisibleDay({
  required double scrollOffset,
  required double columnWidth,
  required int dayCount,
}) => (scrollOffset / columnWidth).floor().clamp(0, dayCount - 1);

/// The window margin in whole day columns: one extra screen-width, rounded up.
int windowMarginDays({
  required double viewportWidth,
  required double columnWidth,
}) => columnWidth <= 0 ? 0 : (viewportWidth / columnWidth).ceil();

/// The day window to build at the current scroll offset: the parked window
/// while it still covers the visible range plus one seam column each side;
/// otherwise a fresh park with [windowMarginDays] of margin each side.
ChartDayWindow chartDayWindow({
  required int dayCount,
  required double viewportWidth,
  required double columnWidth,
  required double scrollOffset,
  required int parkedStart,
  required int parkedEnd,
}) {
  final firstVisible = firstVisibleDay(
    scrollOffset: scrollOffset,
    columnWidth: columnWidth,
    dayCount: dayCount,
  );
  // The last column with any pixel on screen: the largest i with
  // i < (offset + viewport) / columnWidth — the ceil's minus one.
  final lastVisible =
      (((scrollOffset + viewportWidth) / columnWidth).ceil() - 1).clamp(
        firstVisible,
        dayCount - 1,
      );
  final clampedParkedStart = math.min(parkedStart, dayCount - 1);
  final clampedParkedEnd = math.min(parkedEnd, dayCount - 1);
  final leftNeeded = math.max(0, firstVisible - 1);
  final rightNeeded = math.min(dayCount - 1, lastVisible + 1);
  if (clampedParkedStart < clampedParkedEnd &&
      leftNeeded >= clampedParkedStart &&
      rightNeeded <= clampedParkedEnd) {
    return (start: clampedParkedStart, end: clampedParkedEnd);
  }
  final margin = windowMarginDays(
    viewportWidth: viewportWidth,
    columnWidth: columnWidth,
  );
  return (
    start: math.max(0, firstVisible - 1 - margin),
    end: math.min(dayCount - 1, lastVisible + 1 + margin),
  );
}

/// The day index nearest a tap at [localX] in the plot: the half-column
/// shift puts each column's center at an integer day index.
int dayIndexAtPlotX({
  required double localX,
  required double plotWidth,
  required int dayCount,
}) {
  final t = (localX / plotWidth).clamp(0.0, 1.0);
  final d = -0.5 + t * dayCount;
  return d.round().clamp(0, dayCount - 1);
}

/// The scroll offset that centers a day's column in the viewport, bounded by
/// the scrollable extent.
double scrollOffsetCenteringDay({
  required int dayIndex,
  required double columnWidth,
  required double viewportWidth,
  required double maxScrollExtent,
}) => ((dayIndex + 0.5) * columnWidth - viewportWidth / 2).clamp(
  0.0,
  maxScrollExtent,
);

/// A day's half-column-spread band, clamped to the chart's x domain.
WeekendBandSpan weekendBandSpan({
  required int dayIndex,
  required int dayCount,
}) {
  final lastX = (dayCount - 0.5).toDouble();
  final x1 = (dayIndex - 0.5).clamp(-0.5, lastX).toDouble();
  final x2 = (dayIndex + 0.5).clamp(-0.5, lastX).toDouble();
  return (x1: x1, x2: x2);
}

/// The ordinal chip's (or row label's) top edge: centered on the glyph row
/// whose center sits [rowCenterOffsetK] °C below the scale max, clamped
/// inside the plot.
double ordinalBadgeTop({
  required CycleChartScale scale,
  required double rowCenterOffsetK,
  required double badgeHeight,
}) => (scale.pixelFor(scale.max - rowCenterOffsetK) - badgeHeight / 2).clamp(
  0.0,
  scale.plotHeight - badgeHeight,
);

/// The next day index at or after [index] + 1 whose day is a cycle boundary;
/// [dayCount] when none follows.
int nextCycleBoundaryIndex({
  required int index,
  required int dayCount,
  required bool Function(int) isBoundary,
}) {
  for (var j = index + 1; j < dayCount; j++) {
    if (isBoundary(j)) return j;
  }
  return dayCount;
}

/// The ordinal chip's (or beginning-of-cycle label's) left edge and maximum
/// width: pinned at the boundary column's start plus [columnInset], spanning
/// up to the next boundary or the window's end, whichever comes first.
OrdinalBadgeSpan ordinalBadgeSpan({
  required int boundaryIndex,
  required int windowEnd,
  required int dayCount,
  required double columnWidth,
  required double columnInset,
  required bool Function(int) isBoundary,
}) {
  final nextBoundary = nextCycleBoundaryIndex(
    index: boundaryIndex,
    dayCount: dayCount,
    isBoundary: isBoundary,
  );
  final rightIndex = math.min(nextBoundary, windowEnd + 1);
  return (
    left: boundaryIndex * columnWidth + columnInset,
    maxWidth: (rightIndex - boundaryIndex) * columnWidth - 2 * columnInset,
  );
}

/// The glyph slot's top edge for a row whose CENTER sits [centerOffsetK] °C
/// below the scale max.
double topAnchoredGlyphTop({
  required CycleChartScale scale,
  required double centerOffsetK,
  required double glyphHeight,
}) => scale.pixelFor(scale.max - centerOffsetK) - glyphHeight / 2;

/// The glyph slot's top edge for a row whose CENTER sits [centerOffsetK] °C
/// above the scale min.
double bottomAnchoredGlyphTop({
  required CycleChartScale scale,
  required double centerOffsetK,
  required double glyphHeight,
}) => scale.pixelFor(scale.min + centerOffsetK) - glyphHeight / 2;

/// The glyph slot's top edge when its center sits [offsetK] °C below a
/// plotted [value]'s pixel.
double glyphTopBelowValue({
  required CycleChartScale scale,
  required double value,
  required double offsetK,
  required double glyphHeight,
}) => scale.pixelFor(value - offsetK) - glyphHeight / 2;

double centeredGlyphTopForValue({
  required CycleChartScale scale,
  required double value,
  required double glyphHeight,
}) => scale.pixelFor(value) - glyphHeight / 2;

double centeredGlyphLeft({
  required int dayIndex,
  required double columnWidth,
  required double glyphWidth,
}) => dayIndex * columnWidth + (columnWidth - glyphWidth) / 2;

double fractionGlyphLeft({
  required int dayIndex,
  required double columnWidth,
  required double columnFraction,
  required double glyphWidth,
}) => dayIndex * columnWidth + columnFraction * columnWidth - glyphWidth / 2;
