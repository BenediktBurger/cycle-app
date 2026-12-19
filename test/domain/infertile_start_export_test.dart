// Export/import domain tests for the additive `infertileStarts` root key and
// its effective-dated row shape. Pure Dart — no database needed.
import 'dart:convert';

import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:flutter_test/flutter_test.dart';

RuleSnapshot _fullSnapshot() => RuleSnapshot(
  kind: InfertileStartRuleKind.doring,
  bound: 5,
  evaluatedCycles: 14,
  evaluatedCyclesOutsideApp: 2,
  inAppCompletedCycles: 16,
  observedCyclesOutsideApp: 3,
  shortestCycle: 27,
  earliestFirstHigherDay: 13,
);

InfertileStartEntry _entry(
  DateTime day,
  int days, {
  String? note,
  RuleSnapshot? ruleAtEntry,
}) => InfertileStartEntry(
  effectiveFrom: day,
  days: days,
  note: note,
  ruleAtEntry: ruleAtEntry,
);

ExportBlob _blobWith(List<Map<String, Object?>> rows) => ExportBlob(
  entries: const [],
  marks: const [],
  infertileStarts: rows,
  exportedAt: DateTime.utc(2026, 9, 15, 12),
);

ImportSummary _plan(
  List<Map<String, Object?>> rows, {
  Set<String> existing = const {},
}) => planMerge(
  _blobWith(rows),
  existingEntryKeys: const {},
  existingMarkKeys: const {},
  existingMethodKeys: const {},
  existingInfertileStartKeys: existing,
  existingCustomCategories: const [],
);

