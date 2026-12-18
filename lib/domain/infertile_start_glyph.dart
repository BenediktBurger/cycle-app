// Pure geometry/state for the „Unfruchtbare Zeit am Zyklusanfang“ chart glyph:
// day-based endpoints, clamping, live rule warning. No Flutter/db imports.

import 'date_only.dart';
import 'evaluation.dart';
import 'infertile_start.dart';
import 'infertile_start_rule.dart';

/// One governed mark-opened cycle's glyph state. Dates are normalized
/// calendar days; [lineEndColumn] is the 0-based day column from day 1.
final class InfertileStartGlyph {
  const InfertileStartGlyph({
    required this.cycleStart,
    required this.labelDays,
    required this.hasLine,
    required this.lineEndDay,
    required this.limitDay,
    required this.hasVerticalTick,
    required this.clampedToCycleEnd,
    required this.exceedsRuleBound,
  });

  final DateTime cycleStart;

  /// The user's limit value shown in the label, not the remaining days.
  final int labelDays;

  final bool hasLine;

  /// Drawn horizontal end (and tick column when [hasVerticalTick]); null for
  /// the zero-day label-only state.
  final DateTime? lineEndDay;

  /// Nominal limit day `cycleStart + days - 1`, null when [labelDays] is 0.
  final DateTime? limitDay;

  final bool hasVerticalTick;

  /// True when a completed cycle's limit crossed its span end and the drawn
  /// endpoint/tick was clamped to the cycle's last column.
  final bool clampedToCycleEnd;

  /// True when the live strict-prefix rule bound is exceeded.
  final bool exceedsRuleBound;

  bool get hasWarning => clampedToCycleEnd || exceedsRuleBound;

  DateTime? get lineStartDay => hasLine ? cycleStart : null;

  int? get lineEndColumn =>
      hasLine ? DateOnly.daysBetween(lineEndDay!, cycleStart) : null;

  /// The 0-based column boundary at the right edge of [lineEndColumn]: the
  /// vertical line and horizontal span end between day N and day N+1.
  int? get lineEndBoundaryColumn {
    final column = lineEndColumn;
    return column == null ? null : column + 1;
  }

  /// True when the drawn end is the nominal limit day itself (not a trailing
  /// today cut-off and not a cycle-end clamp).
  bool get reached =>
      hasLine && limitDay != null && DateOnly.sameDay(lineEndDay!, limitDay!);
}

/// The last infertile day for a cycle with [days]: null for zero days,
/// otherwise the nominal limit day clamped to the cycle's last calendar day.
/// The vertical limit line sits on this day's column right border.
DateTime? clampedInfertileStartLimitDay({
  required DateTime cycleStart,
  required DateTime cycleEnd,
  required int days,
}) {
  if (days <= 0) return null;
  final limitDay = DateOnly.addDays(cycleStart, days - 1);
  final end = DateOnly.normalize(cycleEnd);
  return limitDay.isAfter(end) ? end : limitDay;
}

List<InfertileStartGlyph> buildInfertileStartGlyphs({
  required List<CycleEvaluation> evaluations,
  required List<InfertileStartEntry> entries,
  required DateTime today,
  int observedCyclesOutsideApp = 0,
  int? shortestCycleLengthOutsideApp,
  int evaluatedCyclesOutsideApp = 0,
  int? earliestFirstHigherCycleDayOutsideApp,
}) {
  final todayDay = DateOnly.normalize(today);
  DateTime? trailingStart;
  for (final evaluation in evaluations) {
    final cycle = evaluation.cycle;
    if (!cycle.startsAtMark) continue;
    final start = DateOnly.normalize(cycle.startDate);
    if (start.isAfter(todayDay)) continue;
    if (trailingStart == null || start.isAfter(trailingStart)) {
      trailingStart = start;
    }
  }
  if (trailingStart == null) return const [];

  final glyphs = <InfertileStartGlyph>[];
  for (final evaluation in evaluations) {
    final cycle = evaluation.cycle;
    if (!cycle.startsAtMark) continue;
    final cycleStart = DateOnly.normalize(cycle.startDate);
    if (cycleStart.isAfter(todayDay)) continue;

    final entry = effectiveInfertileStartEntry(entries, cycleStart);
    if (entry == null) continue;

    final rule = evaluateInfertileStartRule(
      evaluations: evaluations,
      governedCycleStart: cycleStart,
      observedCyclesOutsideApp: observedCyclesOutsideApp,
      shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
      evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
      earliestFirstHigherCycleDayOutsideApp:
          earliestFirstHigherCycleDayOutsideApp,
    );
    final exceedsRuleBound = rule.warnsForDays(entry.days);

    if (entry.days == 0) {
      glyphs.add(
        InfertileStartGlyph(
          cycleStart: cycleStart,
          labelDays: 0,
          hasLine: false,
          lineEndDay: null,
          limitDay: null,
          hasVerticalTick: false,
          clampedToCycleEnd: false,
          exceedsRuleBound: exceedsRuleBound,
        ),
      );
      continue;
    }

    final limitDay = DateOnly.addDays(cycleStart, entry.days - 1);
    final spanEnd = DateOnly.normalize(cycle.endDate);
    final isTrailing = DateOnly.sameDay(cycleStart, trailingStart);
    final visibleEnd = isTrailing && spanEnd.isAfter(todayDay)
        ? todayDay
        : spanEnd;

    final DateTime lineEnd;
    final bool hasVerticalTick;
    var clampedToCycleEnd = false;
    if (isTrailing) {
      final reachedLimit = !limitDay.isAfter(visibleEnd);
      lineEnd = reachedLimit ? limitDay : visibleEnd;
      hasVerticalTick = reachedLimit;
    } else {
      final clampedEnd = clampedInfertileStartLimitDay(
        cycleStart: cycleStart,
        cycleEnd: spanEnd,
        days: entry.days,
      )!;
      lineEnd = clampedEnd;
      clampedToCycleEnd = !DateOnly.sameDay(clampedEnd, limitDay);
      hasVerticalTick = true;
    }

    glyphs.add(
      InfertileStartGlyph(
        cycleStart: cycleStart,
        labelDays: entry.days,
        hasLine: true,
        lineEndDay: lineEnd,
        limitDay: limitDay,
        hasVerticalTick: hasVerticalTick,
        clampedToCycleEnd: clampedToCycleEnd,
        exceedsRuleBound: exceedsRuleBound,
      ),
    );
  }
  return glyphs;
}
