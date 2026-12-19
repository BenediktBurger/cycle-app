// Effective-dated history for "Unfruchtbare Zeit am Zyklusanfang". Pure Dart.

import 'cycle_grouping.dart';
import 'date_only.dart';

/// Realistic upper bound for user-entered infertile-start days. Inputs and
/// imports above it are rejected; legacy stored rows stay readable (the
/// glyph/PDF arithmetic saturates instead of overflowing).
const int maxInfertileStartDays = 400;

bool isValidInfertileStartDays(int days) =>
    days >= 0 && days <= maxInfertileStartDays;

/// The nominal limit day `cycleStart + days - 1`; absurd legacy values
/// saturate so date arithmetic stays safe.
DateTime infertileStartLimitDay(DateTime cycleStart, int days) {
  assert(days > 0);
  final offset = days - 1;
  final safeOffset = offset > maxInfertileStartDays
      ? maxInfertileStartDays
      : offset;
  return DateOnly.addDays(cycleStart, safeOffset);
}

/// Input bound for the optional note; the full stored note remains readable
/// in app history while paper output truncates the display.
const int maxInfertileStartNoteLength = 200;

/// The rule that produced a stored suggestion bound.
enum InfertileStartRuleKind {
  doring,
  minus20,

  /// Legacy stored/exported token; new rule evaluations never produce it.
  sixDay,
  notEstablished,
}

InfertileStartRuleKind? tryParseInfertileStartRuleKind(Object? raw) {
  if (raw is! String) return null;
  return InfertileStartRuleKind.values.asNameMap()[raw];
}

/// The rule inputs and result recorded when an entry was saved, so history
/// can show what was known at that time.
final class RuleSnapshot {
  const RuleSnapshot({
    required this.kind,
    required this.bound,
    required this.evaluatedCycles,
    this.evaluatedCyclesOutsideApp = 0,
    required this.inAppCompletedCycles,
    required this.observedCyclesOutsideApp,
    this.shortestCycle,
    this.earliestFirstHigherDay,
  });

  final InfertileStartRuleKind kind;
  final int? bound;
  final int evaluatedCycles;
  final int evaluatedCyclesOutsideApp;
  final int inAppCompletedCycles;
  final int observedCyclesOutsideApp;
  final int? shortestCycle;
  final int? earliestFirstHigherDay;

  Map<String, Object?> toJson() => {
    'rule_kind': kind.name,
    if (bound != null) 'rule_bound': bound,
    'rule_inputs': {
      'evaluated_cycles': evaluatedCycles,
      'evaluated_cycles_outside_app': evaluatedCyclesOutsideApp,
      'in_app_completed_cycles': inAppCompletedCycles,
      'observed_cycles_outside_app': observedCyclesOutsideApp,
      if (shortestCycle != null) 'shortest_cycle': shortestCycle,
      if (earliestFirstHigherDay != null)
        'earliest_first_higher_day': earliestFirstHigherDay,
    },
  };

