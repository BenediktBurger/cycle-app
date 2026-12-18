// Canary over the shipped examples/ samples: the files a user loads into the
// app or the web app must parse with the CURRENT readers and sit at the
// current schema version, so a brokenly edited or outdated sample fails the
// suite instead of surprising an importer. Detailed import behavior is
// covered in the export/import and drip suites — only sample health here.
// Pure Dart — no DB instances, host VM / CI.

import 'dart:convert';
import 'dart:io';

import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/drip_import.dart';
import 'package:cycle_app/domain/evaluation.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/domain/export_row.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final exampleCycleRaw = File(
    'examples/example-cycle.json',
  ).readAsStringSync();
  final pregnancyRaw = File(
    'examples/pregnancy-cycles.json',
  ).readAsStringSync();

  String realisticCyclesRaw() =>
      File('examples/realistic-cycles.json').readAsStringSync();

  group('examples: JSON export format', () {
    test('every shipped sample parses at the current schema version', () {
      for (final raw in [exampleCycleRaw, pregnancyRaw, realisticCyclesRaw()]) {
        final root = jsonDecode(raw) as Map<String, Object?>;
        expect(root['schema_version'], exportSchemaVersion);
        parseExportJson(raw);
      }
    });

    test('entry and cycleStart counts are the documented ones', () {
      final example = parseExportJson(exampleCycleRaw);
      final pregnancy = parseExportJson(pregnancyRaw);

      // One complete cycle of diary days.
      expect(example.entries, hasLength(27));
      int startsOf(ExportBlob blob) =>
          blob.marks.where((m) => m['mark_type'] == 'cycleStart').length;
      expect(startsOf(example), 2);

      // The pregnancy series: 3 cycleStart marks for the anovulatory gap
      // and the postpartum return.
      expect(pregnancy.entries, hasLength(159));
      expect(startsOf(pregnancy), 3);
    });
  });

  group('examples: realistic-cycles.json', () {
    const expectedCycleStarts = [
      '2026-01-05',
      '2026-02-01',
      '2026-02-25',
      '2026-03-19',
      '2026-04-13',
      '2026-05-10',
      '2026-06-06',
      '2026-06-30',
      '2026-07-27',
      '2026-08-21',
      '2026-09-12',
      '2026-10-09',
    ];
    const expectedCycleLengths = [
      27,
      24,
      22,
      25,
      27,
      27,
      24,
      27,
      25,
      22,
      27,
      27,
    ];

    ExportBlob load() => parseExportJson(
      File('examples/realistic-cycles.json').readAsStringSync(),
    );

    List<DailyEntry> decodeEntries(ExportBlob blob) {
      final entries = <DailyEntry>[];
      for (final row in blob.entries) {
        final entry = tryDailyEntryFromExport(row);
        expect(entry, isNotNull, reason: 'invalid entry row: $row');
        entries.add(entry!);
      }
      return entries;
    }

    List<CycleMark> decodeMarks(ExportBlob blob) => [
      for (final row in blob.marks)
        CycleMark(
          date: tryParseIsoDay(row['entry_date']! as String)!,
          type: row['mark_type']! as String,
          author: row['author']! as String,
        ),
    ];

    List<DateTime> cycleStartDays(ExportBlob blob) {
      return blob.marks
          .where((m) => m['mark_type'] == CycleMarkTypes.cycleStart)
          .map((m) => tryParseIsoDay(m['entry_date']! as String)!)
          .toList()
        ..sort(DateOnly.daysBetween);
    }

    test('pins the designed entry, mark and cycle counts', () {
      final blob = load();

      expect(blob.exportedAt, DateTime.utc(2026, 12, 18, 8));
      expect(blob.entries, hasLength(304));
      expect(blob.marks, hasLength(52));

      int rowsWith(String key) =>
          blob.entries.where((row) => row.containsKey(key)).length;
      expect(rowsWith('bbt_c'), 222);
      expect(rowsWith('bleeding'), 58);
      expect(rowsWith('mucus_sign'), 114);

      final markCounts = <String, int>{};
      for (final mark in blob.marks) {
        final type = mark['mark_type']! as String;
        markCounts.update(type, (n) => n + 1, ifAbsent: () => 1);
      }
      expect(markCounts, {
        CycleMarkTypes.cycleStart: 12,
        CycleMarkTypes.mucusPeakDay: 12,
        CycleMarkTypes.temperatureRise: 12,
        CycleMarkTypes.suzEvening: 12,
        CycleMarkTypes.ignoreTemperature: 4,
      });
      expect(
        blob.marks.where((mark) => mark['author'] != 'user'),
        isEmpty,
        reason: 'the sample carries only user-authored marks',
      );
      expect(
        blob.marks
            .where((m) => m['mark_type'] == CycleMarkTypes.ignoreTemperature)
            .map((m) => m['entry_date'])
            .toSet(),
        {'2026-04-21', '2026-04-22', '2026-10-17', '2026-10-18'},
      );

      final starts = cycleStartDays(blob);
      expect(starts.map(formatIsoDay).toList(), expectedCycleStarts);

      final isoDays = blob.entries
          .map((row) => row['date']! as String)
          .toList();
      expect(isoDays.first, '2026-01-05');
      expect(isoDays.last, '2026-11-04');

      final lastDay = tryParseIsoDay(isoDays.last)!;
      final lengths = <int>[];
      for (var i = 0; i < starts.length; i++) {
        final end = i + 1 < starts.length
            ? DateOnly.addDays(starts[i + 1], -1)
            : lastDay;
        lengths.add(DateOnly.daysBetween(end, starts[i]) + 1);
      }
      expect(lengths, expectedCycleLengths);
    });

    test('entry dates are sorted and contiguous across the span', () {
      final blob = load();
      final days = <DateTime>[];
      for (final row in blob.entries) {
        final day = tryParseIsoDay(row['date']! as String);
        expect(day, isNotNull, reason: 'invalid date: ${row['date']}');
        days.add(day!);
      }
      expect(formatIsoDay(days.first), '2026-01-05');
      expect(formatIsoDay(days.last), '2026-11-04');
      for (var i = 1; i < days.length; i++) {
        expect(
          DateOnly.daysBetween(days[i], days[i - 1]),
          1,
          reason:
              '${formatIsoDay(days[i - 1])} must be followed by '
              '${formatIsoDay(DateOnly.addDays(days[i - 1], 1))}',
        );
      }
    });

    test('every entry row decodes through the shared export decoder', () {
      final blob = load();
      expect(decodeEntries(blob), hasLength(304));
    });

    test('entry rows keep the sample data invariants', () {
      final blob = load();
      for (final row in blob.entries) {
        final entry = tryDailyEntryFromExport(row);
        expect(entry, isNotNull, reason: 'invalid entry row: $row');
        final bbt = entry!.bbtC;
        if (bbt != null) {
          final steps = bbt * 20;
          expect(
            (steps - steps.roundToDouble()).abs(),
            lessThan(1e-6),
            reason: '${row['date']} temperature $bbt is not a 0.05 °C step',
          );
          expect(
            bbt,
            inInclusiveRange(35.5, 38.5),
            reason:
                '${row['date']} temperature $bbt is outside the plausible band',
          );
        }
        if (row.containsKey('mucus_quality')) {
          expect(
            row['mucus_sign'],
            's',
            reason: '${row['date']} carries a mucus quality without sign s',
          );
        }
        if (row.containsKey('measured_at_minutes')) {
          expect(
            row.containsKey('bbt_c'),
            isTrue,
            reason:
                '${row['date']} carries a measurement time without a '
                'temperature',
          );
        }
      }
    });

    test('evaluates to 12 cycles with evening SUZ and consistent rises', () {
      final blob = load();
      final entries = decodeEntries(blob);
      final marks = decodeMarks(blob);
      final today = tryParseIsoDay(blob.entries.last['date']! as String)!;

      final evaluations = evaluateCycles(entries, marks, today: today);

      expect(evaluations, hasLength(12));
      expect(
        evaluations.map((e) => formatIsoDay(e.cycle.startDate)).toList(),
        expectedCycleStarts,
      );
      for (final evaluation in evaluations) {
        final start = formatIsoDay(evaluation.cycle.startDate);
        expect(
          evaluation.cycle.startsAtMark,
          isTrue,
          reason: '$start must open at a cycleStart mark',
        );
        expect(
          evaluation.suzBegins,
          isNotNull,
          reason: '$start must determine a SUZ start',
        );
        expect(
          evaluation.suzRule,
          SuzRule.evening,
          reason: '$start must follow the evening SUZ rule',
        );
        expect(
          firstCircledCandidateDay(evaluation),
          isNotNull,
          reason: '$start must have a first circled candidate',
        );
        expect(
          evaluation.riseMarkConsistent,
          isTrue,
          reason: '$start temperatureRise mark must sit above the baseline',
        );
      }
    });
  });

  group('examples: drip CSV format', () {
    test('both samples map cleanly with nothing dropped', () {
      // Per-sample day counts: the hand-authored specimen rescues the
      // desire/mood-only day (2026-08-20) into marks and notes; the
      // drip-format example-cycle sample stores all 27 of its data days.
      final expectedEntries = {
        'examples/example-cycle-drip-format.csv': 27,
        'examples/drip-export-sample.csv': 28,
      };
      expectedEntries.forEach((path, expected) {
        final csv = File(path).readAsStringSync();
        final result = dripCsvToExportJson(csv);
        final entries = (jsonDecode(result.json) as Map)['entries']! as List;
        expect(entries, hasLength(expected), reason: path);
        // Broken rows land in the invalid bucket and are silently absent
        // from the mapped document — a shipped sample must never trip it.
        expect(result.stats.rowsInvalid, 0, reason: path);
      });
    });
  });
}
