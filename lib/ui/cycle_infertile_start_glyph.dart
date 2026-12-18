// The cycle chart's „Unfruchtbare Zeit am Zyklusanfang“ glyph overlay: the
// horizontal span on the shared annotation lane from the cycle's first cell
// left border to the limit day's right border, the vertical end tick between
// the sex-row and mucus-peak-row centers around that lane, plus the localized
// day-count label on the mucus-peak row at day 1. Part of the cycle.dart
// library.

part of 'cycle.dart';

typedef _InfertileStartChartInput = ({
  List<InfertileStartEntry> entries,
  int? shortestCycleLengthOutsideApp,
  int evaluatedCyclesOutsideApp,
  int? earliestFirstHigherCycleDayOutsideApp,
  DateTime today,
});

final _infertileStartGlyphCache =
    Expando<({Object key, List<InfertileStartGlyph> glyphs})>(
      'infertileStartGlyphs',
    );

extension _InfertileStartGlyphLayer on _CycleChartState {
  Widget _infertileLayer(_ChartDays days, CycleChartScale scale, Color color) {
    final cacheKey = (
      widget.evaluations,
      widget.infertileStart.entries,
      widget.observedCyclesOutsideApp,
      widget.infertileStart.shortestCycleLengthOutsideApp,
      widget.infertileStart.evaluatedCyclesOutsideApp,
      widget.infertileStart.earliestFirstHigherCycleDayOutsideApp,
      DateOnly.normalize(widget.infertileStart.today),
    );
    final cached = _infertileStartGlyphCache[this];
    final List<InfertileStartGlyph> glyphs;
    if (cached != null && cached.key == cacheKey) {
      glyphs = cached.glyphs;
    } else {
      glyphs = buildInfertileStartGlyphs(
        evaluations: widget.evaluations,
        entries: widget.infertileStart.entries,
        today: widget.infertileStart.today,
        observedCyclesOutsideApp: widget.observedCyclesOutsideApp,
        shortestCycleLengthOutsideApp:
            widget.infertileStart.shortestCycleLengthOutsideApp,
        evaluatedCyclesOutsideApp:
            widget.infertileStart.evaluatedCyclesOutsideApp,
        earliestFirstHigherCycleDayOutsideApp:
            widget.infertileStart.earliestFirstHigherCycleDayOutsideApp,
      );
      _infertileStartGlyphCache[this] = (key: cacheKey, glyphs: glyphs);
    }
    final peakIndexes = chartMarkRowVisible(peakDotCenterOffsetK, widget.range)
        ? {
            for (final mark in widget.marks)
              if (mark.type == CycleMarkTypes.mucusPeakDay)
                if (DateOnly.daysBetween(mark.date, days.firstDay)
                    case final index when index >= 0 && index < days.dayCount)
                  index,
          }
        : const <int>{};
    return _InfertileStartGlyphOverlay(
      glyphs: glyphs,
      days: days,
      cellWidth: _columnWidth!,
      scale: scale,
      color: color,
      windowEnd: _windowEnd,
      peakIndexes: peakIndexes,
    );
  }
}

extension _InfertileStartChartEquality on _CycleChart {
  bool sameInfertileStart(_CycleChart other) =>
      identical(other.infertileStart.entries, infertileStart.entries) &&
      other.infertileStart.shortestCycleLengthOutsideApp ==
          infertileStart.shortestCycleLengthOutsideApp &&
      other.infertileStart.evaluatedCyclesOutsideApp ==
          infertileStart.evaluatedCyclesOutsideApp &&
      other.infertileStart.earliestFirstHigherCycleDayOutsideApp ==
          infertileStart.earliestFirstHigherCycleDayOutsideApp &&
      DateOnly.sameDay(other.infertileStart.today, infertileStart.today);
}

const double _infertileStartGlyphBarWidth = 2;
const double _infertileStartLabelHeight = 10;

final class _InfertileStartGlyphOverlay extends StatelessWidget {
  const _InfertileStartGlyphOverlay({
    required this.glyphs,
    required this.days,
    required this.cellWidth,
    required this.scale,
    required this.color,
    required this.windowEnd,
    required this.peakIndexes,
  });

