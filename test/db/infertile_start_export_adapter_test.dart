// Export-adapter tests for the additive `infertileStarts` document slice:
// export rows, plan counts, date-keyed overwrite, invalid rows and the
// all-or-nothing import transaction.
import 'dart:convert';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/export_adapter.dart';
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

RuleSnapshot _snapshot() => RuleSnapshot(
  kind: InfertileStartRuleKind.sixDay,
  bound: 6,
  evaluatedCycles: 0,
  inAppCompletedCycles: 0,
  observedCyclesOutsideApp: 0,
  memoryBasis: CycleMemoryBasis.aboutFourWeeks,
);

void _suppressMultipleDatabaseWarning() {
  final previous = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  addTearDown(
    () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = previous,
  );
}

final class _ThrowingInfertileDao extends InfertileStartEntriesDao {
  _ThrowingInfertileDao(super.db);

  @override
  Future<InfertileStartEntryRow> upsertByDate({
    required DateTime effectiveFrom,
    required int days,
    String? note,
    RuleSnapshot? ruleAtEntry,
  }) => throw StateError('injected infertile-start write failure');
}

final class _FailingImportDatabase extends CycleDatabase {
  _FailingImportDatabase() : super(NativeDatabase.memory());

  late final _failingInfertileDao = _ThrowingInfertileDao(this);

  @override
  InfertileStartEntriesDao get infertileStartEntriesDao => _failingInfertileDao;
}

