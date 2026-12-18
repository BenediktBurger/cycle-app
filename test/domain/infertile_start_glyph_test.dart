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
      expect(glyph.limitDay, DateOnly.normalize(DateTime(2026, 1, 8)));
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
      expect(warned.limitDay, unestablished.limitDay);
      expect(warned.hasVerticalTick, unestablished.hasVerticalTick);
      expect(warned.clampedToCycleEnd, isFalse);
    });
  });
}
