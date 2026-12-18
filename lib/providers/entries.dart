/// Live entry, mark and measurement-method streams and the earliest tracked
/// instant.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../db/mappers.dart';
import '../domain/infertile_start.dart';
import '../domain/marks.dart';
import '../domain/measurement_method.dart';
import '../domain/models.dart';
import 'database.dart';

part 'entries.g.dart';

/// Live stream of the tracked days (as pure domain models) — the single
/// source of truth behind Tagebuch, Zyklus and Statistik screens. Re-emits
/// on every write.
@riverpod
Stream<List<DailyEntry>> dailyEntries(Ref ref) async* {
  final db = await ref.watch(databaseProvider.future);
  yield* db.entriesDao.watchAll().map(
    (rows) => rows.map(dailyEntryFromDrift).toList(),
  );
}

/// Live stream of the user-placed marks (as pure domain models) — the read
/// side of the evaluation feature (Mode M, the counterpart to
/// [dailyEntriesProvider]). Re-emits on every mark write (add/remove);
/// consumers recompute the derived evaluation (baseline, circled higher
/// measurements, „Sicher unfruchtbare Zeit“) from it at render time —
/// never from a persisted copy, per ADR-0001.
@riverpod
Stream<List<CycleMark>> marks(Ref ref) async* {
  final db = await ref.watch(databaseProvider.future);
  yield* db.marksDao.watchAll().map(
    (rows) => rows.map(cycleMarkFromDrift).toList(),
  );
}

/// Live stream of the measurement-method snapshots (as pure domain models)
/// — the state history of the TRACKED method ("from this day onwards").
/// Re-emits on every methods write; consumers derive the per-day effective
/// method from it (effectiveMeasurementMethod).
@riverpod
Stream<List<MeasurementMethodSnapshot>> measurementMethods(Ref ref) async* {
  final db = await ref.watch(databaseProvider.future);
  yield* db.measurementMethodsDao.watchAll().map(
    (rows) => rows.map(measurementSnapshotFromDrift).toList(),
  );
}

/// Live stream of the "Unfruchtbare Zeit am Zyklusanfang" entries (as pure
/// domain models). Re-emits on every write; consumers derive the per-cycle
/// effective entry from it (effectiveInfertileStartEntry).
@riverpod
Stream<List<InfertileStartEntry>> infertileStartEntries(Ref ref) async* {
  final db = await ref.watch(databaseProvider.future);
  yield* db.infertileStartEntriesDao.watchAll().map(
    (rows) => rows.map(infertileStartEntryFromDrift).toList(),
  );
}

/// The earliest moment the app tracked data: the minimum `createdAt` over
/// entries and measurement-method snapshots. A marks-only database anchors at
/// its earliest mark day because marks carry no timestamp.
///
/// The stream providers are watched only as invalidation triggers; the
/// streamed domain models carry no timestamps, so the anchor is read from the
/// tables.
@Riverpod(keepAlive: true)
Future<DateTime?> earliestTrackedDataAt(Ref ref) async {
  ref.watch(dailyEntriesProvider);
  ref.watch(marksProvider);
  ref.watch(measurementMethodsProvider);
  final db = await ref.watch(databaseProvider.future);
  final entries = await db.entriesDao.allEntries();
  final methods = await db.measurementMethodsDao.allSnapshots();
  final timestamps = <DateTime>[
    for (final entry in entries) entry.createdAt,
    for (final method in methods) method.createdAt,
  ];
  if (timestamps.isNotEmpty) return _earliest(timestamps);
  final marks = await db.marksDao.allMarks();
  if (marks.isEmpty) return null;
  return _earliest([for (final mark in marks) mark.entryDate]);
}

DateTime _earliest(List<DateTime> instants) =>
    instants.reduce((a, b) => a.isBefore(b) ? a : b).toUtc();
