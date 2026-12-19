// Decodes one export-document entry row into the domain model shared by the
// JSON import path and the offboarding converters.

import 'cervix.dart';
import 'custom_marks.dart';
import 'export_import.dart';
import 'models.dart';
import 'mucus.dart';

/// Row map -> [DailyEntry], or null when structurally invalid (bad date,
/// unknown/missing bleeding value, ...) — the exact gates the merge planner
/// applies, so a counted row is always written. Coercible fields are nulled
/// (or collapsed to their neutral value), NEVER row killers:
/// out-of-vocabulary / non-string mucus_sign and mucus_quality tokens
/// collapse to null here, a quality token without an S sign keeps the row
/// with its quality nulled (both via the shared mucus parse helpers + the
/// pair sanitize rule, lib/domain/mucus.dart), an out-of-vocabulary
/// cervix token collapses to null (lib/domain/cervix.dart helpers), and an
/// out-of-range `sex_timings`, `sex_contraception_timings` or
/// `temp_disturbances` mask collapses to 0. A
/// `custom_marks` value that is neither the label-keyed object nor a JSON
/// string of one collapses to the empty map
/// (lib/domain/custom_marks.dart).
///
/// Old-document translation (v1–4 documents): `exclude_illness` maps onto
/// the kr bit (8), `exclude_alcohol` onto the alk bit (4) — OR-combined
/// with the v5 `temp_disturbances` field when one is present. The other
/// two keys (`exclude_travel` / `exclude_other`) leave NO mask bit (no
/// equivalent flag exists; their analysis effect is the DERIVED mark,
/// written by the import transaction). `mood` / `desire` keys are dropped
/// (the row stays valid, notes untouched) — and the `profile_id` /
/// `profiles` keys are simply never read.
DailyEntry? tryDailyEntryFromExport(Map<String, Object?> row) {
  final day = row['date'] is String
      ? tryParseIsoDay(row['date'] as String)
      : null;
  if (day == null) return null;

  // Shared vocabulary helper (models.dart) — the SAME function the planner
  // validates bleeding with; a planner-local duplicate is exactly what let
  // counted and written rows diverge before.
  final bleeding = tryParseBleeding(row['bleeding']);
  if (bleeding == null) return null;

  // The (sign, quality) pair from foreign data through the shared helpers,
  // then the quality-requires-S rule: the only state DailyEntry can
  // legally construct.
  final mucus = sanitizeMucusPair(
    sign: tryParseMucusSign(row['mucus_sign']),
    quality: tryParseMucusQuality(row['mucus_quality']),
  );

  final bbt = row['bbt_c'];
  bool flag(Object? key) => row[key] == true;

  // Coercible field: broken or absent time tokens collapse to null (v1
  // documents omit the field entirely).
  final measuredAtMinutes = tryParseMeasuredAtMinutes(
    row['measured_at_minutes'],
  );

  // The raw disturbance mask: an int within the 0..15 TempDisturbance
  // vocabulary is taken verbatim; anything else — a missing key (older
  // documents predate the field), a non-int, an out-of-range value —
  // collapses to 0 ("no disturbance"), never a row killer (same principle
  // as mucus). The old-document exclude_* keys contribute their bits on
  // top (illness → kr, alcohol → alk) — see the doc comment above.
  final mask =
      tryParseTempDisturbances(row['temp_disturbances']) |
      (flag('exclude_illness') ? TempDisturbance.kr.bit : 0) |
      (flag('exclude_alcohol') ? TempDisturbance.alk.bit : 0);

  // Both sex timing masks: an int inside 0..7 is taken verbatim; a missing
  // key, non-int or out-of-range value collapses to 0 — never a row killer.
  // The masks are independent: overlap with sex_timings stays as both bits.
  // The ≤(redefined-v4) boolean `sex` flag is deliberately NOT read: it has
  // no mask identity.
  int sexMask(Object? raw) => raw is int && raw >= 0 && raw <= 7 ? raw : 0;
  final sexTimings = sexMask(row['sex_timings']);
  final sexContraceptionTimings = sexMask(row['sex_contraception_timings']);

  final rawMarks = row['custom_marks'];
  final customMarks = rawMarks is String
      ? tryParseCustomMarks(rawMarks)
      : customMarksFromDecoded(rawMarks);

  try {
    return DailyEntry(
      date: day,
      bbtC: bbt is num ? bbt.toDouble() : null,
      measuredAtMinutes: measuredAtMinutes,
      bleeding: bleeding,
      tempDisturbances: mask,
      mucusSign: mucus.sign,
      mucusQuality: mucus.quality,
      // Muttermund options through the shared vocabulary helpers
      // (lib/domain/cervix.dart): out-of-vocabulary / non-string tokens
      // collapse to null — NEVER row killers, same principle as mucus.
      cervixPosition: tryParseCervixPosition(row['cervix_position']),
      cervixOpening: tryParseCervixOpening(row['cervix_opening']),
      cervixFirmness: tryParseCervixFirmness(row['cervix_firmness']),
      sexTimings: sexTimings,
      sexContraceptionTimings: sexContraceptionTimings,
      // The generic `pain` flag of ≤v3 documents is deliberately NOT read
      // here: it has no B/M identity, so the flag is dropped while the row
      // itself stays valid. The dropped `mood` / `desire` keys are never
      // read either.
      painBreast: flag('pain_breast'),
      painMittelschmerz: flag('pain_mittelschmerz'),
      customMarks: customMarks,
      notes: row['notes'] is String ? row['notes'] as String : null,
    );
  } on AssertionError {
    return null; // e.g. an out-of-scale value smuggled in another field
  }
}
