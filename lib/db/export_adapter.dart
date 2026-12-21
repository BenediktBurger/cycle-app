// Drift <-> export JSON adapter: converts rows of the database into the
// generic export maps understood by lib/domain/export_import.dart and
// executes that module's import plan against the DAOs.
//
// Import semantics (per the merge policy over there):
//  - entries: full replace of a day via EntriesDao.upsertDaily for rows whose
//    day key exists on-device; inserts otherwise; structurally invalid rows
//    are skipped and counted.
//  - marks: added idempotently via MarksDao.addMark (existing ones skipped).
//  - method snapshots: overwritten day-keyed via
//    MeasurementMethodsDao.upsertByDate (the entries merge rule); rows the
//    shared helper tryMethodSnapshotFromExport rejects are skipped and
//    counted (a foreign `method` token cannot pass the NOT NULL CHECK —
//    no coercion exists to tolerate).
//  - infertile-start entries: overwritten by effective day via
//    InfertileStartEntriesDao.upsertByDate (the entries merge rule); rows
//    rejected by the shared helper tryInfertileStartEntryFromExport are
//    skipped and counted.
//  - custom category definitions: name-keyed merge into the definitions row
//    the device holds — a colliding name keeps its stored position and
//    unions its labels, the document's visibility wins, unknown names
//    append. The row is rewritten inside the transaction (canonical
//    CustomCategory JSON, the shape persistCustomCategories writes) only
//    when the merged list differs from the stored one; an unchanged merge —
//    and a document without the key — leaves the row untouched.
//  - old documents (v1–4) carry profile keys (`profile_id` on every row, a
//    root `profiles` list): both are ACCEPTED and IGNORED — rows merge by
//    day / (day, mark_type), never by profile. The shared export-row decoder
//    translates `exclude_illness`/`exclude_alcohol` into the
//    temp_disturbances mask bits; any of the four true derives an
//    ignoreTemperature mark (author 'import') here for that day, preserving
//    the old interrupted-day analysis semantics. The derived marks are
//    written inside the import transaction (idempotently, like the
//    document's own marks); they are not part of the planner's counts.

import 'dart:convert';

import '../domain/custom_categories.dart';
import '../domain/custom_marks.dart';
import '../domain/export_import.dart';
import '../domain/export_row.dart';
import '../domain/marks.dart';
import 'cycle_database.dart';
import 'mappers.dart';

/// Wraps an unexpected error raised while the import transaction was
/// running (constraint failures, storage errors, ...). The transaction has
/// rolled back by then, so NO part of the import reached the database; the
/// UI shows one localized failure message instead of a crash.
final class ImportFailedException implements Exception {
  ImportFailedException(this.cause);

  /// The original error thrown inside the transaction.
  final Object cause;

  @override
  String toString() => 'ImportFailedException: $cause';
}

// --- export (rows -> ExportBlob -> JSON string) ---------------------------

