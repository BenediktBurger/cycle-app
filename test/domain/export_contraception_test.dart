// Reader/planner tests for the additive `sex_contraception_timings` export
// key: lenient 0..7 coercion into DailyEntry.sexContraceptionTimings, the
// unchanged schema version, and the planner counting such rows as writable.
// Pure Dart — no DB instances. The writer/DB boundary lives in
// test/db/sex_contraception_export_test.dart.

import 'dart:convert';

import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/domain/export_row.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> rowWith(Map<String, Object?> extra) => {
  'date': '2026-03-01',
  'bleeding': 0,
  ...extra,
};

ExportBlob blobWith(Map<String, Object?> entry) => ExportBlob(
  entries: [entry],
  marks: const [],
  exportedAt: DateTime.utc(2026, 3, 2),
);

void main() {
  group('export reader: sex_contraception_timings', () {
    test('takes every mask inside 0..7 verbatim, overlap 7 included', () {
      for (final mask in [0, 1, 2, 3, 4, 5, 6, 7]) {
        final entry = tryDailyEntryFromExport(
          rowWith({'sex_contraception_timings': mask}),
        );
        expect(entry, isNotNull);
        expect(
          entry!.sexContraceptionTimings,
          mask,
          reason: 'mask $mask is inside the SexTiming vocabulary',
        );
      }
    });

    test('overlap with sex_timings keeps both masks', () {
      final entry = tryDailyEntryFromExport(
        rowWith({'sex_timings': 5, 'sex_contraception_timings': 2}),
      );
      expect(entry!.sexTimings, 5);
      expect(entry.sexContraceptionTimings, 2);
    });

    test('missing/non-int/out-of-range/negative collapses to 0 and never '
        'kills the row', () {
      for (final bad in <Object?>[null, '3', true, 36.5, 8, -1, 999]) {
        final entry = tryDailyEntryFromExport(
          rowWith({'sex_contraception_timings': bad}),
        );
        expect(entry, isNotNull, reason: 'junk $bad is coercible');
        expect(
          entry!.sexContraceptionTimings,
          0,
          reason: 'junk $bad reads as no contraception, never a lost row',
        );
      }
      final missing = tryDailyEntryFromExport(rowWith(const {}));
      expect(missing, isNotNull);
      expect(missing!.sexContraceptionTimings, 0);
    });

    test('an old document without the key parses with a neutral mask', () {
      final raw = jsonEncode(<String, Object?>{
        'schema_version': 5,
        'exported_at': '2026-03-02T00:00:00Z',
        'entries': [
          {'date': '2026-03-01', 'bleeding': 2, 'sex_timings': 1},
        ],
        'marks': <Object?>[],
      });
      final doc = parseExportJson(raw);
      final entry = tryDailyEntryFromExport(doc.entries.single);
      expect(entry, isNotNull);
      expect(entry!.sexTimings, 1);
      expect(entry.sexContraceptionTimings, 0);
    });

    test('the document stays schema version 6 and carries the key '
        'additively', () {
      final json = buildExportJson(
        blobWith(rowWith({'sex_contraception_timings': 7})),
      );
      expect(exportSchemaVersion, 6);
      final decoded = jsonDecode(json) as Map<String, Object?>;
      expect(
        decoded['schema_version'],
        6,
        reason: 'the key is additive — no schema bump accompanies it',
      );
      final doc = parseExportJson(json);
      expect(
        tryDailyEntryFromExport(doc.entries.single)!.sexContraceptionTimings,
        7,
      );
    });

    test('planMerge counts a row carrying the mask as writable', () {
      final summary = planMerge(
        blobWith(rowWith({'sex_contraception_timings': 7})),
        existingEntryKeys: const <String>{},
        existingMarkKeys: const <String>{},
        existingMethodKeys: const <String>{},
        existingCustomCategories: const [],
      );
      expect(summary.entriesNew, 1);
      expect(summary.entriesInvalid, 0);
    });
  });
}
