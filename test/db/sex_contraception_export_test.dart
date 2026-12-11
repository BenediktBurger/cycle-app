// Export-adapter tests for the sibling contraception mask: the sparse writer
// emits `sex_contraception_timings` only when non-zero, and the full
// export → import → export cycle is lossless for single-mask and overlap
// days. The reader unit tests live in
// test/domain/export_contraception_test.dart.
//
// Pure Dart against NativeDatabase.memory() — no platform channels. Same
// Linux system-sqlite note as test/db/cycle_database_test.dart.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/export_adapter.dart';
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/models.dart';

Map<String, Object?> singleEntryRow(String json) =>
    ((jsonDecode(json) as Map<String, Object?>)['entries']! as List).single
        as Map<String, Object?>;

List<Map<String, Object?>> entryRows(String json) => [
  for (final raw
      in (jsonDecode(json) as Map<String, Object?>)['entries']! as List)
    Map<String, Object?>.from(raw as Map),
];

void main() {
  // Not final: setUp assigns a fresh in-memory database before every test
  // (closed again by the per-test tearDown registered inside setUp).
  late CycleDatabase db;

  setUp(() {
    db = CycleDatabase(NativeDatabase.memory());
    addTearDown(db.close);
  });

  test('a non-zero contraception mask exports exactly its key', () async {
    await db.entriesDao.upsertDaily(
      DailyEntry(date: DateTime(2026, 6, 15), sexContraceptionTimings: 5),
    );

    final row = singleEntryRow(await exportDatabaseToJson(db));
    expect(row['sex_contraception_timings'], 5);
    expect(
      row.containsKey('sex_timings'),
      isFalse,
      reason: 'the sibling key is independent — no full-sex key is invented',
    );
  });

  test('a neutral mask exports no key (sparse shape)', () async {
    await db.entriesDao.upsertDaily(
      DailyEntry(date: DateTime(2026, 6, 15), bbtC: 36.5),
    );

    final row = singleEntryRow(await exportDatabaseToJson(db));
    expect(
      row.containsKey('sex_contraception_timings'),
      isFalse,
      reason: 'a 0 mask is the neutral value the sparse writer omits',
    );
  });

  test(
    'export → import → export round-trips the entries, overlap included',
    () async {
      for (final entry in [
        DailyEntry(
          date: DateTime(2026, 6, 15),
          sexTimings: SexTiming.morning.bit | SexTiming.evening.bit,
          // Shares the evening slot with sex_timings — the stored overlap the
          // chart later resolves to X.
          sexContraceptionTimings: SexTiming.midday.bit | SexTiming.evening.bit,
        ),
        DailyEntry(date: DateTime(2026, 6, 16), sexContraceptionTimings: 7),
        DailyEntry(
          date: DateTime(2026, 6, 17),
          sexTimings: SexTiming.midday.bit,
        ),
      ]) {
        await db.entriesDao.upsertDaily(entry);
      }
      final before = [
        for (final row in await db.entriesDao.allEntries())
          dailyEntryFromDrift(row),
      ];
      final json = await exportDatabaseToJson(db);

      await db.entriesDao.deleteAll();
      final summary = await importJsonToDatabase(db, json);
      expect(summary.entriesInvalid, 0);
      expect(summary.entriesNew, 3);

      final after = [
        for (final row in await db.entriesDao.allEntries())
          dailyEntryFromDrift(row),
      ];
      expect(after, before, reason: 'both masks survive the full round trip');
      expect(entryRows(await exportDatabaseToJson(db)), entryRows(json));
    },
  );
}
