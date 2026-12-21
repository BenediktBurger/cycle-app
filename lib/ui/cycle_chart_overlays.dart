// The cycle chart's in-plot overlay widgets: the "Zyklus N" ordinal
// chips and the observation glyph rows (sex glyphs X / O, mucus letters,
// peak dot, Mittelschmerz M, evaluation day numbers, method thermometer).
// Part of the cycle.dart library.

part of 'cycle.dart';

/// Shared annotation styling for the in-plot "Zyklus N" chips and the
/// beginning-of-cycle day label. Both outer slots pin at the boundary
/// column start plus [_cycleBoundaryColumnInset]; the inner horizontal
/// padding moves both painted texts 2 px further in. The chip is free to
/// shrink to its label; its cycle's column span is only the FittedBox's
/// max width.
const double _cycleBoundaryColumnInset = 2;
const double _cycleAnnotationTextPadding = 2;
const double _cycleAnnotationFontSize = 9;

/// Explicit line height keeps the label's tight row from scaling its text
/// below the chip's rendered size.
const double _cycleAnnotationLineHeight = 1.0;
const double _cycleBadgeHeight = 14;

TextStyle _cycleAnnotationTextStyle({required Color color}) => TextStyle(
  fontSize: _cycleAnnotationFontSize,
  height: _cycleAnnotationLineHeight,
  color: color,
);

final class _CycleOrdinalBadges extends StatelessWidget {
  const _CycleOrdinalBadges({
    required this.days,
    required this.cellWidth,
    required this.windowStart,
    required this.windowEnd,
    required this.rowTop,
  });

