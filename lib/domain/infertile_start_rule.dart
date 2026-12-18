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
    required this.inAppCompletedCycles,
    required this.observedCyclesOutsideApp,
    this.shortestCycle,
    this.earliestFirstHigherDay,
    this.memoryBasis = CycleMemoryBasis.notGiven,
  }) : assert(evaluatedCycles >= 0),
       assert(inAppCompletedCycles >= 0),
       assert(observedCyclesOutsideApp >= 0);

  final int evaluatedCycles;
  final int inAppCompletedCycles;
  final int observedCyclesOutsideApp;
  final int? shortestCycle;
  final int? earliestFirstHigherDay;
  final CycleMemoryBasis memoryBasis;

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
    inAppCompletedCycles: inputs.inAppCompletedCycles,
    observedCyclesOutsideApp: inputs.observedCyclesOutsideApp,
    shortestCycle: inputs.shortestCycle,
    earliestFirstHigherDay: inputs.earliestFirstHigherDay,
    memoryBasis: inputs.memoryBasis,
  );
}

InfertileStartRuleResult evaluateInfertileStartRule({
  required List<CycleEvaluation> evaluations,
  required DateTime governedCycleStart,
  int observedCyclesOutsideApp = 0,
  int? shortestCycleLengthOutsideApp,
  CycleMemoryBasis memoryBasis = CycleMemoryBasis.notGiven,
}) {
  final inputs = _computeInputs(
    evaluations: evaluations,
    governedCycleStart: governedCycleStart,
    observedCyclesOutsideApp: observedCyclesOutsideApp,
    shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
    memoryBasis: memoryBasis,
  );

  // Modified Döring takes precedence over Minus-20 even when Minus-20
  // would suggest fewer days.
  if (inputs.evaluatedCycles >= 12 && inputs.earliestFirstHigherDay != null) {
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

  switch (inputs.memoryBasis) {
    case CycleMemoryBasis.aboutFourWeeks:
      return InfertileStartRuleResult(
        kind: InfertileStartRuleKind.sixDay,
        bound: 6,
        inputs: inputs,
      );
    case CycleMemoryBasis.aboutThreeWeeks:
      return InfertileStartRuleResult(
        kind: InfertileStartRuleKind.sixDay,
        bound: 0,
        inputs: inputs,
      );
    case CycleMemoryBasis.notGiven:
      return InfertileStartRuleResult(
        kind: InfertileStartRuleKind.notEstablished,
        bound: null,
        inputs: inputs,
      );
  }
}

InfertileStartRuleInputs _computeInputs({
  required List<CycleEvaluation> evaluations,
  required DateTime governedCycleStart,
  required int observedCyclesOutsideApp,
  required int? shortestCycleLengthOutsideApp,
  required CycleMemoryBasis memoryBasis,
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

  return InfertileStartRuleInputs(
    evaluatedCycles: evaluatedCycles,
    inAppCompletedCycles: earlier.length,
    observedCyclesOutsideApp: observedCyclesOutsideApp,
    shortestCycle: shortestCycle,
    earliestFirstHigherDay: earliestFirstHigherDay,
    memoryBasis: memoryBasis,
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
