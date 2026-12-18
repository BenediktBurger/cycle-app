import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/evaluation.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/infertile_start_glyph.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

InfertileStartEntry _entry(
  DateTime effectiveFrom,
  int days, {
  RuleSnapshot? ruleAtEntry,
}) => InfertileStartEntry(
  effectiveFrom: effectiveFrom,
  days: days,
  ruleAtEntry: ruleAtEntry,
);

List<CycleEvaluation> _evaluations({
  required List<DateTime> starts,
  required DateTime today,
  List<DailyEntry> entries = const [],
}) => evaluateCycles(entries, [
  for (final start in starts)
    CycleMark(date: start, type: CycleMarkTypes.cycleStart),
], today: today);

List<CycleEvaluation> _evaluationsWithCircles({
  required List<DateTime> starts,
  required DateTime today,
  required Map<int, int> firstCircleDays,
}) {
  final entries = <DailyEntry>[];
  final marks = <CycleMark>[];
  for (var i = 0; i < starts.length; i++) {
    final start = starts[i];
    marks.add(CycleMark(date: start, type: CycleMarkTypes.cycleStart));
    final circleDay = firstCircleDays[i];
    if (circleDay == null) continue;
    final highDay = DateOnly.addDays(start, circleDay - 1);
    final lowDay = DateOnly.previousDay(highDay);
    entries
      ..add(DailyEntry(date: lowDay, bbtC: 36.4))
      ..add(DailyEntry(date: highDay, bbtC: 36.7));
    marks
      ..add(CycleMark(date: lowDay, type: CycleMarkTypes.mucusPeakDay))
      ..add(CycleMark(date: highDay, type: CycleMarkTypes.temperatureRise));
  }
  return evaluateCycles(entries, marks, today: today);
}

InfertileStartGlyph _glyphFor(
  List<InfertileStartGlyph> glyphs,
  DateTime cycleStart,
) => glyphs.singleWhere(
  (glyph) => DateOnly.sameDay(glyph.cycleStart, cycleStart),
);