void main() {
  late CycleDatabase db;

  setUp(() {
    db = CycleDatabase(NativeDatabase.memory());
    addTearDown(db.close);
  });

  group('infertileStarts export', () {
    test('an empty database emits no infertileStarts key', () async {
      final decoded =
          jsonDecode(await exportDatabaseToJson(db)) as Map<String, Object?>;
      expect(decoded.containsKey('infertileStarts'), isFalse);
    });

    test(
      'exported rows use the additive row shape, ordered by effective date',
      () async {
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 4, 1),
          days: 6,
          note: '  Old note  ',
          ruleAtEntry: _snapshot(),
        );
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 3, 1),
          days: 0,
        );

        final blob = await exportDatabaseToBlob(db);
        final expectedRows = [
          {'effective_from': '2026-03-01', 'days': 0},
          {
            'effective_from': '2026-04-01',
            'days': 6,
            'note': 'Old note',
            'rule_kind': 'sixDay',
            'rule_bound': 6,
            'rule_inputs': {
              'evaluated_cycles': 0,
              'in_app_completed_cycles': 0,
              'observed_cycles_outside_app': 0,
              'memory_basis': 'aboutFourWeeks',
            },
          },
        ];
        expect(blob.infertileStarts, expectedRows);

        final decoded =
            jsonDecode(buildExportJson(blob)) as Map<String, Object?>;
        expect(decoded['infertileStarts'], expectedRows);
      },
    );
  });

  group('infertileStarts import', () {
    ExportBlob docWith(List<Map<String, Object?>> rows) => ExportBlob(
      entries: const [],
      marks: const [],
      infertileStarts: rows,
      exportedAt: DateTime.utc(2026, 9, 20),
    );

    test(
      'plan and apply counts agree on new, overwritten and invalid rows',
      () async {
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 3, 1),
          days: 8,
        );
        final doc = buildExportJson(
          docWith([
            {'effective_from': '2026-03-01', 'days': 4},
            {'effective_from': '2026-04-01', 'days': 6},
            {'effective_from': '2026-02-30', 'days': 6},
            {'effective_from': '2026-05-01', 'days': -1},
          ]),
        );

        final plan = await planDatabaseImport(db, doc);
        expect(plan.infertileStartsNew, 1);
        expect(plan.infertileStartsOverwritten, 1);
        expect(plan.infertileStartsInvalid, 2);
        expect(plan.infertileStartsWritten, 2);

        final summary = await importJsonToDatabase(db, doc);
        expect(summary.infertileStartsNew, 1);
        expect(summary.infertileStartsOverwritten, 1);
        expect(summary.infertileStartsInvalid, 2);
        final rows = [
          for (final row in await db.infertileStartEntriesDao.allEntries())
            infertileStartEntryFromDrift(row),
        ];
        expect(rows, hasLength(2));
        expect(rows[0].days, 4);
        expect(rows[1].days, 6);
      },
    );

    test(
      'overwriting a date fully replaces the row and preserves its id',
      () async {
        final seeded = await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 3, 1),
          days: 8,
          note: 'old',
          ruleAtEntry: _snapshot(),
        );

        final summary = await importJsonToDatabase(
          db,
          buildExportJson(
            docWith([
              {'effective_from': '2026-03-01', 'days': 3},
            ]),
          ),
        );
        expect(summary.infertileStartsOverwritten, 1);
        expect(summary.infertileStartsNew, 0);

        final rows = await db.infertileStartEntriesDao.allEntries();
        expect(rows, hasLength(1));
        expect(rows.single.id, seeded.id);
        expect(rows.single.days, 3);
        expect(rows.single.note, isNull);
        expect(rows.single.ruleKind, isNull);
        expect(rows.single.ruleBound, isNull);
        expect(rows.single.ruleInputs, isNull);
      },
    );

    test('duplicate dates in one document keep the first row', () async {
      final summary = await importJsonToDatabase(
        db,
        buildExportJson(
          docWith([
            {'effective_from': '2026-03-01', 'days': 8},
            {'effective_from': '2026-03-01', 'days': 4},
          ]),
        ),
      );
      expect(summary.infertileStartsNew, 1);
      expect(summary.duplicateInfertileStartRows, 1);
      final row = (await db.infertileStartEntriesDao.allEntries()).single;
      expect(row.days, 8, reason: 'the first occurrence wins');
    });

    test(
      'a document without the key leaves stored entries untouched',
      () async {
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 3, 1),
          days: 6,
          note: 'keep',
        );
        const oldJson =
            '{"schema_version": 3, '
            '"exported_at": "2026-04-01T00:00:00Z", '
            '"entries": [{"date": "2026-04-02", "bleeding": 3}], '
            '"marks": []}';

        final summary = await importJsonToDatabase(db, oldJson);
        expect(summary.entriesNew, 1);
        expect(summary.infertileStartsNew, 0);
        expect(summary.infertileStartsOverwritten, 0);

        final row = (await db.infertileStartEntriesDao.allEntries()).single;
        expect(row.days, 6);
        expect(row.note, 'keep');
      },
    );

    test(
      'a malformed rule snapshot is dropped while the value row is stored',
      () async {
        final summary = await importJsonToDatabase(
          db,
          buildExportJson(
            docWith([
              {'effective_from': '2026-03-01', 'days': 6, 'rule_kind': 'bogus'},
            ]),
          ),
        );
        expect(summary.infertileStartsNew, 1);
        expect(summary.infertileStartsInvalid, 0);

        final row = (await db.infertileStartEntriesDao.allEntries()).single;
        expect(row.days, 6);
        expect(row.ruleKind, isNull);
        expect(infertileStartEntryFromDrift(row).ruleAtEntry, isNull);
      },
    );

    test('a mid-transaction failure rolls back the whole import', () async {
      _suppressMultipleDatabaseWarning();
      final failing = _FailingImportDatabase();
      addTearDown(failing.close);
      await failing.entriesDao.allEntries();

      final doc = buildExportJson(
        ExportBlob(
          entries: const [
            {'date': '2026-05-01', 'bleeding': 3},
          ],
          marks: const [],
          infertileStarts: const [
            {'effective_from': '2026-03-01', 'days': 6},
          ],
          exportedAt: DateTime.utc(2026, 9, 20),
        ),
      );

      await expectLater(
        importJsonToDatabase(failing, doc),
        throwsA(isA<ImportFailedException>()),
      );
      expect(
        await failing.entriesDao.allEntries(),
        isEmpty,
        reason: 'entries written before the failure were rolled back',
      );
      expect(await failing.infertileStartEntriesDao.allEntries(), isEmpty);
    });
  });

  test('a full round trip preserves every entry field', () async {
    _suppressMultipleDatabaseWarning();
    final original = InfertileStartEntry(
      effectiveFrom: DateTime(2026, 8, 1),
      days: 5,
      note: 'because',
      ruleAtEntry: RuleSnapshot(
        kind: InfertileStartRuleKind.doring,
        bound: 5,
        evaluatedCycles: 14,
        inAppCompletedCycles: 16,
        observedCyclesOutsideApp: 3,
        shortestCycle: 27,
        earliestFirstHigherDay: 13,
        memoryBasis: CycleMemoryBasis.aboutFourWeeks,
      ),
    );
    await db.infertileStartEntriesDao.upsertByDate(
      effectiveFrom: original.effectiveFrom,
      days: original.days,
      note: original.note,
      ruleAtEntry: original.ruleAtEntry,
    );

    final json = await exportDatabaseToJson(db);
    final target = CycleDatabase(NativeDatabase.memory());
    addTearDown(target.close);
    final summary = await importJsonToDatabase(target, json);
    expect(summary.infertileStartsNew, 1);

    final imported = infertileStartEntryFromDrift(
      (await target.infertileStartEntriesDao.allEntries()).single,
    );
    expect(
      DateOnly.sameDay(imported.effectiveFrom, original.effectiveFrom),
      isTrue,
    );
    expect(imported.days, original.days);
    expect(imported.note, original.note);
    expect(imported.ruleAtEntry, original.ruleAtEntry);
  });
}