/// Collects every table of [db] into the export document (profile-free:
/// the v5 document carries no profile keys anywhere). The methods list
/// rides through the shared writer's only-when-non-empty emission
/// (buildExportJson), so snapshot-free documents keep the four-key shape.
Future<ExportBlob> exportDatabaseToBlob(CycleDatabase db) async {
  final entries = await db.entriesDao.allEntries();
  final marks = await db.marksDao.allMarks();
  final methodSnapshots = [
    for (final m in await db.measurementMethodsDao.allSnapshots())
      // The shared mapping parses the route token through
      // tryParseMeasurementRoute — a corrupt stored token fails loudly
      // instead of exporting a value no reader can parse back.
      measurementSnapshotFromDrift(m),
  ];
  final infertileStarts = [
    for (final e in await db.infertileStartEntriesDao.allEntries())
      infertileStartEntryFromDrift(e),
  ];

  return ExportBlob(
    exportedAt: DateTime.now(),
    // The literal key mirrors SettingKeys.customDiaryCategories
    // (settings_store.dart is not importable here: the host smoke scripts
    // run this file on the plain Dart VM).
    customCategories: _storedCategoryRows(
      await db.settingsDao.readValue('customDiaryCategories'),
    ),
    entries: [
      for (final e in entries)
        {
          // The day itself — the one key every row carries.
          'date': formatIsoDay(e.date),
          // Sparse shape: every key whose value equals that field's neutral
          // (not-recorded/not-observed) value is OMITTED — the reader
          // treats a missing key as the neutral default (missing `bleeding`
          // = none; see the document shape in lib/domain/export_import.dart
          // and its schema-version note). Documents that carry all keys —
          // old ones and hand-built full maps — stay valid inputs.
          if (e.bbtC != null) 'bbt_c': e.bbtC,
          // The measurement time is metadata of the temperature (see
          // DailyEntry.measuredAtMinutes): a document never carries a time
          // without its temperature, and the time rides only when actually
          // recorded. The copy here normalizes on top of the constructor
          // rule so legacy rows (written before the rule, e.g. by an older
          // app version) export clean too — the export → import round trip
          // is idempotent.
          if (e.bbtC != null && e.measuredAtMinutes != null)
            'measured_at_minutes': e.measuredAtMinutes,
          if (e.bleeding.level != 0) 'bleeding': e.bleeding.level,
          if (e.tempDisturbances != 0) 'temp_disturbances': e.tempDisturbances,
          if (e.mucusSign != null) 'mucus_sign': e.mucusSign,
          if (e.mucusQuality != null) 'mucus_quality': e.mucusQuality,
          if (e.cervixPosition != null) 'cervix_position': e.cervixPosition,
          if (e.cervixOpening != null) 'cervix_opening': e.cervixOpening,
          if (e.cervixFirmness != null) 'cervix_firmness': e.cervixFirmness,
          if (e.painBreast) 'pain_breast': true,
          if (e.painMittelschmerz) 'pain_mittelschmerz': true,
          if (e.sexTimings != 0) 'sex_timings': e.sexTimings,
          if (e.sexContraceptionTimings != 0)
            'sex_contraception_timings': e.sexContraceptionTimings,
          // The stored column string decoded through the shared parser
          // (lib/domain/custom_marks.dart): the document carries the day's
          // marks as a label-keyed JSON object, not the raw column text. A
          // marks-free day — and a corrupt column collapsing to the
          // empty map — emits no key.
          if (tryParseCustomMarks(e.customMarks) case final marks
              when marks.isNotEmpty)
            'custom_marks': marks,
          if (e.notes != null) 'notes': e.notes,
        },
    ],
    marks: [
      for (final m in marks)
        {
          'entry_date': formatIsoDay(m.entryDate),
          'mark_type': m.markType,
          'author': m.author,
        },
    ],
    // Sparse row shape (like entries): no key for a null thermometer.
    methods: [
      for (final s in methodSnapshots)
        {
          'date': formatIsoDay(s.date),
          'method': s.route.name,
          if (s.thermometer != null) 'thermometer': s.thermometer,
        },
    ],
    infertileStarts: [
      for (final entry in infertileStarts)
        infertileStartEntryToExportRow(entry),
    ],
  );
}

/// Convenience: full pretty-printed JSON string, ready for
/// clipboard/download and re-import.
Future<String> exportDatabaseToJson(CycleDatabase db) =>
    exportDatabaseToBlob(db).then(buildExportJson);

// --- import (JSON string -> ExportBlob -> plan -> writes) -----------------

/// Validates the document with [parseExportJson] and COUNTS the import plan
/// against the current database state (no writes) — the count behind the
/// import dialogs' overwrite preview (the dialogs recompute it on every
/// text edit, before the user applies). The stored category definitions are
/// part of that state, so the preview shows the same merged list the apply
/// writes.
Future<ImportSummary> planDatabaseImport(CycleDatabase db, String raw) async {
  final doc = parseExportJson(raw);
  final existing = await _existingKeys(db);
  return planMerge(
    doc,
    existingEntryKeys: existing.entryKeys,
    existingMarkKeys: existing.markKeys,
    existingMethodKeys: existing.methodKeys,
    existingInfertileStartKeys: existing.infertileStartKeys,
    existingCustomCategories: existing.customCategories,
  );
}