  final List<InfertileStartGlyph> glyphs;
  final _ChartDays days;
  final double cellWidth;
  final CycleChartScale scale;
  final Color color;
  final int windowEnd;
  final Set<int> peakIndexes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final laneCenter = scale.pixelFor(scale.max - suzArrowTopInsetDegrees);
    final lineTop = laneCenter - _infertileStartGlyphBarWidth / 2;
    final tickTop = scale.pixelFor(scale.max - sexRowCenterOffsetK);
    final tickBottom = scale.pixelFor(scale.max - peakDotCenterOffsetK);
    final tickHeight = tickBottom - tickTop;
    final labelTop = ordinalBadgeTop(
      scale: scale,
      rowCenterOffsetK: peakDotCenterOffsetK,
      badgeHeight: _infertileStartLabelHeight,
    );
    final firstDay = days.firstDay;
    final dayCount = days.dayCount;
    final children = <Widget>[];
    for (final glyph in glyphs) {
      final startIndex = DateOnly.daysBetween(glyph.cycleStart, firstDay);
      if (startIndex < 0 || startIndex >= dayCount) continue;
      final iso = formatIsoDate(glyph.cycleStart);
      final startBoundary = startIndex * cellWidth;
      if (glyph.hasLine) {
        final endIndex = DateOnly.daysBetween(
          glyph.lineEndDay!,
          firstDay,
        ).clamp(0, dayCount - 1);
        final endBoundary = (endIndex + 1) * cellWidth;
        final span = endBoundary - startBoundary;
        children.add(
          Positioned(
            left: span < _infertileStartGlyphBarWidth
                ? startBoundary - _infertileStartGlyphBarWidth / 2
                : startBoundary,
            top: lineTop,
            width: span < _infertileStartGlyphBarWidth
                ? _infertileStartGlyphBarWidth
                : span,
            height: _infertileStartGlyphBarWidth,
            child: ColoredBox(
              key: ValueKey('infertileStartLine-$iso'),
              color: color,
            ),
          ),
        );
        if (glyph.hasVerticalTick) {
          final plotWidth = dayCount * cellWidth;
          final tickLeft = math.min(
            endBoundary - _infertileStartGlyphBarWidth / 2,
            plotWidth - _infertileStartGlyphBarWidth,
          );
          children.add(
            Positioned(
              left: tickLeft,
              top: tickTop,
              width: _infertileStartGlyphBarWidth,
              height: tickHeight,
              child: ColoredBox(
                key: ValueKey('infertileStartTick-$iso'),
                color: color,
              ),
            ),
          );
        }
      }
      final warningText = switch ((
        glyph.clampedToCycleEnd,
        glyph.exceedsRuleBound,
      )) {
        (true, true) => l10n.cycleInfertileStartWarningClampedAndOverBound,
        (true, false) => l10n.cycleInfertileStartWarningClamped,
        (false, true) => l10n.cycleInfertileStartWarningOverBound,
        (false, false) => null,
      };
      final span = ordinalBadgeSpan(
        boundaryIndex: startIndex,
        // Glyphs can sit beyond the built window; keep their clamp positive.
        windowEnd: math.max(windowEnd, startIndex),
        dayCount: dayCount,
        columnWidth: cellWidth,
        columnInset: _cycleBoundaryColumnInset,
        isBoundary: days.isCycleBoundary,
      );
      final labelLeft = peakIndexes.contains(startIndex)
          ? math.max(
              span.left,
              startBoundary +
                  cellWidth / 2 +
                  (_peakDotSize + 2 * chartMarkHaloStrokeWidth) / 2,
            )
          : span.left;
      final labelMaxWidth = math.max(
        0.0,
        span.left + span.maxWidth - labelLeft,
      );
      children.add(
        Positioned(
          left: labelLeft,
          top: labelTop,
          height: _infertileStartLabelHeight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: labelMaxWidth),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _cycleAnnotationTextPadding,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.settingsInfertileStartDays(glyph.labelDays),
                      key: ValueKey('infertileStartLabel-$iso'),
                      style: _cycleAnnotationTextStyle(
                        color: warningText != null ? scheme.error : color,
                      ),
                    ),
                    if (warningText != null)
                      Semantics(
                        label: warningText,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: Icon(
                            Icons.warning_amber_rounded,
                            key: ValueKey('infertileStartWarning-$iso'),
                            size: 10,
                            color: scheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Stack(children: children);
  }
}
