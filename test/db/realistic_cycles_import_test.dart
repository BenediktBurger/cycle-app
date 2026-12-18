// Lean DB-import canary for the realistic-cycles.json sample: pinned counts and
// one cycle's spot checks only; behavior tests live in the export/import suites.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/export_adapter.dart';
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/export_import.dart' show formatIsoDay;
import 'package:cycle_app/domain/models.dart';

void main() {
  late CycleDatabase db;

  setUp(() {
    db = CycleDatabase(NativeDatabase.memory());
    addTearDown(db.close);
  });

  String fixtureRaw() =>
      File('examples/realistic-cycles.json').readAsStringSync();

  /// The stored day row for an ISO date, as the domain object.
  Future<DailyEntry> dayRow(String iso) async {
    final rows = await db.entriesDao.allEntries();
    return rows
        .map(dailyEntryFromDrift)
        .singleWhere((e) => formatIsoDay(e.date) == iso);
  }

  group('realistic cycles export through importJsonToDatabase', () {
    test('first import stores the 304 fixture days and the 52 marks', () async {
      final summary = await importJsonToDatabase(db, fixtureRaw());

      expect(summary.entriesNew, 304);
      expect(summary.entriesOverwritten, 0);
      expect(summary.entriesInvalid, 0);
      expect(summary.marksNew, 52);
      expect(summary.marksSkipped, 0);
      expect(summary.marksInvalid, 0);

      final rows = await db.entriesDao.allEntries();
      expect(rows, hasLength(304));

      final marks = await db.marksDao.allMarks();
      expect(marks, hasLength(52));
    });

    test(
      'the first cycle day-1 bleeding and marks survive the import',
      () async {
        await importJsonToDatabase(db, fixtureRaw());

        final firstDay = await dayRow('2026-01-05');
        expect(firstDay.bleeding, Bleeding.maximum);

        final cycleStarts = (await db.marksDao.marksForDay(
          DateTime(2026, 1, 5),
        )).where((m) => m.markType == 'cycleStart');
        expect(cycleStarts, hasLength(1));
        expect(cycleStarts.single.author, 'user');

        final mucusPeaks = (await db.marksDao.marksForDay(
          DateTime(2026, 1, 17),
        )).where((m) => m.markType == 'mucusPeakDay');
        expect(mucusPeaks, hasLength(1));
        expect(mucusPeaks.single.author, 'user');

        final rises = (await db.marksDao.marksForDay(
          DateTime(2026, 1, 18),
        )).where((m) => m.markType == 'temperatureRise');
        expect(rises, hasLength(1));
        expect(rises.single.author, 'user');
      },
    );
  });
}