/// Parses, plans and writes the import into [db]; returns the executed
/// counts for the confirmation text plus the merged custom category
/// definitions for the UI's in-session provider update.
///
/// The write phase runs in ONE transaction: a failure mid-way rolls
/// everything back. Structural validity was already checked by the plan;
/// per-row failures inside the transaction are not expected — any thrown
/// error aborts the whole import instead of leaving half-imported data.
///
/// Errors around the transaction: a [FormatException] rethrows as-is (the
/// document itself is invalid); everything else is wrapped into an
/// [ImportFailedException] so callers can show ONE failure state without
/// leaking driver internals as an app crash.
Future<ImportSummary> importJsonToDatabase(CycleDatabase db, String raw) async {
  try {
    return await db.transaction(() async {
      final doc = parseExportJson(raw);
      final existing = await _existingKeys(db);
      final summary = planMerge(
        doc,
        existingEntryKeys: existing.entryKeys,
        existingMarkKeys: existing.markKeys,
        existingMethodKeys: existing.methodKeys,
        existingInfertileStartKeys: existing.infertileStartKeys,
        existingCustomCategories: existing.customCategories,
      );

      // 1) Entries in document order. Duplicate same-day keys inside the
      //    document were counted and excluded by the merge plan; the FIRST
      //    occurrence of a key wins (this also collapses old multi-profile
      //    rows that differed only by profile_id — the key is the day).
      //    The seen key is added ONLY for structurally valid rows (exactly
      //    like the merge planner counts: an invalid row never consumes a
      //    key, so
      //    a later valid row for the same day still writes) — counted ==
      //    written.
      final excludedDays = <String>{};
      final seenEntryKeys = <String>{};
      for (final row in doc.entries) {
        final entry = tryDailyEntryFromExport(row);
        if (entry == null) continue;
        final key = formatIsoDay(entry.date);
        if (!seenEntryKeys.add(key)) continue; // duplicate: first wins
        await db.entriesDao.upsertDaily(entry);

        // Old-document translation: any of the four exclude_* keys derives
        // the analysis-exclusion mark for that day (author 'import') — the
        // raw-data side of the translation (illness/alcohol mask bits)
        // already happened inside tryDailyEntryFromExport.
        if (_oldDocExcluded(row)) {
          final day = formatIsoDay(entry.date);
          excludedDays.add(day);
        }
      }

      // 2) Marks idempotently (addMark skips existing ones silently). The
      //    document's own ignoreTemperature rows suppress the derived
      //    ones for the same day (no duplicates, no double marks).
      final documentExcludedDays = {
        for (final row in doc.marks)
          if (row['mark_type'] == CycleMarkTypes.ignoreTemperature &&
              row['entry_date'] is String)
            row['entry_date']! as String,
      };
      for (final day in excludedDays) {
        if (documentExcludedDays.contains(day)) continue;
        await db.marksDao.addMark(
          tryParseIsoDay(day)!,
          CycleMarkTypes.ignoreTemperature,
          author: 'import',
        );
      }
      for (final row in doc.marks) {
        final day = row['entry_date'] is String
            ? tryParseIsoDay(row['entry_date'] as String)
            : null;
        final type = row['mark_type'];
        final authority = row['author'];
        if (day == null || type is! String || type.isEmpty) {
          continue;
        }
        await db.marksDao.addMark(
          day,
          type,
          author: authority is String && authority.isNotEmpty
              ? authority
              : 'user',
        );
      }

      // 3) Method snapshots in document order, day-keyed overwrite (the
      //    entries merge rule). The duplicate counting/exclusion and the
      //    row gate are the planner's (tryMethodSnapshotFromExport is the
      //    shared helper) — the seen key again only for valid rows, so
      //    counted == written.
      final seenMethodKeys = <String>{};
      for (final row in doc.methods) {
        final snapshot = tryMethodSnapshotFromExport(row);
        if (snapshot == null) continue;
        if (!seenMethodKeys.add(importMethodKey(formatIsoDay(snapshot.date)))) {
          continue; // duplicate: first wins
        }
        await db.measurementMethodsDao.upsertByDate(
          date: snapshot.date,
          route: snapshot.route,
          thermometer: snapshot.thermometer,
        );
      }

      // 4) Infertile-start entries in document order, effective-day-keyed
      //    overwrite. The shared helper is the same row gate as the planner;
      //    the seen key only consumes valid rows so counted == written.
      final seenInfertileStartKeys = <String>{};
      for (final row in doc.infertileStarts) {
        final entry = tryInfertileStartEntryFromExport(row);
        if (entry == null) continue;
        final key = importInfertileStartKey(formatIsoDay(entry.effectiveFrom));
        if (!seenInfertileStartKeys.add(key)) continue; // duplicate: first wins
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: entry.effectiveFrom,
          days: entry.days,
          note: entry.note,
          ruleAtEntry: entry.ruleAtEntry,
        );
      }

      // 5) Category definitions — the plan's merged list, written only on a
      //    change (see the import semantics above). The literal key mirrors
      //    SettingKeys.customDiaryCategories (see exportDatabaseToBlob).
      if (summary.customCategoriesChanged) {
        await db.settingsDao.writeValue(
          'customDiaryCategories',
          jsonEncode([for (final c in summary.customCategories) c.toJson()]),
        );
      }

      return summary;
    });
  } on FormatException {
    rethrow; // invalid DOCUMENT (not JSON / wrong schema): see parseExportJson
  } catch (error, stack) {
    // The transaction has rolled back; surface a single failure state
    // instead of crashing the app.
    Error.throwWithStackTrace(ImportFailedException(error), stack);
  }
}