  static RuleSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final kind = tryParseInfertileStartRuleKind(raw['rule_kind']);
    if (kind == null) return null;
    final boundRaw = raw['rule_bound'];
    if (boundRaw != null && (boundRaw is! int || boundRaw < 0)) return null;
    final inputsRaw = raw['rule_inputs'];
    final Map<Object?, Object?> inputs;
    if (inputsRaw == null) {
      inputs = const {};
    } else if (inputsRaw is Map) {
      inputs = inputsRaw;
    } else {
      return null;
    }
    final evaluatedCycles = _parseCount(inputs['evaluated_cycles']);
    final evaluatedCyclesOutsideApp = _parseCount(
      inputs['evaluated_cycles_outside_app'],
    );
    final inAppCompletedCycles = _parseCount(inputs['in_app_completed_cycles']);
    final observedCyclesOutsideApp = _parseCount(
      inputs['observed_cycles_outside_app'],
    );
    if (evaluatedCycles == null ||
        evaluatedCyclesOutsideApp == null ||
        inAppCompletedCycles == null ||
        observedCyclesOutsideApp == null) {
      return null;
    }
    final shortestCycle = _parseOptionalPositiveInt(inputs['shortest_cycle']);
    final earliestFirstHigherDay = _parseOptionalPositiveInt(
      inputs['earliest_first_higher_day'],
    );
    if (!shortestCycle.ok || !earliestFirstHigherDay.ok) return null;
    return RuleSnapshot(
      kind: kind,
      bound: boundRaw as int?,
      evaluatedCycles: evaluatedCycles,
      evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
      inAppCompletedCycles: inAppCompletedCycles,
      observedCyclesOutsideApp: observedCyclesOutsideApp,
      shortestCycle: shortestCycle.value,
      earliestFirstHigherDay: earliestFirstHigherDay.value,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RuleSnapshot &&
      other.kind == kind &&
      other.bound == bound &&
      other.evaluatedCycles == evaluatedCycles &&
      other.evaluatedCyclesOutsideApp == evaluatedCyclesOutsideApp &&
      other.inAppCompletedCycles == inAppCompletedCycles &&
      other.observedCyclesOutsideApp == observedCyclesOutsideApp &&
      other.shortestCycle == shortestCycle &&
      other.earliestFirstHigherDay == earliestFirstHigherDay;

  @override
  int get hashCode => Object.hash(
    kind,
    bound,
    evaluatedCycles,
    evaluatedCyclesOutsideApp,
    inAppCompletedCycles,
    observedCyclesOutsideApp,
    shortestCycle,
    earliestFirstHigherDay,
  );
}

int? _parseCount(Object? raw) {
  if (raw == null) return 0;
  if (raw is! int || raw < 0) return null;
  return raw;
}

({bool ok, int? value}) _parseOptionalPositiveInt(Object? raw) {
  if (raw == null) return (ok: true, value: null);
  if (raw is int && raw >= 1) return (ok: true, value: raw);
  return (ok: false, value: null);
}

/// The shared note rule: blank becomes null, surrounding whitespace is
/// trimmed.
String? normalizeInfertileStartNote(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// One effective-dated user value: from [effectiveFrom] on, [days] applies
/// to cycles whose start date is at or after that day.
final class InfertileStartEntry {
  InfertileStartEntry({
    required DateTime effectiveFrom,
    required this.days,
    String? note,
    this.ruleAtEntry,
  }) : effectiveFrom = DateOnly.normalize(effectiveFrom),
       note = normalizeInfertileStartNote(note),
       assert(days >= 0, 'days must be >= 0, got $days');

  /// UTC-midnight calendar day (DateOnly convention).
  final DateTime effectiveFrom;

  final int days;

  final String? note;

  final RuleSnapshot? ruleAtEntry;

  @override
  bool operator ==(Object other) =>
      other is InfertileStartEntry &&
      DateOnly.sameDay(effectiveFrom, other.effectiveFrom) &&
      other.days == days &&
      other.note == note &&
      other.ruleAtEntry == ruleAtEntry;

  @override
  int get hashCode =>
      Object.hash(DateOnly.normalize(effectiveFrom), days, note, ruleAtEntry);
}

/// The entry in effect for a cycle starting on [cycleStart]: the latest
/// entry whose effective date is at or before the cycle start. Null when no
/// entry applies yet.
InfertileStartEntry? effectiveInfertileStartEntry(
  List<InfertileStartEntry>? entries,
  DateTime cycleStart,
) {
  if (entries == null || entries.isEmpty) return null;
  final start = DateOnly.normalize(cycleStart);
  InfertileStartEntry? effective;
  for (final entry in entries) {
    final day = DateOnly.normalize(entry.effectiveFrom);
    if (day.isAfter(start)) continue;
    if (effective == null ||
        day.isAfter(DateOnly.normalize(effective.effectiveFrom))) {
      effective = entry;
    }
  }
  return effective;
}

/// The entry set after writing [candidate], mirroring the storage write
/// semantics: an edited row's old date is removed, and a candidate on an
/// occupied date replaces that date's row.
List<InfertileStartEntry> applyInfertileStartCandidate(
  List<InfertileStartEntry> entries, {
  DateTime? replacingEffectiveFrom,
  required InfertileStartEntry candidate,
}) {
  final oldDay = replacingEffectiveFrom == null
      ? null
      : DateOnly.normalize(replacingEffectiveFrom);
  final result = <InfertileStartEntry>[];
  for (final entry in entries) {
    final day = DateOnly.normalize(entry.effectiveFrom);
    if (oldDay != null && day == oldDay) continue;
    if (day == candidate.effectiveFrom) continue;
    result.add(entry);
  }
  result.add(candidate);
  result.sort((a, b) => DateOnly.daysBetween(a.effectiveFrom, b.effectiveFrom));
  return List.unmodifiable(result);
}

/// The default effective date for the add/edit dialog: the current cycle's
/// start while its limit day is still ahead (or no entry governs it), else
/// the next mark-opened cycle's start, or today when none exists yet.
DateTime defaultInfertileStartEffectiveDate({
  required List<InfertileStartEntry> entries,
  required List<Cycle> cycles,
  required DateTime today,
}) {
  final todayDay = DateOnly.normalize(today);
  final current = currentMarkOpenedCycle(cycles, todayDay);
  if (current == null) return todayDay;
  final currentStart = DateOnly.normalize(current.startDate);
  final effective = effectiveInfertileStartEntry(entries, currentStart);
  if (effective == null) return currentStart;
  if (effective.days > 0) {
    final limitDay = infertileStartLimitDay(currentStart, effective.days);
    if (!todayDay.isAfter(limitDay)) return currentStart;
  }
  return _nextMarkOpenedCycleStart(cycles, currentStart) ?? todayDay;
}

/// What a candidate entry would do to the existing mark-opened cycles.
final class InfertileStartPreview {
  const InfertileStartPreview({
    required this.firstGovernedCycleStart,
    required this.governsPastCycles,
    required this.hasCycleAtOrAfterEffectiveDate,
  });

  /// Start date of the earliest existing mark-opened cycle the candidate
  /// resolves for, or null when it currently governs none.
  final DateTime? firstGovernedCycleStart;

  /// True when the candidate changes the effective date, days or note for a
  /// cycle before the current cycle or for a cycle that ended before today.
  final bool governsPastCycles;

  /// False when no existing mark-opened cycle starts at or after the
  /// candidate's effective date yet (the candidate would govern the next
  /// cycle once it exists).
  final bool hasCycleAtOrAfterEffectiveDate;
}

InfertileStartPreview previewInfertileStartCandidate({
  required List<InfertileStartEntry> existingEntries,
  required InfertileStartEntry candidate,
  DateTime? replacingEffectiveFrom,
  required List<Cycle> cycles,
  required DateTime today,
}) {
  final candidateSet = applyInfertileStartCandidate(
    existingEntries,
    replacingEffectiveFrom: replacingEffectiveFrom,
    candidate: candidate,
  );
  final todayDay = DateOnly.normalize(today);
  final markOpened = [
    for (final cycle in cycles)
      if (cycle.startsAtMark) cycle,
  ]..sort((a, b) => DateOnly.daysBetween(a.startDate, b.startDate));
  final current = currentMarkOpenedCycle(markOpened, todayDay);
  final currentStart = current == null
      ? null
      : DateOnly.normalize(current.startDate);

  DateTime? firstGoverned;
  var governsPast = false;
  var hasCycleAtOrAfterEffectiveDate = false;
  for (final cycle in markOpened) {
    final start = DateOnly.normalize(cycle.startDate);
    if (!start.isBefore(candidate.effectiveFrom)) {
      hasCycleAtOrAfterEffectiveDate = true;
    }
    final endedBeforeToday = DateOnly.normalize(
      cycle.endDate,
    ).isBefore(todayDay);
    final beforeCurrent = currentStart != null && start.isBefore(currentStart);
    final effective = effectiveInfertileStartEntry(candidateSet, start);
    final before = effectiveInfertileStartEntry(existingEntries, start);
    if ((endedBeforeToday || beforeCurrent) &&
        !_samePastCycleEntry(before, effective)) {
      governsPast = true;
    }
    if (!identical(effective, candidate)) continue;
    firstGoverned ??= start;
  }
  return InfertileStartPreview(
    firstGovernedCycleStart: firstGoverned,
    governsPastCycles: governsPast,
    hasCycleAtOrAfterEffectiveDate: hasCycleAtOrAfterEffectiveDate,
  );
}

bool _samePastCycleEntry(InfertileStartEntry? a, InfertileStartEntry? b) {
  if (a == null || b == null) return a == b;
  return DateOnly.sameDay(a.effectiveFrom, b.effectiveFrom) &&
      a.days == b.days &&
      a.note == b.note;
}

/// The latest mark-opened cycle whose start is at or before [today].
Cycle? currentMarkOpenedCycle(List<Cycle> cycles, DateTime today) {
  final todayDay = DateOnly.normalize(today);
  Cycle? current;
  for (final cycle in cycles) {
    if (!cycle.startsAtMark) continue;
    final start = DateOnly.normalize(cycle.startDate);
    if (start.isAfter(todayDay)) continue;
    if (current == null ||
        start.isAfter(DateOnly.normalize(current.startDate))) {
      current = cycle;
    }
  }
  return current;
}

DateTime? _nextMarkOpenedCycleStart(List<Cycle> cycles, DateTime after) {
  DateTime? next;
  for (final cycle in cycles) {
    if (!cycle.startsAtMark) continue;
    final start = DateOnly.normalize(cycle.startDate);
    if (!start.isAfter(after)) continue;
    if (next == null || start.isBefore(next)) next = start;
  }
  return next;
}
