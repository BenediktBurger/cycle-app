// The InfertileStartEntries table and its effective-day-keyed DAO (the
// user-authored history of "Unfruchtbare Zeit am Zyklusanfang", one row per
// effective calendar day). Pure Dart against NativeDatabase.memory().
import 'dart:convert';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

RuleSnapshot _fullSnapshot({
  InfertileStartRuleKind kind = InfertileStartRuleKind.doring,
  int? bound = 5,
}) => RuleSnapshot(
  kind: kind,
  bound: bound,
  evaluatedCycles: 14,
  evaluatedCyclesOutsideApp: 2,
  inAppCompletedCycles: 16,
  observedCyclesOutsideApp: 3,
  shortestCycle: 27,
  earliestFirstHigherDay: 13,
);

void main() {
  late CycleDatabase db;

  setUp(() {
    db = CycleDatabase(NativeDatabase.memory());
    addTearDown(db.close);
  });

  group('infertile_start_entries table shape', () {
    test('a duplicate same-day insert hits the unique index', () async {
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 3, 1),
        days: 6,
      );
      await expectLater(
        db.customStatement(
          'INSERT INTO infertile_start_entries (effective_from, days) '
          'VALUES (20513, 4)',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test(
      'the effective-day unique index exists under its stable name',
      () async {
        final indexes = await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' AND "
              "name = 'infertile_start_entries_effective_from_unique'",
            )
            .get();
        expect(indexes, hasLength(1));
      },
    );

    test('negative days are engine-rejected while zero is accepted', () async {
      await expectLater(
        db.customStatement(
          'INSERT INTO infertile_start_entries (effective_from, days) '
          'VALUES (21000, -1)',
        ),
        throwsA(isA<Exception>()),
      );
      await db.customStatement(
        'INSERT INTO infertile_start_entries (effective_from, days) '
        'VALUES (21001, 0)',
      );
    });

    test('rule_kind is engine-rejected outside its vocabulary', () async {
      final tokens = ['doring', 'minus20', 'sixDay', 'notEstablished'];
      for (var i = 0; i < tokens.length; i++) {
        await db.customStatement(
          'INSERT INTO infertile_start_entries '
          '(effective_from, days, rule_kind) VALUES (${22000 + i}, 6, ?)',
          [tokens[i]],
        );
      }
      await expectLater(
        db.customStatement(
          'INSERT INTO infertile_start_entries '
          "(effective_from, days, rule_kind) VALUES (21000, 6, 'magic')",
        ),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        db.customStatement(
          'INSERT INTO infertile_start_entries '
          "(effective_from, days, rule_kind) VALUES (21001, 6, 'sixday')",
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('InfertileStartEntriesDao', () {
    test(
      'an entry can be written on a day with NO cycle_entries row',
      () async {
        final stored = await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 7, 5),
          days: 8,
          note: 'Postpill',
          ruleAtEntry: _fullSnapshot(),
        );
        expect(await db.entriesDao.entryFor(DateTime(2026, 7, 5)), isNull);
        expect(stored.days, 8);
        expect(stored.note, 'Postpill');
        expect(stored.effectiveFrom, DateTime.utc(2026, 7, 5));
      },
    );

    test(
      'a time-of-day input collapses to the same calendar day key',
      () async {
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 7, 5, 14, 30),
          days: 6,
        );
        expect(
          await db.infertileStartEntriesDao.entryFor(DateTime(2026, 7, 5)),
          isNotNull,
        );
        expect(await db.infertileStartEntriesDao.allEntries(), hasLength(1));
      },
    );

    test('note is normalized: trimmed and blank becomes null', () async {
      final trimmed = await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 3, 1),
        days: 6,
        note: '  reason  ',
      );
      expect(trimmed.note, 'reason');
      final blank = await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 4, 1),
        days: 6,
        note: '   ',
      );
      expect(blank.note, isNull);
    });

    test('re-upsert keeps exactly one row, same id, replaces every field, '
        'keeps created_at and bumps updated_at', () async {
      final past = DateTime.utc(2020, 1, 1);
      final seededId = await db
          .into(db.infertileStartEntries)
          .insert(
            InfertileStartEntriesCompanion.insert(
              effectiveFrom: DateTime(2026, 3, 1),
              days: 8,
              note: const Value('old note'),
              ruleKind: const Value('sixDay'),
              ruleBound: const Value(6),
              ruleInputs: const Value('{"evaluated_cycles":0}'),
              createdAt: Value(past),
              updatedAt: Value(past),
            ),
          );
      final seeded = (await db.infertileStartEntriesDao.entryFor(
        DateTime(2026, 3, 1),
      ))!;

      final second = await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 3, 1),
        days: 4,
      );

      final rows = await db.infertileStartEntriesDao.allEntries();
      expect(rows, hasLength(1));
      expect(second.id, seededId);
      expect(second.days, 4);
      expect(second.note, isNull);
      expect(second.ruleKind, isNull);
      expect(second.ruleBound, isNull);
      expect(second.ruleInputs, isNull);
      expect(second.createdAt, seeded.createdAt);
      expect(second.updatedAt.isAfter(seeded.updatedAt), isTrue);
    });

    test('reading the stored row maps back to the domain entry with its '
        'note and full rule snapshot', () async {
      final snapshot = _fullSnapshot();
      final original = InfertileStartEntry(
        effectiveFrom: DateTime(2026, 8, 1),
        days: 5,
        note: 'because',
        ruleAtEntry: snapshot,
      );
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: original.effectiveFrom,
        days: original.days,
        note: original.note,
        ruleAtEntry: original.ruleAtEntry,
      );

      final driftRow = (await db.infertileStartEntriesDao.entryFor(
        DateTime(2026, 8, 1),
      ))!;
      expect(driftRow.ruleKind, 'doring');
      expect(driftRow.ruleBound, 5);
      expect(driftRow.ruleInputs, contains('"evaluated_cycles_outside_app":2'));
      final mapped = infertileStartEntryFromDrift(driftRow);
      expect(mapped, original);
    });

    test('every rule kind token round-trips through the mapper', () async {
      for (final kind in InfertileStartRuleKind.values) {
        final day = DateTime(2026, 8, 1 + kind.index);
        final snapshot = _fullSnapshot(
          kind: kind,
          bound: kind == InfertileStartRuleKind.notEstablished ? null : 3,
        );
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: day,
          days: 1,
          ruleAtEntry: snapshot,
        );
        final driftRow = (await db.infertileStartEntriesDao.entryFor(day))!;
        expect(driftRow.ruleKind, kind.name);
        final mapped = infertileStartEntryFromDrift(driftRow);
        expect(mapped.ruleAtEntry, snapshot);
      }
    });

    test(
      'a legacy stored sixDay row with memory_basis maps correctly',
      () async {
        final expectedSnapshot = RuleSnapshot(
          kind: InfertileStartRuleKind.sixDay,
          bound: 6,
          evaluatedCycles: 0,
          inAppCompletedCycles: 0,
          observedCyclesOutsideApp: 0,
        );
        final legacyBases = <Object?>['aboutFourWeeks', 'unknown', 42];
        for (var i = 0; i < legacyBases.length; i++) {
          final legacyBasis = legacyBases[i];
          final day = DateTime(2026, 10, 1 + i);
          await db.customStatement('DELETE FROM infertile_start_entries');
          await db
              .into(db.infertileStartEntries)
              .insert(
                InfertileStartEntriesCompanion.insert(
                  effectiveFrom: day,
                  days: 6,
                  ruleKind: const Value('sixDay'),
                  ruleBound: const Value(6),
                  ruleInputs: Value(
                    '{"evaluated_cycles":0,"in_app_completed_cycles":0,'
                    '"observed_cycles_outside_app":0,'
                    '"memory_basis":${jsonEncode(legacyBasis)}}',
                  ),
                ),
              );
          final driftRow = (await db.infertileStartEntriesDao.entryFor(day))!;
          final mapped = infertileStartEntryFromDrift(driftRow);
          expect(
            mapped.ruleAtEntry,
            expectedSnapshot,
            reason: 'legacy memory_basis $legacyBasis',
          );
        }
      },
    );

    test('an entry without a rule snapshot round-trips with none', () async {
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 9, 1),
        days: 0,
      );
      final driftRow = (await db.infertileStartEntriesDao.entryFor(
        DateTime(2026, 9, 1),
      ))!;
      expect(driftRow.ruleKind, isNull);
      final mapped = infertileStartEntryFromDrift(driftRow);
      expect(mapped.ruleAtEntry, isNull);
      expect(mapped.days, 0);
    });

    test('deleteByDate returns 1 for an existing row and 0 for an absent '
        'one', () async {
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 3, 1),
        days: 6,
      );
      expect(
        await db.infertileStartEntriesDao.deleteByDate(DateTime(2026, 3, 1)),
        1,
      );
      expect(
        await db.infertileStartEntriesDao.deleteByDate(DateTime(2026, 3, 1)),
        0,
      );
      expect(
        await db.infertileStartEntriesDao.deleteByDate(DateTime(2026, 3, 2)),
        0,
      );
      expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
    });

    test(
      'allEntries and watchAll are ordered ascending by effective day',
      () async {
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 5, 10),
          days: 6,
        );
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 3, 1),
          days: 8,
        );
        await db.infertileStartEntriesDao.upsertByDate(
          effectiveFrom: DateTime(2026, 7, 20),
          days: 4,
        );

        final days = (await db.infertileStartEntriesDao.allEntries()).map(
          (r) => r.effectiveFrom,
        );
        expect(
          days,
          orderedEquals([
            DateTime.utc(2026, 3, 1),
            DateTime.utc(2026, 5, 10),
            DateTime.utc(2026, 7, 20),
          ]),
        );

        final watched = await db.infertileStartEntriesDao.watchAll().first;
        expect(watched, hasLength(3));
        expect(
          watched.map((r) => r.effectiveFrom),
          orderedEquals([
            DateTime.utc(2026, 3, 1),
            DateTime.utc(2026, 5, 10),
            DateTime.utc(2026, 7, 20),
          ]),
        );
      },
    );

    test('watchAll re-emits after a write', () async {
      final emissions = db.infertileStartEntriesDao.watchAll();
      expect(await emissions.first, isEmpty);
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 3, 1),
        days: 6,
      );
      final second = await emissions.first;
      expect(second, hasLength(1));
    });

    test('deleteAll removes every entry row', () async {
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 3, 1),
        days: 6,
      );
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime(2026, 4, 1),
        days: 4,
      );
      expect(await db.infertileStartEntriesDao.deleteAll(), 2);
      expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
    });
  });
}