void main() {
  group('infertileStarts root key', () {
    test('a history-free blob emits no infertileStarts key', () {
      final json = buildExportJson(
        ExportBlob(
          entries: const [],
          marks: const [],
          exportedAt: DateTime.utc(2026, 9, 15, 12),
        ),
      );
      final decoded = jsonDecode(json) as Map<String, Object?>;
      expect(decoded.containsKey('infertileStarts'), isFalse);
      expect(decoded.keys.toSet(), {
        'schema_version',
        'exported_at',
        'entries',
        'marks',
      });
    });

    test('a document without the key parses as an empty history', () {
      const oldJson =
          '{"schema_version": 6, '
          '"exported_at": "2026-09-15T12:00:00Z", '
          '"entries": [{"date": "2026-03-01", "bleeding": 3}], '
          '"marks": []}';
      final doc = parseExportJson(oldJson);
      expect(doc.infertileStarts, isEmpty);
    });

    test(
      'buildExportJson emits the rows when non-empty and parse round-trips',
      () {
        final row = infertileStartEntryToExportRow(
          _entry(DateTime(2026, 3, 1), 8, note: 'Postpill'),
        );
        final json = buildExportJson(_blobWith([row]));
        final decoded = jsonDecode(json) as Map<String, Object?>;
        expect(decoded['schema_version'], exportSchemaVersion);
        expect(decoded['infertileStarts'], [row]);

        final doc = parseExportJson(json);
        expect(doc.infertileStarts, [row]);
      },
    );

    test(
      'a non-list or non-object infertileStarts value is a document error',
      () {
        for (final bad in const [
          'no',
          3,
          true,
          null,
          [42],
        ]) {
          expect(
            () => parseExportJson(
              jsonEncode(<String, Object?>{
                'schema_version': exportSchemaVersion,
                'exported_at': '2026-09-15T12:00:00Z',
                'entries': <Object?>[],
                'marks': <Object?>[],
                'infertileStarts': bad,
              }),
            ),
            throwsA(isA<FormatException>()),
            reason: 'a broken infertileStarts value ($bad) must fail loudly',
          );
        }
      },
    );
  });

  group('infertileStarts row shape and gates', () {
    test(
      'a full entry serializes to the additive row shape and round-trips',
      () {
        final original = _entry(
          DateTime(2026, 3, 1),
          8,
          note: 'Postpill',
          ruleAtEntry: _fullSnapshot(),
        );

        final row = infertileStartEntryToExportRow(original);
        expect(row, {
          'effective_from': '2026-03-01',
          'days': 8,
          'note': 'Postpill',
          'rule_kind': 'doring',
          'rule_bound': 5,
          'rule_inputs': {
            'evaluated_cycles': 14,
            'evaluated_cycles_outside_app': 2,
            'in_app_completed_cycles': 16,
            'observed_cycles_outside_app': 3,
            'shortest_cycle': 27,
            'earliest_first_higher_day': 13,
          },
        });
        expect(tryInfertileStartEntryFromExport(row), original);
      },
    );

    test('a legacy sixDay row with memory_basis parses and ignores the '
        'memory input', () {
      final expectedSnapshot = RuleSnapshot(
        kind: InfertileStartRuleKind.sixDay,
        bound: 6,
        evaluatedCycles: 0,
        inAppCompletedCycles: 0,
        observedCyclesOutsideApp: 0,
      );
      for (final legacyBasis in <Object?>['aboutFourWeeks', 'unknown', 42]) {
        final parsed = tryInfertileStartEntryFromExport({
          'effective_from': '2026-03-05',
          'days': 6,
          'rule_kind': 'sixDay',
          'rule_bound': 6,
          'rule_inputs': {
            'evaluated_cycles': 0,
            'in_app_completed_cycles': 0,
            'observed_cycles_outside_app': 0,
            'memory_basis': legacyBasis,
          },
        });
        expect(parsed, isNotNull, reason: 'legacy memory_basis $legacyBasis');
        expect(parsed!.ruleAtEntry, expectedSnapshot);
        expect(parsed.ruleAtEntry!.evaluatedCyclesOutsideApp, 0);
      }
    });

    test('a note-less snapshot-less entry omits the optional keys', () {
      final original = _entry(DateTime(2026, 3, 1), 0);
      final row = infertileStartEntryToExportRow(original);

      expect(row.keys.toSet(), {'effective_from', 'days'});
      expect(row['note'], isNull);
      expect(tryInfertileStartEntryFromExport(row), original);
      expect(
        DateOnly.sameDay(
          tryInfertileStartEntryFromExport({
            'effective_from': '2026-03-01',
            'days': 0,
          })!.effectiveFrom,
          DateTime(2026, 3, 1),
        ),
        isTrue,
      );
    });

    test('invalid dates and invalid days kill the row', () {
      final invalidRows = <Map<String, Object?>>[
        {'days': 6},
        {'effective_from': '2026-02-30', 'days': 6},
        {'effective_from': 20260301, 'days': 6},
        {'effective_from': '2026-03-01'},
        {'effective_from': '2026-03-01', 'days': '6'},
        {'effective_from': '2026-03-01', 'days': 6.0},
        {'effective_from': '2026-03-01', 'days': -1},
      ];
      for (final row in invalidRows) {
        expect(
          tryInfertileStartEntryFromExport(row),
          isNull,
          reason: 'row $row must be rejected',
        );
      }
    });

    test(
      'invalid rows are counted and never consume a later duplicate key',
      () {
        final summary = _plan([
          {'effective_from': '2026-03-01', 'days': 8},
          {'effective_from': '2026-02-30', 'days': 8},
          {'effective_from': '2026-03-02'},
          {'effective_from': '2026-03-03', 'days': -1},
          {'effective_from': '2026-03-04', 'days': -1},
          {'effective_from': '2026-03-04', 'days': 5},
        ]);

        expect(summary.infertileStartsInvalid, 4);
        expect(summary.infertileStartsNew, 2);
        expect(summary.infertileStartsOverwritten, 0);
        expect(summary.duplicateInfertileStartRows, 0);
        expect(summary.infertileStartsWritten, 2);
      },
    );

    test('duplicate dates inside one document count as duplicates and first '
        'wins in the plan', () {
      final summary = _plan([
        {'effective_from': '2026-03-01', 'days': 8},
        {'effective_from': '2026-03-01', 'days': 4},
      ]);

      expect(summary.infertileStartsNew, 1);
      expect(summary.duplicateInfertileStartRows, 1);
      expect(summary.infertileStartsWritten, 1);
    });

    test('existing device dates count as overwrites', () {
      final summary = _plan(
        [
          {'effective_from': '2026-03-01', 'days': 4},
          {'effective_from': '2026-04-01', 'days': 6},
        ],
        existing: {'2026-03-01'},
      );

      expect(summary.infertileStartsNew, 1);
      expect(summary.infertileStartsOverwritten, 1);
      expect(summary.infertileStartsWritten, 2);
    });

    test('a malformed informational rule snapshot is dropped without '
        'dropping the value row', () {
      final rows = <Map<String, Object?>>[
        {'effective_from': '2026-03-01', 'days': 6, 'rule_kind': 'bogus'},
        {
          'effective_from': '2026-03-02',
          'days': 6,
          'rule_kind': 'sixDay',
          'rule_bound': -1,
        },
        {
          'effective_from': '2026-03-03',
          'days': 6,
          'rule_kind': 'sixDay',
          'rule_inputs': 'junk',
        },
        {
          'effective_from': '2026-03-04',
          'days': 6,
          'rule_kind': 'sixDay',
          'rule_inputs': {'evaluated_cycles': -1},
        },
      ];

      for (final row in rows) {
        final parsed = tryInfertileStartEntryFromExport(row);
        expect(parsed, isNotNull, reason: 'row $row stays valid');
        expect(parsed!.days, 6);
        expect(parsed.ruleAtEntry, isNull);
      }
      final summary = _plan(rows);
      expect(summary.infertileStartsInvalid, 0);
      expect(summary.infertileStartsNew, rows.length);
    });

    test('a non-string note is dropped while the row stays valid', () {
      final parsed = tryInfertileStartEntryFromExport({
        'effective_from': '2026-03-01',
        'days': 6,
        'note': 42,
      });
      expect(parsed, isNotNull);
      expect(parsed!.note, isNull);
      expect(
        _plan([
          {'effective_from': '2026-03-01', 'days': 6, 'note': 42},
        ]).infertileStartsNew,
        1,
      );
    });

    test('entries, marks, methods and categories are unchanged by the new '
        'root key', () {
      final doc = parseExportJson(
        buildExportJson(
          ExportBlob(
            entries: const [
              {'date': '2026-03-01', 'bleeding': 3},
            ],
            marks: const [
              {
                'entry_date': '2026-03-02',
                'mark_type': 'cycleStart',
                'author': 'user',
              },
            ],
            methods: const [
              {'date': '2026-03-01', 'method': 'vaginal'},
            ],
            customCategories: const [
              {
                'name': 'Sport',
                'visible': true,
                'items': ['Joggen'],
              },
            ],
            infertileStarts: [
              infertileStartEntryToExportRow(_entry(DateTime(2026, 3, 1), 6)),
            ],
            exportedAt: DateTime.utc(2026, 9, 15, 12),
          ),
        ),
      );

      expect(doc.entries, hasLength(1));
      expect(doc.marks, hasLength(1));
      expect(doc.methods, hasLength(1));
      expect(doc.customCategories, hasLength(1));
      expect(doc.infertileStarts, hasLength(1));

      final summary = planMerge(
        doc,
        existingEntryKeys: const {},
        existingMarkKeys: const {},
        existingMethodKeys: const {},
        existingInfertileStartKeys: const {},
        existingCustomCategories: const [],
      );
      expect(summary.entriesNew, 1);
      expect(summary.marksNew, 1);
      expect(summary.methodsNew, 1);
      expect(summary.infertileStartsNew, 1);
      expect(summary.customCategoriesAdded, 1);
    });
  });
}