  final _ChartDays days;
  final double cellWidth;
  final int windowStart;
  final int windowEnd;
  final double rowTop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final chips = <Widget>[];
    for (var i = windowStart; i <= windowEnd; i++) {
      if (!days.isCycleBoundary(i)) continue;
      final span = ordinalBadgeSpan(
        boundaryIndex: i,
        windowEnd: windowEnd,
        dayCount: days.dayCount,
        columnWidth: cellWidth,
        columnInset: _cycleBoundaryColumnInset,
        isBoundary: days.isCycleBoundary,
      );
      chips.add(
        Positioned(
          left: span.left,
          top: rowTop,
          height: _cycleBadgeHeight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: span.maxWidth),
            child: Container(
              key: ValueKey('cycleOrdinalChip-$i'),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(4),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: _cycleAnnotationTextPadding,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.cycleOrdinal(days.cycleOrdinalByStart[days.dayAt(i)]!),
                  key: ValueKey('cycleOrdinal-$i'),
                  style: _cycleAnnotationTextStyle(color: scheme.primary),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Stack(children: chips);
  }
}

// --- in-plot observation glyphs (sex X, mucus letters, peak dot, M, day
// --- numbers) -------------------------------------------------------------

const double _peakDotSize = 8;

/// The observation glyphs rendered INSIDE the temperature plot — sex X
/// marks, mucus sign letters, the mucus peak dot, the Mittelschmerz M and
/// the evaluation day numbers — fed by [chartDayMarks] on the row pitches
/// chart_marks.dart defines. Sits below the tap overlay in the chart
/// Stack: the glyphs never intercept gestures.
///
/// Every ink text carries a surface-colored stroke pass behind it
/// (`inPlotHalo*` keys, chartMarkHaloStrokeWidth wide) so a glyph over a
/// temperature dot stays readable — no avoidance logic, the modest
/// overprint of ink on ink is accepted.
final class _InPlotGlyphRows extends StatelessWidget {
  const _InPlotGlyphRows({
    required this.days,
    required this.cellWidth,
    required this.windowStart,
    required this.windowEnd,
    required this.peakIndexes,
    required this.numbersByIndex,
    required this.range,
    required this.scale,
  });

  final _ChartDays days;
  final double cellWidth;
  final int windowStart;
  final int windowEnd;

  /// Day indexes carrying the mucus-peak mark (the evaluation overlay's).
  final Set<int> peakIndexes;

  /// The evaluation day numbers (day index → number, already computed by
  /// the overlay builder); glyphs render only where the plotted window's
  /// day exists in the map.
  final Map<int, int> numbersByIndex;

  final TemperatureRange range;
  final CycleChartScale scale;

  static const double _glyphHeight = 12;

  static const double _methodIconSize = 12;

  static const double _methodHaloIconSize =
      _methodIconSize + 2 * chartMarkHaloStrokeWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final surface = scheme.surface;
    final sexVisible = chartMarkRowVisible(sexRowCenterOffsetK, range);
    final peakVisible = chartMarkRowVisible(peakDotCenterOffsetK, range);
    final mucusVisible = chartMarkRowVisible(mucusRowCenterOffsetK, range);
    final mVisible = chartMarkRowVisible(mRowCenterOffsetK, range);
    final numbersVisible = dayNumbersRowVisible(range);
    final methodFallbackVisible = methodGlyphFallbackRowVisible(range);
    // The loop must run when a windowed day carries a snapshot even if
    // every row hides: the glyph may still anchor below a plotted point.
    final hasMethodDayInWindow = days.methodSnapshotDayIndexes.any(
      (index) => index >= windowStart && index <= windowEnd,
    );
    if (!sexVisible &&
        !peakVisible &&
        !mucusVisible &&
        !mVisible &&
        !numbersVisible &&
        !methodFallbackVisible &&
        !hasMethodDayInWindow) {
      return const SizedBox.shrink();
    }

    final windowMarks = chartDayMarks({
      for (final entry in days.byIndex.entries)
        if (entry.key >= windowStart && entry.key <= windowEnd)
          entry.key: entry.value,
    });
    final onSurfaceColor = scheme.onSurface.withValues(alpha: chartMarkAlpha);
    final mucusColor = scheme.tertiary.withValues(alpha: chartMarkAlpha);

    final glyphs = <Widget>[];
    for (var i = windowStart; i <= windowEnd; i++) {
      // The dot and the day number come from the overlay artifacts, so
      // they are evaluated before the record skip: a record-less day can
      // still carry either, while X / mucus / M stay record-gated.
      if (peakVisible && peakIndexes.contains(i)) {
        const haloDotSize = _peakDotSize + 2 * chartMarkHaloStrokeWidth;
        glyphs.add(
          Positioned(
            left: centeredGlyphLeft(
              dayIndex: i,
              columnWidth: cellWidth,
              glyphWidth: haloDotSize,
            ),
            top: topAnchoredGlyphTop(
              scale: scale,
              centerOffsetK: peakDotCenterOffsetK,
              glyphHeight: haloDotSize,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  key: ValueKey('inPlotHaloPeakDot-$i'),
                  width: haloDotSize,
                  height: haloDotSize,
                  decoration: BoxDecoration(
                    color: surface,
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  key: ValueKey('inPlotPeakDot-$i'),
                  width: _peakDotSize,
                  height: _peakDotSize,
                  decoration: BoxDecoration(
                    color: mucusColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      final dayNumber = numbersVisible ? numbersByIndex[i] : null;
      if (dayNumber case final number?) {
        glyphs.add(
          Positioned(
            left: i * cellWidth,
            width: cellWidth,
            // The one BOTTOM-anchored row: the value→pixel mapping applied
            // at `min + offsetK`, unlike every top-anchored row's
            // `pixelFor(max − offsetK)`.
            top: bottomAnchoredGlyphTop(
              scale: scale,
              centerOffsetK: dayNumbersRowCenterOffsetK,
              glyphHeight: _glyphHeight,
            ),
            height: _glyphHeight,
            child: Center(
              child: _haloedText(
                inkKey: 'inPlotDayNumber-$i-$number',
                haloKey: 'inPlotHaloDayNumber-$i-$number',
                text: '$number',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: scheme.primary,
                ),
                haloColor: surface,
              ),
            ),
          ),
        );
      }
      // The thermometer glyph marking a snapshot day: anchored directly
      // below the day's plotted temperature point, parked in the fixed
      // fallback slot when the column has none (no entry, an entry without
      // a temperature, an out-of-range value). Not gated by the record —
      // an untracked gap day's column may carry a snapshot too.
      if (days.methodSnapshotDayIndexes.contains(i)) {
        final temperature = days.byIndex[i]?.bbtC;
        final hasPlottedPoint =
            temperature != null && isBbtCInRange(temperature, range);
        if (hasPlottedPoint || methodFallbackVisible) {
          final top = hasPlottedPoint
              ? glyphTopBelowValue(
                  scale: scale,
                  value: temperature,
                  offsetK: methodGlyphUnderPointOffsetK,
                  glyphHeight: _glyphHeight,
                )
              : bottomAnchoredGlyphTop(
                  scale: scale,
                  centerOffsetK: methodGlyphFallbackCenterOffsetK,
                  glyphHeight: _glyphHeight,
                );
          glyphs.add(
            Positioned(
              left: i * cellWidth,
              width: cellWidth,
              top: top,
              height: _glyphHeight,
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.device_thermostat,
                      key: ValueKey('inPlotHaloMethodGlyph-$i'),
                      size: _methodHaloIconSize,
                      color: surface,
                    ),
                    Icon(
                      Icons.device_thermostat,
                      key: ValueKey('inPlotMethodGlyph-$i'),
                      size: _methodIconSize,
                      color: onSurfaceColor,
                    ),
                  ],
                ),
              ),
            ),
          );
        }
      }
      final record = windowMarks[i];
      if (record == null) continue;
      if (sexVisible) {
        for (final slot in record.sexSlots) {
          glyphs.add(
            Positioned(
              left: fractionGlyphLeft(
                dayIndex: i,
                columnWidth: cellWidth,
                columnFraction: slot.columnFraction,
                glyphWidth: sexGlyphBoxWidth,
              ),
              top: topAnchoredGlyphTop(
                scale: scale,
                centerOffsetK: sexRowCenterOffsetK,
                glyphHeight: _glyphHeight,
              ),
              child: SizedBox(
                width: sexGlyphBoxWidth,
                height: _glyphHeight,
                child: Center(
                  child: _haloedText(
                    inkKey: 'inPlotSex-$i-${slot.timing.name}',
                    haloKey: 'inPlotHaloSex-$i-${slot.timing.name}',
                    text: slot.glyph,
                    style: TextStyle(fontSize: 9, color: onSurfaceColor),
                    haloColor: surface,
                  ),
                ),
              ),
            ),
          );
        }
      }
      final mucus = mucusVisible ? record.mucus : null;
      if (mucus case final display?) {
        glyphs.add(
          Positioned(
            left: i * cellWidth,
            width: cellWidth,
            top: topAnchoredGlyphTop(
              scale: scale,
              centerOffsetK: mucusRowCenterOffsetK,
              glyphHeight: _glyphHeight,
            ),
            height: _glyphHeight,
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  MucusSymbolText(
                    key: ValueKey('inPlotHaloMucus-$i'),
                    display: display,
                    fontSize: 9,
                    color: surface,
                    strokeColor: surface,
                  ),
                  MucusSymbolText(
                    key: ValueKey('inPlotMucus-$i'),
                    display: display,
                    fontSize: 9,
                    color: mucusColor,
                  ),
                ],
              ),
            ),
          ),
        );
      }
      if (mVisible && record.mittelschmerz) {
        glyphs.add(
          Positioned(
            left: i * cellWidth,
            width: cellWidth,
            top: topAnchoredGlyphTop(
              scale: scale,
              centerOffsetK: mRowCenterOffsetK,
              glyphHeight: _glyphHeight,
            ),
            height: _glyphHeight,
            child: Center(
              child: _haloedText(
                inkKey: 'inPlotM-$i',
                haloKey: 'inPlotHaloM-$i',
                text: 'M',
                style: TextStyle(fontSize: 9, color: onSurfaceColor),
                haloColor: surface,
              ),
            ),
          ),
        );
      }
    }
    return Stack(children: glyphs);
  }

  /// One ink text over its surface-colored stroke pass, exactly centered —
  /// the stack renders/hides together with its row's visibility, so each
  /// halo follows its ink without separate avoidance logic. [maxLines] and
  /// [overflow] apply to BOTH layers, so the halo follows the clipped ink.
  static Widget _haloedText({
    required String inkKey,
    required String haloKey,
    required String text,
    required TextStyle style,
    required Color haloColor,
    int? maxLines,
    TextOverflow? overflow,
  }) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          key: ValueKey(haloKey),
          maxLines: maxLines,
          overflow: overflow,
          style: style.copyWith(
            foreground: Paint()
              ..color = haloColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = chartMarkHaloStrokeWidth,
          ),
        ),
        Text(
          text,
          key: ValueKey(inkKey),
          maxLines: maxLines,
          overflow: overflow,
          style: style,
        ),
      ],
    );
  }
}