/// Whether the (old-document) row carries any of the four legacy exclusion
/// keys as `true` — the trigger for the derived ignoreTemperature mark.
bool _oldDocExcluded(Map<String, Object?> row) =>
    row['exclude_illness'] == true ||
    row['exclude_alcohol'] == true ||
    row['exclude_travel'] == true ||
    row['exclude_other'] == true;

/// The definitions settings row decoded leniently through
/// [customCategoryRowsFromStored]; a null or non-JSON row is no definitions
/// (a corrupt row never breaks an export or an import).
List<Map<String, Object?>> _storedCategoryRows(String? raw) {
  if (raw == null) return const [];
  try {
    return customCategoryRowsFromStored(jsonDecode(raw));
  } on FormatException {
    return const [];
  }
}

final class _Existing {
  _Existing(
    this.entryKeys,
    this.markKeys,
    this.methodKeys,
    this.infertileStartKeys,
    this.customCategories,
  );

  final Set<String> entryKeys;
  final Set<String> markKeys;
  final Set<String> methodKeys;
  final Set<String> infertileStartKeys;
  final List<CustomCategory> customCategories;
}

Future<_Existing> _existingKeys(CycleDatabase db) async {
  final entries = await db.entriesDao.allEntries();
  final marks = await db.marksDao.allMarks();
  final methods = await db.measurementMethodsDao.allSnapshots();
  final infertileStarts = await db.infertileStartEntriesDao.allEntries();
  final definitions = _storedCategoryRows(
    await db.settingsDao.readValue('customDiaryCategories'),
  );

  return _Existing(
    {for (final e in entries) importEntryKey(formatIsoDay(e.date))},
    {
      for (final m in marks)
        importMarkKey(formatIsoDay(m.entryDate), m.markType),
    },
    {for (final m in methods) importMethodKey(formatIsoDay(m.date))},
    {
      for (final e in infertileStarts)
        importInfertileStartKey(formatIsoDay(e.effectiveFrom)),
    },
    [for (final row in definitions) CustomCategory.fromJson(row)],
  );
}
