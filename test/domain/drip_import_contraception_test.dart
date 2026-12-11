// Drip mapping of contraception: partner + any method column sets the sibling
// `sex_contraception_timings` mask (midday) and keeps the activity/method in
// the generated Sex details category, partner without a method stays full
// intercourse (X), and solo / method-only rows keep their category detail with
// both masks at 0.

import 'dart:convert';

import 'package:cycle_app/domain/drip_import.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// The full drip sex-column family in drip's own order (drip: labels.js).
const List<String> sexHeader = [
  'date',
  'sex.solo',
  'sex.partner',
  'sex.condom',
  'sex.pill',
  'sex.iud',
  'sex.patch',
  'sex.ring',
  'sex.implant',
  'sex.diaphragm',
  'sex.none',
  'sex.other',
  'sex.note',
];

/// sexHeader indices: 1 solo, 2 partner, 3 condom, 4 pill, 5 iud,
/// 6 patch, 7 ring, 8 implant, 9 diaphragm, 10 none, 11 other, 12 note.
List<String> sexCells(String date, Map<int, String> byIndex) {
  final cells = List.filled(sexHeader.length, '');
  cells[0] = date;
  byIndex.forEach((index, value) => cells[index] = value);
  return cells;
}

String csvOf(List<String> header, List<List<String>> rows) =>
    [header.join(','), ...rows.map((row) => row.join(','))].join('\n');

Map<String, Object?> entryOf(List<String> cells) {
  final result = dripCsvToExportJson(csvOf(sexHeader, [cells]));
  final doc = jsonDecode(result.json) as Map<String, Object?>;
  final entries = doc['entries']! as List;
  expect(entries, hasLength(1), reason: 'the row must map to one entry');
  return entries.single as Map<String, Object?>;
}

void main() {
  group('partner + method maps to the contraception mask', () {
    test('every method column sets O (midday) and leaves full sex at 0', () {
      for (final (index, method) in [
        (3, 'condom'),
        (4, 'pill'),
        (5, 'iud'),
        (6, 'patch'),
        (7, 'ring'),
        (8, 'implant'),
        (9, 'diaphragm'),
        (11, 'other'),
      ]) {
        final entry = entryOf(
          sexCells('2026-01-01', {2: 'true', index: 'true', 12: 'n'}),
        );
        expect(
          entry['sex_contraception_timings'],
          SexTiming.midday.bit,
          reason: 'method $method is a contraception today (no time in drip)',
        );
        expect(
          entry['sex_timings'],
          0,
          reason: 'method $method never sets the full-intercourse mask',
        );
        expect(entry['custom_marks'], {
          'Sex details': ['partner', method],
        }, reason: 'the activity and method stay in the generated category');
        expect(
          entry['notes'],
          '[sex] n',
          reason: 'the free sex note keeps its line',
        );
      }
    });

    test('a malformed none + method together lets the method win', () {
      final entry = entryOf(
        sexCells('2026-01-01', {2: 'true', 10: 'true', 3: 'true', 12: 'n'}),
      );
      expect(entry['sex_contraception_timings'], SexTiming.midday.bit);
      expect(entry['sex_timings'], 0);
      expect(entry['custom_marks'], {
        'Sex details': ['partner', 'condom'],
      });
      expect(entry['notes'], '[sex] n');
    });
  });

  group('partner without a method stays full intercourse', () {
    test('unfilled, all-false and none-only variants map to X', () {
      final variants = <Map<int, String>>[
        {2: 'true'}, // no method cell filled in at all
        {
          2: 'true',
          for (final index in [3, 4, 5, 6, 7, 8, 9, 10, 11]) index: 'false',
        },
        {2: 'true', 10: 'true'}, // the confirmed none answer
      ];
      for (final variant in variants) {
        final entry = entryOf(sexCells('2026-01-01', {...variant, 12: 'n'}));
        expect(
          entry['sex_timings'],
          SexTiming.midday.bit,
          reason: 'variant $variant is partner sex without contraception',
        );
        expect(
          entry['sex_contraception_timings'],
          0,
          reason: 'no method means no contraception mask',
        );
        expect(entry.containsKey('custom_marks'), isFalse);
        expect(entry['notes'], '[sex] n');
      }
    });
  });

  group('solo and method-only rows stay mask-free with category detail', () {
    test('both masks stay 0 while activity/method stay in the category', () {
      final cases = <(List<String>, Map<String, List<String>>, String?)>[
        (
          sexCells('2026-01-01', {1: 'true', 10: 'true', 12: 'n'}),
          {
            'Sex details': ['solo'],
          },
          '[sex] n',
        ),
        (
          sexCells('2026-01-01', {3: 'true'}),
          {
            'Sex details': ['condom'],
          },
          null,
        ),
        (
          sexCells('2026-01-01', {1: 'true', 3: 'true'}),
          {
            'Sex details': ['solo', 'condom'],
          },
          null,
        ),
      ];
      for (final (cells, marks, notes) in cases) {
        final entry = entryOf(cells);
        expect(entry['sex_timings'], 0);
        expect(entry['sex_contraception_timings'], 0);
        expect(entry['custom_marks'], marks);
        expect(entry['notes'], notes);
      }
    });
  });

  test('the mapped row is a full map and carries the key at 0', () {
    const header = ['date', 'temperature.value'];
    final result = dripCsvToExportJson(
      csvOf(header, [
        ['2026-01-01', '36.5'],
      ]),
    );
    final doc = jsonDecode(result.json) as Map<String, Object?>;
    final entry = (doc['entries']! as List).single as Map<String, Object?>;
    expect(entry.containsKey('sex_contraception_timings'), isTrue);
    expect(entry['sex_contraception_timings'], 0);
  });
}
