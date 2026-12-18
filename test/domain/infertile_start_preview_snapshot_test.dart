// Past-cycle preview comparison ignores the informational rule snapshot and
// tracks the fields that change past cycle rendering (date, days, note).
import 'package:cycle_app/domain/cycle_grouping.dart';
import 'package:cycle_app/domain/infertile_start.dart';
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

RuleSnapshot snapshot() => const RuleSnapshot(
  kind: InfertileStartRuleKind.doring,
  bound: 5,
  evaluatedCycles: 14,
  inAppCompletedCycles: 16,
  observedCyclesOutsideApp: 0,
  earliestFirstHigherDay: 13,
);

List<Cycle> cycles() => groupIntoCycles(const <DailyEntry>[], [
  CycleMark(date: DateTime(2026, 1, 1), type: CycleMarkTypes.cycleStart),
  CycleMark(date: DateTime(2026, 1, 29), type: CycleMarkTypes.cycleStart),
], today: DateTime(2026, 2, 10));

void main() {
  test('a differing stored rule snapshot on an unchanged past entry is not '
      'a past-cycle change', () {
    final existing = entry(DateTime(2026, 1, 1), 6, ruleAtEntry: snapshot());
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
    final existing = entry(DateTime(2026, 1, 1), 6, ruleAtEntry: snapshot());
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
}
