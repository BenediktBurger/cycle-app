import 'package:flutter_test/flutter_test.dart';

import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/evaluation.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/infertile_start_rule.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';

final DateTime _firstStart = DateTime.utc(2026, 1, 1);

List<DateTime> _startsForLengths(DateTime first, List<int> lengths) {
  final starts = [first];
  for (final length in lengths) {
    starts.add(DateOnly.addDays(starts.last, length));
  }
  return starts;
}

/// Evaluations for mark-opened cycles at [starts]; [firstCircleDays] maps a
/// cycle index to the 1-based day of its first circled higher measurement
/// (missing index = no circle).
List<CycleEvaluation> _evaluations({
  required List<DateTime> starts,
  Map<int, int> firstCircleDays = const {},
}) {
  final entries = <DailyEntry>[];
  final marks = <CycleMark>[];
  for (var i = 0; i < starts.length; i++) {
    final start = starts[i];
    marks.add(CycleMark(date: start, type: CycleMarkTypes.cycleStart));
    final circleDay = firstCircleDays[i];
    if (circleDay == null) {
      entries.add(DailyEntry(date: start));
      continue;
    }
    final highDay = DateOnly.addDays(start, circleDay - 1);
    final lowDay = DateOnly.previousDay(highDay);
    entries
      ..add(DailyEntry(date: lowDay, bbtC: 36.4))
      ..add(DailyEntry(date: highDay, bbtC: 36.7));
    marks
      ..add(CycleMark(date: lowDay, type: CycleMarkTypes.mucusPeakDay))
      ..add(CycleMark(date: highDay, type: CycleMarkTypes.temperatureRise));
  }
  final today = DateOnly.addDays(starts.last, 40);
  return evaluateCycles(entries, marks, today: today);
}

List<CycleEvaluation> _equalLengthCycles({
  required int earlierCycles,
  required int length,
  Map<int, int> firstCircleDays = const {},
}) {
  final starts = _startsForLengths(
    _firstStart,
    List.filled(earlierCycles, length),
  );
  return _evaluations(starts: starts, firstCircleDays: firstCircleDays);
}

InfertileStartRuleResult _evaluateFor(
  List<CycleEvaluation> evaluations, {
  int cycleIndex = -1,
  int observedCyclesOutsideApp = 0,
  int? shortestCycleLengthOutsideApp,
  int evaluatedCyclesOutsideApp = 0,
  int? earliestFirstHigherCycleDayOutsideApp,
  DateTime? governedCycleStart,
}) {
  final index = cycleIndex < 0 ? evaluations.length + cycleIndex : cycleIndex;
  return evaluateInfertileStartRule(
    evaluations: evaluations,
    governedCycleStart:
        governedCycleStart ?? evaluations[index].cycle.startDate,
    observedCyclesOutsideApp: observedCyclesOutsideApp,
    shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
    evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
    earliestFirstHigherCycleDayOutsideApp:
        earliestFirstHigherCycleDayOutsideApp,
  );
}

List<CycleEvaluation> _withCirclesOnAll(
  int count, {
  required int circleDay,
  int earlierCycles = 12,
  int length = 28,
}) => _equalLengthCycles(
  earlierCycles: earlierCycles,
  length: length,
  firstCircleDays: {for (var i = 0; i < count; i++) i: circleDay},
);

