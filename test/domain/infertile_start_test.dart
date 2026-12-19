import 'package:cycle_app/domain/cycle_grouping.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/infertile_start_glyph.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

InfertileStartEntry entry(
  DateTime effectiveFrom,
  int days, {
  String? note,
  RuleSnapshot? ruleAtEntry,
}) => InfertileStartEntry(
  effectiveFrom: effectiveFrom,
  days: days,
  note: note,
  ruleAtEntry: ruleAtEntry,
);

List<Cycle> cyclesStartingAt(
  List<DateTime> starts, {
  required DateTime today,
}) => groupIntoCycles(const <DailyEntry>[], [
  for (final start in starts)
    CycleMark(date: start, type: CycleMarkTypes.cycleStart),
], today: today);

RuleSnapshot previewSnapshot() => const RuleSnapshot(
  kind: InfertileStartRuleKind.doring,
  bound: 5,
  evaluatedCycles: 14,
  inAppCompletedCycles: 16,
  observedCyclesOutsideApp: 0,
  earliestFirstHigherDay: 13,
);

void main() {
  group('InfertileStartEntry construction', () {
    test('note is trimmed and blank notes become null', () {
      expect(entry(DateTime(2026, 3, 1), 8, note: null).note, isNull);
      expect(entry(DateTime(2026, 3, 1), 8, note: '').note, isNull);
      expect(entry(DateTime(2026, 3, 1), 8, note: '   ').note, isNull);
      expect(entry(DateTime(2026, 3, 1), 8, note: ' \t\n ').note, isNull);
      expect(
        entry(DateTime(2026, 3, 1), 8, note: '  Postpill  ').note,
        'Postpill',
      );
    });

    test('effective date is normalized to UTC midnight', () {
      final normalized = entry(DateTime(2026, 3, 1, 14, 30), 0);
      expect(
        normalized.effectiveFrom,
        DateOnly.normalize(DateTime(2026, 3, 1)),
      );
      expect(normalized.effectiveFrom.isUtc, isTrue);
    });

    test('zero days is valid and negative days are rejected', () {
      expect(entry(DateTime(2026, 3, 1), 0).days, 0);
      expect(() => entry(DateTime(2026, 3, 1), -1), throwsAssertionError);
    });

    test('equality compares day, days, note and rule snapshot', () {
      final snapshot = RuleSnapshot(
        kind: InfertileStartRuleKind.sixDay,
        bound: 6,
        evaluatedCycles: 0,
        inAppCompletedCycles: 0,
        observedCyclesOutsideApp: 0,
      );
      expect(
        entry(DateTime(2026, 3, 1), 8, note: 'x', ruleAtEntry: snapshot),
        entry(DateTime(2026, 3, 1, 22), 8, note: ' x ', ruleAtEntry: snapshot),
      );
      expect(
        entry(DateTime(2026, 3, 1), 8, note: 'x'),
        isNot(entry(DateTime(2026, 3, 1), 7, note: 'x')),
      );
    });
  });

  group('effectiveInfertileStartEntry', () {
    final baseline = entry(DateTime(2026, 3, 1), 8);
    final change = entry(DateTime(2026, 5, 10), 6);

    test('null or empty history has no entry', () {
      expect(effectiveInfertileStartEntry(null, DateTime(2026, 3, 5)), isNull);
      expect(
        effectiveInfertileStartEntry(const [], DateTime(2026, 3, 5)),
        isNull,
      );
    });

    test('a cycle before every entry has no effective entry', () {
      expect(
        effectiveInfertileStartEntry([baseline], DateTime(2026, 2, 28)),
        isNull,
      );
    });

    test('an entry effective on the cycle start date governs that cycle', () {
      expect(
        effectiveInfertileStartEntry([baseline], DateTime(2026, 3, 1, 18)),
        baseline,
      );
    });

    test('a mid-cycle entry does not govern the cycle it falls into', () {
      final midCycle = entry(DateTime(2026, 3, 10), 4);
      expect(
        effectiveInfertileStartEntry([
          baseline,
          midCycle,
        ], DateTime(2026, 3, 1)),
        baseline,
      );
      expect(
        effectiveInfertileStartEntry([
          baseline,
          midCycle,
        ], DateTime(2026, 4, 1)),
        midCycle,
      );
    });

    test('the latest entry at or before the cycle start wins regardless of '
        'input order', () {
      final dates = [
        DateTime(2026, 3, 1),
        DateTime(2026, 3, 10),
        DateTime(2026, 5, 10),
      ];
      for (final day in dates) {
        expect(
          effectiveInfertileStartEntry([change, baseline], day),
          effectiveInfertileStartEntry([baseline, change], day),
        );
      }
      expect(
        effectiveInfertileStartEntry([baseline, change], DateTime(2026, 6, 30)),
        change,
      );
    });
  });

  group('applyInfertileStartCandidate', () {
    final existingA = entry(DateTime(2026, 3, 1), 8, note: 'A');
    final existingB = entry(DateTime(2026, 4, 1), 6, note: 'B');

    test('adding on an occupied date replaces the whole row for that date', () {
      final replacement = entry(DateTime(2026, 4, 1), 4, note: 'new');
      final result = applyInfertileStartCandidate([
        existingA,
        existingB,
      ], candidate: replacement);
      expect(result, [existingA, replacement]);
    });

    test('moving an entry removes the old date and writes the target date', () {
      final moved = entry(DateTime(2026, 5, 1), 5);
      final result = applyInfertileStartCandidate(
        [existingA, existingB],
        replacingEffectiveFrom: DateTime(2026, 4, 1),
        candidate: moved,
      );
      expect(result, [existingA, moved]);
    });

    test(
      'moving onto another entry replaces the collision on the target date',
      () {
        final movedOntoB = entry(DateTime(2026, 4, 1), 3, note: 'moved');
        final result = applyInfertileStartCandidate(
          [existingA, existingB],
          replacingEffectiveFrom: DateTime(2026, 3, 1),
          candidate: movedOntoB,
        );
        expect(result, [movedOntoB]);
      },
    );

    test('the result is sorted by effective date', () {
      final later = entry(DateTime(2026, 6, 1), 7);
      final result = applyInfertileStartCandidate([
        existingB,
        existingA,
      ], candidate: later);
      expect(result, [existingA, existingB, later]);
    });
  });

  group('defaultInfertileStartEffectiveDate', () {
    test('no mark-opened cycle yet defaults to today', () {
      final today = DateTime(2026, 3, 5, 16);
      expect(
        defaultInfertileStartEffectiveDate(
          entries: const [],
          cycles: const [],
          today: today,
        ),
        DateOnly.normalize(today),
      );

      final leadingOnly = groupIntoCycles(
        [DailyEntry(date: DateTime(2026, 3, 1))],
        const [],
        today: today,
      );
      expect(leadingOnly.single.startsAtMark, isFalse);
      expect(
        defaultInfertileStartEffectiveDate(
          entries: const [],
          cycles: leadingOnly,
          today: today,
        ),
        DateOnly.normalize(today),
      );
    });

    test('a future mark-opened cycle does not count as current yet', () {
      final today = DateTime(2026, 3, 5);
      final cycles = cyclesStartingAt([DateTime(2026, 4, 1)], today: today);
      expect(
        defaultInfertileStartEffectiveDate(
          entries: const [],
          cycles: cycles,
          today: today,
        ),
        DateOnly.normalize(today),
      );
    });

    test('no governing entry defaults to the current cycle start', () {
      final today = DateTime(2026, 3, 5);
      final cycles = cyclesStartingAt([DateTime(2026, 3, 1)], today: today);
      expect(
        defaultInfertileStartEffectiveDate(
          entries: [entry(DateTime(2026, 3, 2), 8)],
          cycles: cycles,
          today: today,
        ),
        DateOnly.normalize(DateTime(2026, 3, 1)),
      );
    });

    test('current cycle before or on the limit day defaults to its start', () {
      final cycles = cyclesStartingAt([
        DateTime(2026, 3, 1),
      ], today: DateTime(2026, 3, 8));
      final entries = [entry(DateTime(2026, 3, 1), 8)];

      expect(
        defaultInfertileStartEffectiveDate(
          entries: entries,
          cycles: cycles,
          today: DateTime(2026, 3, 5),
        ),
        DateOnly.normalize(DateTime(2026, 3, 1)),
      );
      expect(
        defaultInfertileStartEffectiveDate(
          entries: entries,
          cycles: cycles,
          today: DateTime(2026, 3, 8, 23),
        ),
        DateOnly.normalize(DateTime(2026, 3, 1)),
      );
    });

    test('legacy absurd days saturates the limit day instead of wrapping '
        'into the past', () {
      final start = DateTime(2026, 3, 1);
      final today = DateTime(2026, 3, 5);
      final cycles = cyclesStartingAt([start], today: today);
      expect(
        defaultInfertileStartEffectiveDate(
          entries: [entry(start, 9223372036854775807)],
          cycles: cycles,
          today: today,
        ),
        DateOnly.normalize(start),
      );
    });

    test('current cycle after the limit day without a next cycle defaults '
        'to today', () {
      final cycles = cyclesStartingAt([
        DateTime(2026, 3, 1),
      ], today: DateTime(2026, 3, 5));
      expect(
        defaultInfertileStartEffectiveDate(
          entries: [entry(DateTime(2026, 3, 1), 3)],
          cycles: cycles,
          today: DateTime(2026, 3, 5, 9),
        ),
        DateOnly.normalize(DateTime(2026, 3, 5)),
      );
    });

    test('current cycle after the limit day defaults to the next existing '
        'mark-opened cycle start', () {
      final today = DateTime(2026, 3, 5);
      final cycles = cyclesStartingAt([
        DateTime(2026, 3, 1),
        DateTime(2026, 4, 1),
      ], today: today);
      expect(
        defaultInfertileStartEffectiveDate(
          entries: [entry(DateTime(2026, 3, 1), 3)],
          cycles: cycles,
          today: today,
        ),
        DateOnly.normalize(DateTime(2026, 4, 1)),
      );
    });

    test('zero days has no limit day and takes the after-limit fallback', () {
      final today = DateTime(2026, 3, 5);
      final entries = [entry(DateTime(2026, 3, 1), 0)];
      final withNext = cyclesStartingAt([
        DateTime(2026, 3, 1),
        DateTime(2026, 4, 1),
      ], today: today);
      expect(
        defaultInfertileStartEffectiveDate(
          entries: entries,
          cycles: withNext,
          today: today,
        ),
        DateOnly.normalize(DateTime(2026, 4, 1)),
      );

      final withoutNext = cyclesStartingAt([
        DateTime(2026, 3, 1),
      ], today: today);
      expect(
        defaultInfertileStartEffectiveDate(
          entries: entries,
          cycles: withoutNext,
          today: today,
        ),
        DateOnly.normalize(today),
      );
    });
  });

  group('previewInfertileStartCandidate', () {
    final today = DateTime(2026, 5, 10);

    test(
      'mid-cycle date reports the first governing cycle as the next one',
      () {
        final cycles = cyclesStartingAt([
          DateTime(2026, 5, 1),
          DateTime(2026, 6, 1),
        ], today: today);
        final candidate = entry(DateTime(2026, 5, 15), 8);

        final preview = previewInfertileStartCandidate(
          existingEntries: const [],
          candidate: candidate,
          cycles: cycles,
          today: today,
        );

        expect(
          preview.firstGovernedCycleStart,
          DateOnly.normalize(DateTime(2026, 6, 1)),
        );
        expect(preview.governsPastCycles, isFalse);
        expect(preview.hasCycleAtOrAfterEffectiveDate, isTrue);
      },
    );

    test('no existing cycle starts at or after the effective date', () {
      final cycles = cyclesStartingAt([DateTime(2026, 5, 1)], today: today);
      final candidate = entry(DateTime(2026, 5, 15), 8);

      final preview = previewInfertileStartCandidate(
        existingEntries: const [],
        candidate: candidate,
        cycles: cycles,
        today: today,
      );

      expect(preview.firstGovernedCycleStart, isNull);
      expect(preview.governsPastCycles, isFalse);
      expect(preview.hasCycleAtOrAfterEffectiveDate, isFalse);
    });

    test('governing cycles before the current cycle flags past cycles', () {
      final cycles = cyclesStartingAt([
        DateTime(2026, 3, 1),
        DateTime(2026, 4, 1),
        DateTime(2026, 5, 1),
      ], today: today);
      final candidate = entry(DateTime(2026, 3, 1), 8);

      final preview = previewInfertileStartCandidate(
        existingEntries: const [],
        candidate: candidate,
        cycles: cycles,
        today: today,
      );

      expect(
        preview.firstGovernedCycleStart,
        DateOnly.normalize(DateTime(2026, 3, 1)),
      );
      expect(preview.governsPastCycles, isTrue);
    });

    test('governing only the current cycle has no past-cycle warning', () {
      final cycles = cyclesStartingAt([
        DateTime(2026, 3, 1),
        DateTime(2026, 5, 1),
      ], today: today);
      final candidate = entry(DateTime(2026, 5, 1), 8);

      final preview = previewInfertileStartCandidate(
        existingEntries: const [],
        candidate: candidate,
        cycles: cycles,
        today: today,
      );

      expect(
        preview.firstGovernedCycleStart,
        DateOnly.normalize(DateTime(2026, 5, 1)),
      );
      expect(preview.governsPastCycles, isFalse);
    });

    test('a newer existing entry masks the candidate for later cycles', () {
      final cycles = cyclesStartingAt([
        DateTime(2026, 5, 1),
        DateTime(2026, 6, 1),
      ], today: today);
      final candidate = entry(DateTime(2026, 4, 1), 8);
      final newer = entry(DateTime(2026, 4, 10), 4);

      final preview = previewInfertileStartCandidate(
        existingEntries: [newer],
        candidate: candidate,
        cycles: cycles,
        today: today,
      );

      expect(preview.firstGovernedCycleStart, isNull);
      expect(preview.governsPastCycles, isFalse);
      expect(preview.hasCycleAtOrAfterEffectiveDate, isTrue);
    });

    test('moving a past entry off its date warns because the past cycle '
        'loses its coverage', () {
      final cycles = cyclesStartingAt([
        DateTime(2026, 4, 1),
        DateTime(2026, 5, 1),
      ], today: today);
      final candidate = entry(DateTime(2026, 5, 1), 6);
      final oldEntry = entry(DateTime(2026, 4, 1), 8);

      final preview = previewInfertileStartCandidate(
        existingEntries: [oldEntry],
        replacingEffectiveFrom: DateTime(2026, 4, 1),
        candidate: candidate,
        cycles: cycles,
        today: today,
      );

      expect(
        preview.firstGovernedCycleStart,
        DateOnly.normalize(DateTime(2026, 5, 1)),
      );
      expect(
        preview.governsPastCycles,
        isTrue,
        reason: 'the April cycle was governed before the move and is not after',
      );
    });

    test('moving an entry from the current cycle to the next cycle does not '
        'warn about past cycles', () {
      final cycles = cyclesStartingAt([
        DateTime(2026, 5, 1),
        DateTime(2026, 6, 1),
      ], today: today);
      final candidate = entry(DateTime(2026, 6, 1), 6);
      final oldEntry = entry(DateTime(2026, 5, 1), 8);

      final preview = previewInfertileStartCandidate(
        existingEntries: [oldEntry],
        replacingEffectiveFrom: DateTime(2026, 5, 1),
        candidate: candidate,
        cycles: cycles,
        today: today,
      );

      expect(
        preview.firstGovernedCycleStart,
        DateOnly.normalize(DateTime(2026, 6, 1)),
      );
      expect(preview.governsPastCycles, isFalse);
    });

    test('a candidate on an occupied destination date replaces that row', () {
      final cycles = cyclesStartingAt([DateTime(2026, 5, 1)], today: today);
      final candidate = entry(DateTime(2026, 5, 1), 8);
      final existingSameDate = entry(DateTime(2026, 5, 1), 3);

      final preview = previewInfertileStartCandidate(
        existingEntries: [existingSameDate],
        candidate: candidate,
        cycles: cycles,
        today: today,
      );

      expect(
        preview.firstGovernedCycleStart,
        DateOnly.normalize(DateTime(2026, 5, 1)),
      );
    });
  });

  group('RuleSnapshot serialization', () {
    test('tokens round-trip through the vocabularies', () {
      for (final kind in InfertileStartRuleKind.values) {
        expect(tryParseInfertileStartRuleKind(kind.name), kind);
      }
      expect(
        tryParseInfertileStartRuleKind('sixDay'),
        InfertileStartRuleKind.sixDay,
      );
      expect(tryParseInfertileStartRuleKind('unknown'), isNull);
      expect(tryParseInfertileStartRuleKind(null), isNull);
      expect(tryParseInfertileStartRuleKind(1), isNull);
    });

    test('a full snapshot round-trips through JSON', () {
      final snapshot = RuleSnapshot(
        kind: InfertileStartRuleKind.minus20,
        bound: 6,
        evaluatedCycles: 9,
        evaluatedCyclesOutsideApp: 3,
        inAppCompletedCycles: 12,
        observedCyclesOutsideApp: 2,
        shortestCycle: 26,
        earliestFirstHigherDay: 15,
      );

      final json = snapshot.toJson();
      expect(json['rule_kind'], 'minus20');
      expect(json['rule_bound'], 6);
      expect(json['rule_inputs'], {
        'evaluated_cycles': 9,
        'evaluated_cycles_outside_app': 3,
        'in_app_completed_cycles': 12,
        'observed_cycles_outside_app': 2,
        'shortest_cycle': 26,
        'earliest_first_higher_day': 15,
      });
      expect(RuleSnapshot.tryFromJson(json), snapshot);
    });

    test('a legacy snapshot without evaluated_cycles_outside_app parses as '
        'zero', () {
      final parsed = RuleSnapshot.tryFromJson({
        'rule_kind': 'minus20',
        'rule_bound': 6,
        'rule_inputs': {
          'evaluated_cycles': 9,
          'in_app_completed_cycles': 12,
          'observed_cycles_outside_app': 2,
          'shortest_cycle': 26,
        },
      });

      expect(parsed, isNotNull);
      expect(parsed!.evaluatedCycles, 9);
      expect(parsed.evaluatedCyclesOutsideApp, 0);
    });

    test('a legacy memory_basis input is ignored, not a parse failure', () {
      final expected = RuleSnapshot(
        kind: InfertileStartRuleKind.sixDay,
        bound: 6,
        evaluatedCycles: 0,
        inAppCompletedCycles: 0,
        observedCyclesOutsideApp: 0,
      );
      for (final legacyBasis in <Object?>[
        'aboutFourWeeks',
        'aboutThreeWeeks',
        'notGiven',
        'unknown',
        42,
      ]) {
        final parsed = RuleSnapshot.tryFromJson({
          'rule_kind': 'sixDay',
          'rule_bound': 6,
          'rule_inputs': {
            'evaluated_cycles': 0,
            'in_app_completed_cycles': 0,
            'observed_cycles_outside_app': 0,
            'memory_basis': legacyBasis,
          },
        });
        expect(parsed, expected, reason: 'legacy memory_basis $legacyBasis');
      }
    });

    test('equality includes evaluatedCyclesOutsideApp', () {
      RuleSnapshot snapshot(int outside) => RuleSnapshot(
        kind: InfertileStartRuleKind.doring,
        bound: 5,
        evaluatedCycles: 11,
        evaluatedCyclesOutsideApp: outside,
        inAppCompletedCycles: 11,
        observedCyclesOutsideApp: 0,
        earliestFirstHigherDay: 13,
      );

      expect(snapshot(1), snapshot(1));
      expect(snapshot(1), isNot(snapshot(0)));
    });

    test('a not-established snapshot round-trips without a bound', () {
      final snapshot = RuleSnapshot(
        kind: InfertileStartRuleKind.notEstablished,
        bound: null,
        evaluatedCycles: 0,
        inAppCompletedCycles: 0,
        observedCyclesOutsideApp: 0,
      );

      final json = snapshot.toJson();
      expect(json.containsKey('rule_bound'), isFalse);
      expect(RuleSnapshot.tryFromJson(json), snapshot);
    });

    test('malformed snapshots parse to null', () {
      expect(RuleSnapshot.tryFromJson(null), isNull);
      expect(RuleSnapshot.tryFromJson(const {}), isNull);
      expect(RuleSnapshot.tryFromJson({'rule_kind': 'bogus'}), isNull);
      expect(
        RuleSnapshot.tryFromJson({'rule_kind': 'sixDay', 'rule_bound': -1}),
        isNull,
      );
      expect(
        RuleSnapshot.tryFromJson({'rule_kind': 'sixDay', 'rule_bound': '6'}),
        isNull,
      );
      expect(
        RuleSnapshot.tryFromJson({
          'rule_kind': 'sixDay',
          'rule_inputs': 'junk',
        }),
        isNull,
      );
      expect(
        RuleSnapshot.tryFromJson({
          'rule_kind': 'sixDay',
          'rule_inputs': {'evaluated_cycles': -3},
        }),
        isNull,
      );
      expect(
        RuleSnapshot.tryFromJson({
          'rule_kind': 'sixDay',
          'rule_inputs': {'evaluated_cycles_outside_app': -1},
        }),
        isNull,
      );
      expect(
        RuleSnapshot.tryFromJson({
          'rule_kind': 'sixDay',
          'rule_inputs': {'evaluated_cycles_outside_app': '2'},
        }),
        isNull,
      );
      expect(
        RuleSnapshot.tryFromJson({
          'rule_kind': 'sixDay',
          'rule_inputs': {'shortest_cycle': 0},
        }),
        isNull,
      );
    });
  });

  group('validation and import bounds', () {
    test('the shared days validator accepts the inclusive 0..400 bound', () {
      expect(isValidInfertileStartDays(0), isTrue);
      expect(isValidInfertileStartDays(maxInfertileStartDays), isTrue);
      expect(isValidInfertileStartDays(-1), isFalse);
      expect(isValidInfertileStartDays(maxInfertileStartDays + 1), isFalse);
    });

    test('legacy stored rows with huge days stay readable and their limit '
        'geometry saturates safely', () {
      final hugeEntry = InfertileStartEntry(
        effectiveFrom: DateTime.utc(2026, 3, 1),
        days: 9223372036854775807,
      );
      final geometry = resolveInfertileStartLimitGeometry(
        cycleStart: DateTime.utc(2026, 3, 1),
        cycleEnd: DateTime.utc(2026, 3, 10),
        days: hugeEntry.days,
        isTrailing: false,
        today: DateTime.utc(2026, 4, 1),
      );
      expect(
        DateOnly.sameDay(geometry.lineEndDay, DateTime.utc(2026, 3, 10)),
        isTrue,
      );
      expect(geometry.clampedToCycleEnd, isTrue);
      expect(geometry.hasVerticalTick, isTrue);
    });

    test('import rejects days above the realistic maximum and accepts the '
        'boundary', () {
      final boundary = tryInfertileStartEntryFromExport({
        'effective_from': '2026-03-01',
        'days': 400,
      });
      expect(boundary, isNotNull);
      expect(boundary!.days, 400);

      for (final days in [401, 1 << 40, 9223372036854775807]) {
        expect(
          tryInfertileStartEntryFromExport({
            'effective_from': '2026-03-01',
            'days': days,
          }),
          isNull,
          reason: 'days $days must be rejected before date arithmetic',
        );
      }
    });
  });

  group('past-cycle preview comparison', () {
    List<Cycle> cycles() => cyclesStartingAt([
      DateTime(2026, 1, 1),
      DateTime(2026, 1, 29),
    ], today: DateTime(2026, 2, 10));

    test('a differing stored rule snapshot on an unchanged past entry is not '
        'a past-cycle change', () {
      final existing = entry(
        DateTime(2026, 1, 1),
        6,
        ruleAtEntry: previewSnapshot(),
      );
      final candidate = entry(DateTime(2026, 1, 1), 6);

      final preview = previewInfertileStartCandidate(
        existingEntries: [existing],
        candidate: candidate,
        replacingEffectiveFrom: existing.effectiveFrom,
        cycles: cycles(),
        today: DateTime(2026, 2, 10),
      );

      expect(preview.governsPastCycles, isFalse);
    });

    test('a note-only change on a past entry is a past-cycle change', () {
      final existing = entry(
        DateTime(2026, 1, 1),
        6,
        ruleAtEntry: previewSnapshot(),
      );
      final candidate = entry(DateTime(2026, 1, 1), 6, note: 'Neu');

      final preview = previewInfertileStartCandidate(
        existingEntries: [existing],
        candidate: candidate,
        replacingEffectiveFrom: existing.effectiveFrom,
        cycles: cycles(),
        today: DateTime(2026, 2, 10),
      );

      expect(preview.governsPastCycles, isTrue);
    });
  });
}
