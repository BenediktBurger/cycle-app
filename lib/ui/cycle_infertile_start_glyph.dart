// The cycle chart's „Unfruchtbare Zeit am Zyklusanfang“ glyph overlay: the
// horizontal span and vertical end tick in the top annotation band plus the
// localized day-count label at day 1. Part of the cycle.dart library.

part of 'cycle.dart';

typedef _InfertileStartChartInput = ({
  List<InfertileStartEntry> entries,
  CycleMemoryBasis memoryBasis,
  int? shortestCycleLengthOutsideApp,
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
        memoryBasis: widget.infertileStart.memoryBasis,
      ),
      days: days,
      cellWidth: _columnWidth!,
      scale: scale,
      color: color,
    );
  }
}

extension _InfertileStartChartEquality on _CycleChart {
  bool sameInfertileStart(_CycleChart other) =>
      identical(other.infertileStart.entries, infertileStart.entries) &&
      other.infertileStart.memoryBasis == infertileStart.memoryBasis &&
      other.infertileStart.shortestCycleLengthOutsideApp ==
          infertileStart.shortestCycleLengthOutsideApp &&
      DateOnly.sameDay(other.infertileStart.today, infertileStart.today);
}

const double _infertileStartGlyphBarWidth = 2;

final class _InfertileStartGlyphOverlay extends StatelessWidget {
  const _InfertileStartGlyphOverlay({
    required this.glyphs,
    required this.days,
    required this.cellWidth,
    required this.scale,
    required this.color,
  });

  final List<InfertileStartGlyph> glyphs;
  final _ChartDays days;
  final double cellWidth;
  final CycleChartScale scale;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final bandHeight = scale.pixelFor(scale.max - suzBarHangSpanDegrees);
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
            top: 0,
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
              height: bandHeight,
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
      final nextBoundary = nextCycleBoundaryIndex(
        index: startIndex,
        dayCount: dayCount,
        isBoundary: days.isCycleBoundary,
      );
      children.add(
        Positioned(
          left: startIndex * cellWidth,
          top: _infertileStartGlyphBarWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: (nextBoundary - startIndex) * cellWidth,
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