void main() {
  group('Döring rule', () {
    test('uses E-8 from day 14, E-7 below 14, and clamps at 0', () {
      final expected = {14: 6, 20: 12, 13: 6, 12: 5, 7: 0, 2: 0};
      for (final entry in expected.entries) {
        final evaluations = _withCirclesOnAll(12, circleDay: entry.key);
        final result = _evaluateFor(evaluations);

        expect(
          result.kind,
          InfertileStartRuleKind.doring,
          reason: 'E=${entry.key}',
        );
        expect(result.bound, entry.value, reason: 'E=${entry.key}');
        expect(result.inputs.evaluatedCycles, 12);
        expect(result.inputs.earliestFirstHigherDay, entry.key);
      }
    });

    test('requires 12 evaluated cycles: 11 is not established', () {
      final eleven = _withCirclesOnAll(11, circleDay: 20, earlierCycles: 11);
      final elevenResult = _evaluateFor(eleven);
      expect(elevenResult.kind, InfertileStartRuleKind.notEstablished);
      expect(elevenResult.bound, isNull);
      expect(elevenResult.inputs.evaluatedCycles, 11);

      final twelve = _withCirclesOnAll(12, circleDay: 20, earlierCycles: 12);
      final twelveResult = _evaluateFor(twelve);
      expect(twelveResult.kind, InfertileStartRuleKind.doring);
      expect(twelveResult.bound, 12);
      expect(twelveResult.inputs.evaluatedCycles, 12);
    });

    test('one outside evaluated cycle completes the 12-cycle gate and its '
        'earliest day folds in with minRecordedFact', () {
      final eleven = _withCirclesOnAll(11, circleDay: 20, earlierCycles: 11);
      expect(_evaluateFor(eleven).kind, InfertileStartRuleKind.notEstablished);

      final folded = _evaluateFor(
        eleven,
        evaluatedCyclesOutsideApp: 1,
        earliestFirstHigherCycleDayOutsideApp: 13,
      );
      expect(folded.inputs.evaluatedCycles, 11);
      expect(folded.inputs.evaluatedCyclesOutsideApp, 1);
      expect(folded.inputs.evaluatedCyclesTotal, 12);
      expect(folded.inputs.earliestFirstHigherDay, 13);
      expect(folded.kind, InfertileStartRuleKind.doring);
      expect(folded.bound, 6);

      final inAppEarlier = _evaluateFor(
        _withCirclesOnAll(11, circleDay: 12, earlierCycles: 11),
        evaluatedCyclesOutsideApp: 1,
        earliestFirstHigherCycleDayOutsideApp: 20,
      );
      expect(inAppEarlier.inputs.earliestFirstHigherDay, 12);
      expect(inAppEarlier.bound, 5);
    });

    test(
      'outside earliest day is ignored when no outside cycle is evaluated',
      () {
        final evaluations = _withCirclesOnAll(12, circleDay: 20);
        final result = _evaluateFor(
          evaluations,
          earliestFirstHigherCycleDayOutsideApp: 12,
        );

        expect(result.inputs.evaluatedCyclesOutsideApp, 0);
        expect(result.inputs.earliestFirstHigherDay, 20);
        expect(result.kind, InfertileStartRuleKind.doring);
        expect(result.bound, 12);
      },
    );

    test('outside evaluated cycles without an outside earliest day leave E '
        'unknown and Döring off', () {
      final fallsThrough = _evaluateFor(
        _withCirclesOnAll(12, circleDay: 20),
        evaluatedCyclesOutsideApp: 1,
      );
      expect(fallsThrough.inputs.evaluatedCyclesTotal, 13);
      expect(fallsThrough.inputs.earliestFirstHigherDay, isNull);
      expect(fallsThrough.kind, InfertileStartRuleKind.minus20);
      expect(fallsThrough.bound, 6);

      final unestablished = _evaluateFor(
        _withCirclesOnAll(11, circleDay: 20, earlierCycles: 11),
        evaluatedCyclesOutsideApp: 1,
      );
      expect(unestablished.inputs.evaluatedCyclesTotal, 12);
      expect(unestablished.inputs.earliestFirstHigherDay, isNull);
      expect(unestablished.kind, InfertileStartRuleKind.notEstablished);
      expect(unestablished.bound, isNull);
    });

    test('a cycle without a first circle counts as completed but not '
        'evaluated', () {
      final evaluations = _equalLengthCycles(
        earlierCycles: 12,
        length: 28,
        firstCircleDays: {for (var i = 0; i < 11; i++) i: 20},
      );
      final result = _evaluateFor(evaluations);

      expect(result.inputs.evaluatedCycles, 11);
      expect(result.inputs.earliestFirstHigherDay, 20);
      expect(result.inputs.inAppCompletedCycles, 12);
      expect(result.kind, InfertileStartRuleKind.minus20);
      expect(result.bound, 6);
    });

    test('excludes the governed cycle and later cycles; a circle feeds the '
        'next cycle only', () {
      final starts = _startsForLengths(_firstStart, List.filled(13, 28));
      final evaluations = _evaluations(
        starts: starts,
        firstCircleDays: {for (var i = 0; i < 12; i++) i: 20, 12: 2, 13: 2},
      );

      final governed = _evaluateFor(evaluations, cycleIndex: 12);
      expect(governed.inputs.evaluatedCycles, 12);
      expect(governed.inputs.earliestFirstHigherDay, 20);
      expect(governed.kind, InfertileStartRuleKind.doring);
      expect(governed.bound, 12);

      final next = _evaluateFor(evaluations, cycleIndex: 13);
      expect(next.inputs.evaluatedCycles, 13);
      expect(next.inputs.earliestFirstHigherDay, 2);
      expect(next.kind, InfertileStartRuleKind.doring);
      expect(next.bound, 0);
    });

    test('takes precedence over Minus-20, even when Minus-20 would be '
        'smaller', () {
      final e20 = _withCirclesOnAll(12, circleDay: 20, length: 28);
      final e20Result = _evaluateFor(e20);
      expect(e20Result.kind, InfertileStartRuleKind.doring);
      expect(e20Result.bound, 12);
      expect(e20Result.inputs.shortestCycle, 28);

      final e12 = _withCirclesOnAll(12, circleDay: 12, length: 28);
      final e12Result = _evaluateFor(e12);
      expect(e12Result.kind, InfertileStartRuleKind.doring);
      expect(e12Result.bound, 5);
      expect(e12Result.inputs.shortestCycle, 28);
    });

    test('ignores a leading pre-mark group in evaluated and completed '
        'inputs', () {
      final cycleStarts = _startsForLengths(_firstStart, List.filled(12, 28));
      final normal = _evaluations(
        starts: cycleStarts,
        firstCircleDays: {for (var i = 0; i < 12; i++) i: 20},
      );
      final leadingLow = DateTime.utc(2025, 12, 1);
      final leadingHigh = DateTime.utc(2025, 12, 2);
      final entries = <DailyEntry>[
        DailyEntry(date: leadingLow, bbtC: 36.4),
        DailyEntry(date: leadingHigh, bbtC: 36.7),
        ...normal.expand((evaluation) => evaluation.cycle.days),
      ];
      final marks = <CycleMark>[
        CycleMark(date: leadingLow, type: CycleMarkTypes.mucusPeakDay),
        CycleMark(date: leadingHigh, type: CycleMarkTypes.temperatureRise),
        for (final start in cycleStarts)
          CycleMark(date: start, type: CycleMarkTypes.cycleStart),
        for (var i = 0; i < 12; i++) ...[
          CycleMark(
            date: DateOnly.addDays(cycleStarts[i], 18),
            type: CycleMarkTypes.mucusPeakDay,
          ),
          CycleMark(
            date: DateOnly.addDays(cycleStarts[i], 19),
            type: CycleMarkTypes.temperatureRise,
          ),
        ],
      ];
      final evaluations = evaluateCycles(
        entries,
        marks,
        today: DateOnly.addDays(cycleStarts.last, 40),
      );
      expect(evaluations.first.cycle.startsAtMark, isFalse);
      final governedStart = evaluations.last.cycle.startDate;
      final result = _evaluateFor(
        evaluations,
        governedCycleStart: governedStart,
      );

      expect(result.inputs.evaluatedCycles, 12);
      expect(result.inputs.earliestFirstHigherDay, 20);
      expect(result.inputs.inAppCompletedCycles, 12);
      expect(result.kind, InfertileStartRuleKind.doring);
      expect(result.bound, 12);
    });
  });

  group('Minus-20 rule', () {
    test('requires 12 completed cycles: 11 is not established', () {
      final eleven = _equalLengthCycles(earlierCycles: 11, length: 28);
      final elevenResult = _evaluateFor(eleven);
      expect(elevenResult.kind, InfertileStartRuleKind.notEstablished);
      expect(elevenResult.bound, isNull);
      expect(elevenResult.inputs.inAppCompletedCycles, 11);

      final twelve = _equalLengthCycles(earlierCycles: 12, length: 28);
      final twelveResult = _evaluateFor(twelve);
      expect(twelveResult.kind, InfertileStartRuleKind.minus20);
      expect(twelveResult.bound, 6);
      expect(twelveResult.inputs.inAppCompletedCycles, 12);
    });

    test('uses min(6, max(0, shortest - 20))', () {
      final expected = {30: 6, 28: 6, 26: 6, 25: 5, 20: 0, 18: 0};
      for (final entry in expected.entries) {
        final evaluations = _equalLengthCycles(
          earlierCycles: 12,
          length: entry.key,
        );
        final result = _evaluateFor(evaluations);

        expect(
          result.kind,
          InfertileStartRuleKind.minus20,
          reason: 'shortest=${entry.key}',
        );
        expect(result.bound, entry.value, reason: 'shortest=${entry.key}');
        expect(result.inputs.shortestCycle, entry.key);
      }
    });

    test('12 completed cycles all at least 26 days yield 6', () {
      final lengths = [26, 27, 28, 29, 30, 31, 26, 28, 30, 32, 27, 29];
      final starts = _startsForLengths(_firstStart, lengths);
      final evaluations = _evaluations(starts: starts);
      final result = _evaluateFor(evaluations);

      expect(result.inputs.inAppCompletedCycles, 12);
      expect(result.inputs.shortestCycle, 26);
      expect(result.kind, InfertileStartRuleKind.minus20);
      expect(result.bound, 6);
    });

    test('unknown shortest cycle prevents Minus-20', () {
      final evaluations = _equalLengthCycles(earlierCycles: 11, length: 28);
      final result = _evaluateFor(evaluations, observedCyclesOutsideApp: 1);

      expect(result.inputs.completedCycles, 12);
      expect(result.inputs.shortestCycle, isNull);
      expect(result.kind, InfertileStartRuleKind.notEstablished);
      expect(result.bound, isNull);
    });

    test('outside cycles count toward the threshold and fold their shortest '
        'cycle with minRecordedFact', () {
      final shorterOutsideEvaluations = _equalLengthCycles(
        earlierCycles: 11,
        length: 28,
      );
      final shorterOutside = _evaluateFor(
        shorterOutsideEvaluations,
        observedCyclesOutsideApp: 1,
        shortestCycleLengthOutsideApp: 24,
      );
      expect(shorterOutside.inputs.completedCycles, 12);
      expect(shorterOutside.inputs.inAppCompletedCycles, 11);
      expect(shorterOutside.inputs.observedCyclesOutsideApp, 1);
      expect(shorterOutside.inputs.shortestCycle, 24);
      expect(shorterOutside.kind, InfertileStartRuleKind.minus20);
      expect(shorterOutside.bound, 4);

      final longerOutsideEvaluations = _equalLengthCycles(
        earlierCycles: 11,
        length: 25,
      );
      final longerOutside = _evaluateFor(
        longerOutsideEvaluations,
        observedCyclesOutsideApp: 1,
        shortestCycleLengthOutsideApp: 30,
      );
      expect(longerOutside.inputs.shortestCycle, 25);
      expect(longerOutside.bound, 5);
    });

    test('outside cycles without an outside shortest make the complete '
        'history unknown and leave the rule unestablished', () {
      final evaluations = _equalLengthCycles(earlierCycles: 11, length: 28);
      final result = _evaluateFor(evaluations, observedCyclesOutsideApp: 1);

      expect(result.inputs.shortestCycle, isNull);
      expect(result.kind, InfertileStartRuleKind.notEstablished);
      expect(result.bound, isNull);
    });

    test('outside evaluated cycles do not count as completed cycles or '
        'supply a shortest cycle', () {
      final eleven = _equalLengthCycles(earlierCycles: 11, length: 28);
      final unestablished = _evaluateFor(
        eleven,
        evaluatedCyclesOutsideApp: 5,
        earliestFirstHigherCycleDayOutsideApp: 20,
      );
      expect(unestablished.inputs.completedCycles, 11);
      expect(unestablished.inputs.evaluatedCyclesTotal, 5);
      expect(unestablished.kind, InfertileStartRuleKind.notEstablished);
      expect(unestablished.bound, isNull);

      final observedStillCounts = _evaluateFor(
        eleven,
        observedCyclesOutsideApp: 1,
        shortestCycleLengthOutsideApp: 28,
        evaluatedCyclesOutsideApp: 5,
        earliestFirstHigherCycleDayOutsideApp: 20,
      );
      expect(observedStillCounts.inputs.completedCycles, 12);
      expect(observedStillCounts.inputs.shortestCycle, 28);
      expect(observedStillCounts.kind, InfertileStartRuleKind.minus20);
      expect(observedStillCounts.bound, 6);
    });

    test('observed outside cycles never supply evaluated cycles or an outside '
        'earliest day', () {
      final evaluations = _equalLengthCycles(earlierCycles: 0, length: 28);
      final result = _evaluateFor(
        evaluations,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 28,
      );

      expect(result.inputs.evaluatedCycles, 0);
      expect(result.inputs.earliestFirstHigherDay, isNull);
      expect(result.kind, InfertileStartRuleKind.minus20);
      expect(result.bound, 6);
    });
  });

  group('fallback', () {
    test('no completed history leaves the bound unestablished and never '
        'silently 6', () {
      final evaluations = _equalLengthCycles(earlierCycles: 0, length: 28);
      final result = _evaluateFor(evaluations);

      expect(result.kind, InfertileStartRuleKind.notEstablished);
      expect(result.bound, isNull);
    });

    test('never produces the legacy sixDay token', () {
      final scenarios = <InfertileStartRuleResult>[
        _evaluateFor(_equalLengthCycles(earlierCycles: 0, length: 28)),
        _evaluateFor(_equalLengthCycles(earlierCycles: 11, length: 28)),
        _evaluateFor(_withCirclesOnAll(11, circleDay: 20, earlierCycles: 11)),
        _evaluateFor(_equalLengthCycles(earlierCycles: 12, length: 28)),
        _evaluateFor(_withCirclesOnAll(12, circleDay: 20)),
      ];

      for (final result in scenarios) {
        expect(result.kind, isNot(InfertileStartRuleKind.sixDay));
      }
    });
  });

  group('input snapshot and warning predicate', () {
    test('records the exact input snapshot and matches RuleSnapshot', () {
      final evaluations = _withCirclesOnAll(12, circleDay: 15, length: 28);
      final result = _evaluateFor(
        evaluations,
        observedCyclesOutsideApp: 2,
        shortestCycleLengthOutsideApp: 25,
        evaluatedCyclesOutsideApp: 1,
        earliestFirstHigherCycleDayOutsideApp: 17,
      );

      expect(result.kind, InfertileStartRuleKind.doring);
      expect(result.bound, 7);
      expect(result.inputs.evaluatedCycles, 12);
      expect(result.inputs.evaluatedCyclesOutsideApp, 1);
      expect(result.inputs.evaluatedCyclesTotal, 13);
      expect(result.inputs.inAppCompletedCycles, 12);
      expect(result.inputs.observedCyclesOutsideApp, 2);
      expect(result.inputs.completedCycles, 14);
      expect(result.inputs.shortestCycle, 25);
      expect(result.inputs.earliestFirstHigherDay, 15);

      expect(
        result.toSnapshot(),
        RuleSnapshot(
          kind: InfertileStartRuleKind.doring,
          bound: 7,
          evaluatedCycles: 12,
          evaluatedCyclesOutsideApp: 1,
          inAppCompletedCycles: 12,
          observedCyclesOutsideApp: 2,
          shortestCycle: 25,
          earliestFirstHigherDay: 15,
        ),
      );
      final ruleInputs =
          result.toSnapshot().toJson()['rule_inputs'] as Map<String, Object?>;
      expect(ruleInputs['evaluated_cycles_outside_app'], 1);
      expect(ruleInputs.containsKey('memory_basis'), isFalse);
    });

    test('compares the governed cycle start by calendar day', () {
      final evaluations = _withCirclesOnAll(12, circleDay: 20);
      final governed = evaluations.last.cycle.startDate;
      final withTime = DateTime(
        governed.year,
        governed.month,
        governed.day,
        23,
        59,
      );
      final result = _evaluateFor(evaluations, governedCycleStart: withTime);

      expect(result.inputs.evaluatedCycles, 12);
      expect(result.kind, InfertileStartRuleKind.doring);
      expect(result.bound, 12);
    });

    test('warning predicate is days > bound and never fires without a '
        'bound', () {
      final evaluations = _equalLengthCycles(earlierCycles: 0, length: 28);
      final sixDays = _evaluateFor(
        evaluations,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 26,
      );
      expect(sixDays.kind, InfertileStartRuleKind.minus20);
      expect(sixDays.bound, 6);
      expect(sixDays.warnsForDays(0), isFalse);
      expect(sixDays.warnsForDays(6), isFalse);
      expect(sixDays.warnsForDays(7), isTrue);

      final zeroDays = _evaluateFor(
        evaluations,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 20,
      );
      expect(zeroDays.kind, InfertileStartRuleKind.minus20);
      expect(zeroDays.bound, 0);
      expect(zeroDays.warnsForDays(0), isFalse);
      expect(zeroDays.warnsForDays(1), isTrue);

      final unestablished = _evaluateFor(evaluations);
      expect(unestablished.warnsForDays(0), isFalse);
      expect(unestablished.warnsForDays(1), isFalse);
      expect(unestablished.warnsForDays(100), isFalse);
    });
  });
}
