// The cycle chart's „Unfruchtbare Zeit am Zyklusanfang“ glyph overlay: the
// horizontal span on the shared annotation lane and vertical end tick from
// the plot top down to that lane, plus the localized day-count label on the
// mucus-peak row at day 1. Part of the cycle.dart library.

part of 'cycle.dart';

typedef _InfertileStartChartInput = ({
  List<InfertileStartEntry> entries,
  int? shortestCycleLengthOutsideApp,
  int evaluatedCyclesOutsideApp,
  int? earliestFirstHigherCycleDayOutsideApp,
  DateTime today,
});

extension _InfertileStartGlyphLayer on _CycleChartState {
  Widget _infertileLayer(_ChartDays days, CycleChartScale scale, Color color) {
    return _InfertileStartGlyphOverlay(
      glyphs: buildInfertileStartGlyphs(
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
      ),
      days: days,
      cellWidth: _columnWidth!,
      scale: scale,
      color: color,
      windowEnd: _windowEnd,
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
  });

  final List<InfertileStartGlyph> glyphs;
  final _ChartDays days;
  final double cellWidth;
  final CycleChartScale scale;
  final Color color;
  final int windowEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final laneCenter = scale.pixelFor(scale.max - suzArrowTopInsetDegrees);
    final lineTop = laneCenter - _infertileStartGlyphBarWidth / 2;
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
      final startCenter = (startIndex + 0.5) * cellWidth;
      if (glyph.hasLine) {
        final endIndex = DateOnly.daysBetween(
          glyph.lineEndDay!,
          firstDay,
        ).clamp(0, dayCount - 1);
        final endCenter = (endIndex + 0.5) * cellWidth;
        final span = endCenter - startCenter;
        children.add(
          Positioned(
            left: span < _infertileStartGlyphBarWidth
                ? startCenter - _infertileStartGlyphBarWidth / 2
                : startCenter,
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
          children.add(
            Positioned(
              left: endCenter - _infertileStartGlyphBarWidth / 2,
              top: 0,
              width: _infertileStartGlyphBarWidth,
              height: laneCenter,
              child: ColoredBox(
                key: ValueKey('infertileStartTick-$iso'),
                color: color,
              ),
            ),
          );
        }
      }
      final warningText = glyph.clampedToCycleEnd
          ? l10n.cycleInfertileStartWarningClamped
          : glyph.exceedsRuleBound
          ? l10n.cycleInfertileStartWarningOverBound
          : null;
      final span = ordinalBadgeSpan(
        boundaryIndex: startIndex,
        // Glyphs can sit beyond the built window; keep their clamp positive.
        windowEnd: math.max(windowEnd, startIndex),
        dayCount: dayCount,
        columnWidth: cellWidth,
        columnInset: _cycleBoundaryColumnInset,
        isBoundary: days.isCycleBoundary,
      );
      children.add(
        Positioned(
          left: span.left,
          top: labelTop,
          height: _infertileStartLabelHeight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: span.maxWidth),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.settingsInfertileStartDays(glyph.labelDays),
                    key: ValueKey('infertileStartLabel-$iso'),
                    style: TextStyle(
                      fontSize: 9,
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
      );
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Stack(children: children);
  }
}
