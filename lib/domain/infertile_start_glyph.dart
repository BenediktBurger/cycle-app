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

/// Shared limit-line geometry for the chart glyph and the PDF limit line.
final class InfertileStartLimitGeometry {
  const InfertileStartLimitGeometry({
    required this.limitDay,
    required this.lineEndDay,
    required this.hasVerticalTick,
    required this.clampedToCycleEnd,
  });

  final DateTime limitDay;
  final DateTime lineEndDay;
  final bool hasVerticalTick;
  final bool clampedToCycleEnd;
}

InfertileStartLimitGeometry resolveInfertileStartLimitGeometry({
  required DateTime cycleStart,
  required DateTime cycleEnd,
  required int days,
  required bool isTrailing,
  required DateTime today,
}) {
  assert(days > 0);
  final limitDay = infertileStartLimitDay(cycleStart, days);
  final spanEnd = DateOnly.normalize(cycleEnd);
  final todayDay = DateOnly.normalize(today);
  if (isTrailing) {
    final visibleEnd = spanEnd.isAfter(todayDay) ? todayDay : spanEnd;
    final reached = !limitDay.isAfter(visibleEnd);
    return InfertileStartLimitGeometry(
      limitDay: limitDay,
      lineEndDay: reached ? limitDay : visibleEnd,
      hasVerticalTick: reached,
      clampedToCycleEnd: false,
    );
  }
  final clampedEnd = limitDay.isAfter(spanEnd) ? spanEnd : limitDay;
  return InfertileStartLimitGeometry(
    limitDay: limitDay,
    lineEndDay: clampedEnd,
    hasVerticalTick: true,
    clampedToCycleEnd: !DateOnly.sameDay(clampedEnd, limitDay),
  );
}

/// The latest mark-opened cycle start at or before [today] across the whole
/// evaluation list; future marks do not displace the running cycle's cut-off.
DateTime? latestMarkOpenedCycleStart(
  List<CycleEvaluation> evaluations, {
  required DateTime today,
}) {
  final todayDay = DateOnly.normalize(today);
  DateTime? latest;
  for (final evaluation in evaluations) {
    final cycle = evaluation.cycle;
    if (!cycle.startsAtMark) continue;
    final start = DateOnly.normalize(cycle.startDate);
    if (start.isAfter(todayDay)) continue;
    if (latest == null || start.isAfter(latest)) latest = start;
  }
  return latest;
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
  final trailingStart = latestMarkOpenedCycleStart(
    evaluations,
    today: todayDay,
  );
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

    final geometry = resolveInfertileStartLimitGeometry(
      cycleStart: cycleStart,
      cycleEnd: cycle.endDate,
      days: entry.days,
      isTrailing: DateOnly.sameDay(cycleStart, trailingStart),
      today: todayDay,
    );

    glyphs.add(
      InfertileStartGlyph(
        cycleStart: cycleStart,
        labelDays: entry.days,
        hasLine: true,
        lineEndDay: geometry.lineEndDay,
        limitDay: geometry.limitDay,
        hasVerticalTick: geometry.hasVerticalTick,
        clampedToCycleEnd: geometry.clampedToCycleEnd,
        exceedsRuleBound: exceedsRuleBound,
      ),
    );
  }
  return glyphs;
}
