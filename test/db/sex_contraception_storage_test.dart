// Storage tests for the sex_contraception_timings column: the sibling mask of
// SexTiming bits that records intercourse with contraception independently of
// sex_timings. Overlap between the two masks is legal and stored verbatim.
// On-disk migration choreography lives in test/db/migration_test.dart.
//
// Pure Dart against NativeDatabase.memory() — no platform channels. Same
// Linux system-sqlite note as test/db/cycle_database_test.dart.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/models.dart';

void main() {
  // Not final: setUp assigns a fresh in-memory database before every test
  // (closed again by the per-test tearDown registered inside setUp).
  late CycleDatabase db;

  setUp(() {
    db = CycleDatabase(NativeDatabase.memory());
    addTearDown(db.close);
  });

  group('sex_contraception_timings column', () {
    test('each SexTiming bit round-trips through the mapper', () async {
      var index = 0;
      for (final timing in SexTiming.values) {
        final date = DateTime(2026, 6, 15).add(Duration(days: index++));
        await db.entriesDao.upsertDaily(
          DailyEntry(date: date, sexContraceptionTimings: timing.bit),
        );

        final mapped = dailyEntryFromDrift(
          (await db.entriesDao.entryFor(date))!,
        );
        expect(
          mapped.sexContraceptionTimings,
          timing.bit,
          reason: '${timing.name} alone is a valid contraception mask',
        );
        expect(
          mapped.sexTimings,
          0,
          reason: 'the sibling mask never writes full intercourse',
        );
      }
    });

    test(
      'the overlap mask 7 round-trips next to a full-intercourse mask',
      () async {
        final input = DailyEntry(
          date: DateTime(2026, 6, 15),
          sexTimings: SexTiming.morning.bit | SexTiming.midday.bit,
          sexContraceptionTimings: 7,
        );
        await db.entriesDao.upsertDaily(input);

        final mapped = dailyEntryFromDrift(
          (await db.entriesDao.entryFor(DateTime(2026, 6, 15)))!,
        );
        expect(mapped, input, reason: 'both masks keep their bits');
        expect(mapped.sexTimings, 3);
        expect(mapped.sexContraceptionTimings, 7);
      },
    );

    test('raw out-of-range writes are engine-rejected', () async {
      for (final (index, bad) in [8, -1].indexed) {
        await expectLater(
          db.customStatement(
            'INSERT INTO cycle_entries (date, sex_contraception_timings) '
            'VALUES (${20000 + index}, $bad)',
          ),
          throwsA(isA<Exception>()),
          reason: '$bad is outside the 3-bit vocabulary',
        );
      }
      // Sanity: the whole vocabulary goes through.
      await db.customStatement(
        'INSERT INTO cycle_entries (date, sex_contraception_timings) '
        'VALUES (20002, 7)',
      );
    });

    test('a row written without the field reads 0', () async {
      await db.customStatement(
        'INSERT INTO cycle_entries (date) VALUES (20000)',
      );
      final raw = await db
          .customSelect('SELECT sex_contraception_timings FROM cycle_entries')
          .getSingle();
      expect(
        raw.data['sex_contraception_timings'],
        0,
        reason: 'no contraception recorded is the default, not an error',
      );
      final mapped = dailyEntryFromDrift(
        (await db.entriesDao.entryFor(DateTime(2024, 10, 4)))!,
      );
      expect(mapped.sexContraceptionTimings, 0);
    });
  });
}