void main() {
  group('infertile start glyph existence', () {
    test('no entry renders no glyph', () {
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1)],
        today: DateTime(2026, 1, 10),
      );

      expect(
        buildInfertileStartGlyphs(
          evaluations: evaluations,
          entries: const [],
          today: DateTime(2026, 1, 10),
        ),
        isEmpty,
      );

      final afterCycleStart = _entry(DateTime(2026, 1, 2), 8);
      expect(
        buildInfertileStartGlyphs(
          evaluations: evaluations,
          entries: [afterCycleStart],
          today: DateTime(2026, 1, 10),
        ),
        isEmpty,
      );
    });

    test('a leading group that does not start at a mark renders no glyph', () {
      final evaluations = evaluateCycles(
        [DailyEntry(date: DateTime(2026, 1, 1))],
        const [],
        today: DateTime(2026, 1, 10),
      );
      expect(evaluations.single.cycle.startsAtMark, isFalse);

      expect(
        buildInfertileStartGlyphs(
          evaluations: evaluations,
          entries: [_entry(DateTime(2026, 1, 1), 8)],
          today: DateTime(2026, 1, 10),
        ),
        isEmpty,
      );
    });

    test('zero days renders the label state without a line', () {
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1)],
        today: DateTime(2026, 1, 10),
      );

      final glyphs = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [_entry(DateTime(2026, 1, 1), 0)],
        today: DateTime(2026, 1, 10),
      );

      final glyph = glyphs.single;
      expect(glyph.labelDays, 0);
      expect(glyph.hasLine, isFalse);
      expect(glyph.lineEndDay, isNull);
      expect(glyph.lineEndBoundaryColumn, isNull);
      expect(glyph.limitDay, isNull);
      expect(glyph.hasVerticalTick, isFalse);
      expect(glyph.clampedToCycleEnd, isFalse);
      expect(glyph.hasWarning, isFalse);
    });
  });

  group('infertile start glyph geometry', () {
    test('a reached limit in a completed cycle ends at the limit with a '
        'vertical tick', () {
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1), DateTime(2026, 1, 29)],
        today: DateTime(2026, 2, 10),
      );

      final glyphs = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [_entry(DateTime(2026, 1, 1), 8)],
        today: DateTime(2026, 2, 10),
      );

      final glyph = _glyphFor(glyphs, DateTime(2026, 1, 1));
      expect(glyph.hasLine, isTrue);
      expect(glyph.lineStartDay, DateOnly.normalize(DateTime(2026, 1, 1)));
      expect(glyph.lineEndDay, DateOnly.normalize(DateTime(2026, 1, 8)));
      expect(glyph.lineEndColumn, 7);
      expect(glyph.lineEndBoundaryColumn, 8);
      expect(glyph.limitDay, DateOnly.normalize(DateTime(2026, 1, 8)));
      expect(glyph.reached, isTrue);
      expect(glyph.hasVerticalTick, isTrue);
      expect(glyph.clampedToCycleEnd, isFalse);
      expect(glyph.hasWarning, isFalse);
    });

    test('a trailing cycle before its limit draws to today without a tick', () {
      final today = DateTime(2026, 1, 5);
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1)],
        today: today,
      );

      final glyph = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [_entry(DateTime(2026, 1, 1), 8)],
        today: today,
      ).single;

      expect(glyph.hasLine, isTrue);
      expect(glyph.lineEndDay, DateOnly.normalize(today));
      expect(glyph.lineEndColumn, 4);
      expect(glyph.lineEndBoundaryColumn, 5);
      expect(glyph.limitDay, DateOnly.normalize(DateTime(2026, 1, 8)));
      expect(glyph.reached, isFalse);
      expect(glyph.hasVerticalTick, isFalse);
      expect(glyph.clampedToCycleEnd, isFalse);
      expect(glyph.hasWarning, isFalse);
    });

    test('a trailing cycle whose limit has passed is reached', () {
      final today = DateTime(2026, 1, 10);
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1)],
        today: today,
      );

      final glyph = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [_entry(DateTime(2026, 1, 1), 8)],
        today: today,
      ).single;

      expect(glyph.hasLine, isTrue);
      expect(glyph.lineEndDay, DateOnly.normalize(DateTime(2026, 1, 8)));
      expect(glyph.lineEndColumn, 7);
      expect(glyph.lineEndBoundaryColumn, 8);
      expect(glyph.limitDay, DateOnly.normalize(DateTime(2026, 1, 8)));
      expect(glyph.reached, isTrue);
      expect(glyph.hasVerticalTick, isTrue);
      expect(glyph.clampedToCycleEnd, isFalse);
    });

    test('a limit reached on today places the boundary at today\'s right '
        'column border', () {
      final today = DateTime(2026, 1, 6);
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1)],
        today: today,
      );

      final glyph = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [_entry(DateTime(2026, 1, 1), 6)],
        today: today,
      ).single;

      expect(glyph.lineEndDay, DateOnly.normalize(today));
      expect(glyph.lineEndColumn, 5);
      expect(glyph.lineEndBoundaryColumn, 6);
      expect(glyph.reached, isTrue);
      expect(glyph.hasVerticalTick, isTrue);
      expect(glyph.clampedToCycleEnd, isFalse);
    });

    test('a limit crossing a completed cycle end clamps to the cycle end and '
        'warns', () {
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1), DateTime(2026, 1, 29)],
        today: DateTime(2026, 2, 10),
      );

      final glyphs = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [_entry(DateTime(2026, 1, 1), 40)],
        today: DateTime(2026, 2, 10),
      );

      final glyph = _glyphFor(glyphs, DateTime(2026, 1, 1));
      expect(glyph.hasLine, isTrue);
      expect(glyph.limitDay, DateOnly.normalize(DateTime(2026, 2, 9)));
      expect(glyph.lineEndDay, DateOnly.normalize(DateTime(2026, 1, 28)));
      expect(glyph.lineEndColumn, 27);
      expect(glyph.lineEndBoundaryColumn, 28);
      expect(glyph.reached, isFalse);
      expect(glyph.hasVerticalTick, isTrue);
      expect(glyph.clampedToCycleEnd, isTrue);
      expect(glyph.exceedsRuleBound, isFalse);
      expect(glyph.hasWarning, isTrue);
    });

    test('the label uses the limit value, not the remaining days', () {
      final today = DateTime(2026, 1, 5);
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1)],
        today: today,
      );

      final glyph = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [_entry(DateTime(2026, 1, 1), 8)],
        today: today,
      ).single;

      expect(glyph.labelDays, 8);
    });

    test('a trailing endpoint never extends past today', () {
      final today = DateTime(2026, 1, 5);
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1)],
        today: today,
        entries: [
          DailyEntry(date: DateTime(2026, 1, 1)),
          DailyEntry(date: DateTime(2026, 1, 15)),
        ],
      );

      final glyph = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [_entry(DateTime(2026, 1, 1), 30)],
        today: today,
      ).single;

      expect(glyph.hasLine, isTrue);
      expect(glyph.lineEndDay, DateOnly.normalize(today));
      expect(glyph.lineEndColumn, 4);
      expect(glyph.lineEndBoundaryColumn, 5);
      expect(glyph.limitDay, DateOnly.normalize(DateTime(2026, 1, 30)));
      expect(glyph.hasVerticalTick, isFalse);
      expect(glyph.clampedToCycleEnd, isFalse);
    });
  });

  group('infertile start glyph live warning', () {
    test('days above the live rule bound warn without changing geometry', () {
      final today = DateTime(2026, 1, 5);
      final evaluations = _evaluations(
        starts: [DateTime(2026, 1, 1)],
        today: today,
      );
      final entry = _entry(
        DateTime(2026, 1, 1),
        8,
        ruleAtEntry: RuleSnapshot(
          kind: InfertileStartRuleKind.doring,
          bound: 20,
          evaluatedCycles: 12,
          inAppCompletedCycles: 12,
          observedCyclesOutsideApp: 0,
          earliestFirstHigherDay: 28,
        ),
      );

      final unestablished = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [entry],
        today: today,
      ).single;
      final warned = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [entry],
        today: today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 26,
      ).single;

      expect(unestablished.exceedsRuleBound, isFalse);
      expect(unestablished.hasWarning, isFalse);
      expect(warned.exceedsRuleBound, isTrue);
      expect(warned.hasWarning, isTrue);
      expect(warned.labelDays, entry.days);
      expect(warned.hasLine, unestablished.hasLine);
      expect(warned.lineStartDay, unestablished.lineStartDay);
      expect(warned.lineEndDay, unestablished.lineEndDay);
      expect(warned.lineEndColumn, unestablished.lineEndColumn);
      expect(warned.lineEndBoundaryColumn, unestablished.lineEndBoundaryColumn);
      expect(warned.limitDay, unestablished.limitDay);
      expect(warned.hasVerticalTick, unestablished.hasVerticalTick);
      expect(warned.clampedToCycleEnd, isFalse);
    });

    test('outside evaluated cycles trigger the live warning without changing '
        'geometry', () {
      final starts = <DateTime>[DateTime(2026, 1, 1)];
      for (var i = 1; i < 12; i++) {
        starts.add(DateOnly.addDays(starts.last, 28));
      }
      final today = DateOnly.addDays(starts.last, 10);
      final evaluations = _evaluationsWithCircles(
        starts: starts,
        today: today,
        firstCircleDays: {for (var i = 0; i < 11; i++) i: 20},
      );
      final entry = _entry(starts.last, 8);

      final baseline = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [entry],
        today: today,
      ).single;
      final missingOutsideEarliest = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [entry],
        today: today,
        evaluatedCyclesOutsideApp: 1,
      ).single;
      final warned = buildInfertileStartGlyphs(
        evaluations: evaluations,
        entries: [entry],
        today: today,
        evaluatedCyclesOutsideApp: 1,
        earliestFirstHigherCycleDayOutsideApp: 13,
      ).single;

      expect(baseline.exceedsRuleBound, isFalse);
      expect(missingOutsideEarliest.exceedsRuleBound, isFalse);
      expect(warned.exceedsRuleBound, isTrue);
      expect(warned.hasWarning, isTrue);
      expect(warned.labelDays, baseline.labelDays);
      expect(warned.hasLine, baseline.hasLine);
      expect(warned.lineStartDay, baseline.lineStartDay);
      expect(warned.lineEndDay, baseline.lineEndDay);
      expect(warned.lineEndColumn, baseline.lineEndColumn);
      expect(warned.lineEndBoundaryColumn, baseline.lineEndBoundaryColumn);
      expect(warned.limitDay, baseline.limitDay);
      expect(warned.hasVerticalTick, baseline.hasVerticalTick);
      expect(warned.clampedToCycleEnd, baseline.clampedToCycleEnd);
    });
  });
}
