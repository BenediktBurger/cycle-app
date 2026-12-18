// Rule-bound suggestion for "Unfruchtbare Zeit am Zyklusanfang". Pure Dart:
// reads mark-opened evaluations strictly before the governed cycle.

import 'dart:math' as math;

import 'date_only.dart';
import 'evaluation.dart';
import 'infertile_start.dart';
import 'statistics.dart';

/// Inputs the rule decision is based on, also recorded in [RuleSnapshot].
final class InfertileStartRuleInputs {
  const InfertileStartRuleInputs({
    required this.evaluatedCycles,
    this.evaluatedCyclesOutsideApp = 0,
    required this.inAppCompletedCycles,
    required this.observedCyclesOutsideApp,
    this.shortestCycle,
    this.earliestFirstHigherDay,
  }) : assert(evaluatedCycles >= 0),
       assert(evaluatedCyclesOutsideApp >= 0),
       assert(inAppCompletedCycles >= 0),
       assert(observedCyclesOutsideApp >= 0);

  final int evaluatedCycles;
  final int evaluatedCyclesOutsideApp;
  final int inAppCompletedCycles;
  final int observedCyclesOutsideApp;
  final int? shortestCycle;
  final int? earliestFirstHigherDay;

  int get evaluatedCyclesTotal => evaluatedCycles + evaluatedCyclesOutsideApp;

  int get completedCycles => inAppCompletedCycles + observedCyclesOutsideApp;
}

final class InfertileStartRuleResult {
  const InfertileStartRuleResult({
    required this.kind,
    required this.bound,
    required this.inputs,
  });

  final InfertileStartRuleKind kind;
  final int? bound;
  final InfertileStartRuleInputs inputs;

  bool warnsForDays(int days) => bound != null && days > bound!;

  RuleSnapshot toSnapshot() => RuleSnapshot(
    kind: kind,
    bound: bound,
    evaluatedCycles: inputs.evaluatedCycles,
    evaluatedCyclesOutsideApp: inputs.evaluatedCyclesOutsideApp,
    inAppCompletedCycles: inputs.inAppCompletedCycles,
    observedCyclesOutsideApp: inputs.observedCyclesOutsideApp,
    shortestCycle: inputs.shortestCycle,
    earliestFirstHigherDay: inputs.earliestFirstHigherDay,
  );
}

InfertileStartRuleResult evaluateInfertileStartRule({
  required List<CycleEvaluation> evaluations,
  required DateTime governedCycleStart,
  int observedCyclesOutsideApp = 0,
  int? shortestCycleLengthOutsideApp,
  int evaluatedCyclesOutsideApp = 0,
  int? earliestFirstHigherCycleDayOutsideApp,
}) {
  final inputs = _computeInputs(
    evaluations: evaluations,
    governedCycleStart: governedCycleStart,
    observedCyclesOutsideApp: observedCyclesOutsideApp,
    shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
    evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
    earliestFirstHigherCycleDayOutsideApp:
        earliestFirstHigherCycleDayOutsideApp,
  );

  // Modified Döring takes precedence over Minus-20 even when Minus-20
  // would suggest fewer days.
  if (inputs.evaluatedCyclesTotal >= 12 &&
      inputs.earliestFirstHigherDay != null) {
    final e = inputs.earliestFirstHigherDay!;
    final rawBound = e >= 14 ? e - 8 : e - 7;
    return InfertileStartRuleResult(
      kind: InfertileStartRuleKind.doring,
      bound: math.max(0, rawBound),
      inputs: inputs,
    );
  }

  if (inputs.completedCycles >= 12 && inputs.shortestCycle != null) {
    return InfertileStartRuleResult(
      kind: InfertileStartRuleKind.minus20,
      bound: math.min(6, math.max(0, inputs.shortestCycle! - 20)),
      inputs: inputs,
    );
  }

  return InfertileStartRuleResult(
    kind: InfertileStartRuleKind.notEstablished,
    bound: null,
    inputs: inputs,
  );
}

InfertileStartRuleInputs _computeInputs({
  required List<CycleEvaluation> evaluations,
  required DateTime governedCycleStart,
  required int observedCyclesOutsideApp,
  required int? shortestCycleLengthOutsideApp,
  required int evaluatedCyclesOutsideApp,
  required int? earliestFirstHigherCycleDayOutsideApp,
}) {
  final governedStart = DateOnly.normalize(governedCycleStart);
  final earlier = _markOpenedStrictPrefix(evaluations, governedStart);

  var evaluatedCycles = 0;
  int? earliestFirstHigherDay;
  int? inAppShortest;

  for (var i = 0; i < earlier.length; i++) {
    final evaluation = earlier[i];
    final circled = firstCircledCandidateDay(evaluation);
    if (circled != null) {
      evaluatedCycles++;
      final cycleStart = DateOnly.normalize(evaluation.cycle.startDate);
      final dayNumber = DateOnly.daysBetween(circled, cycleStart) + 1;
      if (earliestFirstHigherDay == null ||
          dayNumber < earliestFirstHigherDay) {
        earliestFirstHigherDay = dayNumber;
      }
    }
    final nextStart = i + 1 < earlier.length
        ? earlier[i + 1].cycle.startDate
        : governedStart;
    final length = DateOnly.daysBetween(nextStart, evaluation.cycle.startDate);
    if (inAppShortest == null || length < inAppShortest) {
      inAppShortest = length;
    }
  }

  final int? shortestCycle;
  if (observedCyclesOutsideApp > 0 && shortestCycleLengthOutsideApp == null) {
    shortestCycle = null;
  } else {
    shortestCycle = minRecordedFact(
      inAppShortest,
      shortestCycleLengthOutsideApp,
    );
  }

  final int? effectiveEarliestFirstHigherDay;
  if (evaluatedCyclesOutsideApp == 0) {
    effectiveEarliestFirstHigherDay = earliestFirstHigherDay;
  } else if (earliestFirstHigherCycleDayOutsideApp == null) {
    effectiveEarliestFirstHigherDay = null;
  } else {
    effectiveEarliestFirstHigherDay = minRecordedFact(
      earliestFirstHigherDay,
      earliestFirstHigherCycleDayOutsideApp,
    );
  }

  return InfertileStartRuleInputs(
    evaluatedCycles: evaluatedCycles,
    evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
    inAppCompletedCycles: earlier.length,
    observedCyclesOutsideApp: observedCyclesOutsideApp,
    shortestCycle: shortestCycle,
    earliestFirstHigherDay: effectiveEarliestFirstHigherDay,
  );
}

List<CycleEvaluation> _markOpenedStrictPrefix(
  List<CycleEvaluation> evaluations,
  DateTime governedStart,
) {
  final prefix = <CycleEvaluation>[];
  for (final evaluation in evaluations) {
    if (!evaluation.cycle.startsAtMark) continue;
    final start = DateOnly.normalize(evaluation.cycle.startDate);
    if (!start.isBefore(governedStart)) continue;
    prefix.add(evaluation);
  }
  prefix.sort(
    (a, b) => DateOnly.daysBetween(a.cycle.startDate, b.cycle.startDate),
  );
  return prefix;
}
