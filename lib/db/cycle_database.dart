// The app's drift database (schema version 17, profile-free).
//
// File organization: the DAO files (entries_dao.dart, marks_dao.dart,
// measurement_methods_dao.dart, infertile_start_entries_dao.dart,
// settings_dao.dart) are
// PARTS of this library. That is the standard drift layout when DAOs
// reference generated data classes — drift writes all data
// classes/companions and the _$DaoMixin classes into a single
// cycle_database.g.dart, and parts share the library's scope. Tables live in
// lib/db/tables.dart, converters in lib/db/converters.dart, and the
// drift <-> lib/domain conversion in lib/db/mappers.dart.
//
// This file (core schema + DAOs) deliberately stays free of Flutter and
// platform-opening imports so it compiles for pure-Dart host scripts
// (tool/*_smoke.dart) and tests. Platform-specific database opening lives in
// lib/db/database_opener.dart (the single place importing drift_flutter).
import 'package:drift/drift.dart';

import '../domain/date_only.dart';
import '../domain/infertile_start.dart';
import '../domain/measurement_method.dart';
import '../domain/models.dart';
import 'converters.dart';
import 'mappers.dart';
import 'tables.dart';

part 'cycle_database.g.dart';

part 'entries_dao.dart';
part 'infertile_start_entries_dao.dart';
part 'marks_dao.dart';
part 'measurement_methods_dao.dart';
part 'settings_dao.dart';

@DriftDatabase(
  tables: [
    CycleEntries,
    UserMarks,
    AppSettings,
    MeasurementMethods,
    InfertileStartEntries,
  ],
  daos: [
    EntriesDao,
    MarksDao,
    MeasurementMethodsDao,
    InfertileStartEntriesDao,
    SettingsDao,
  ],
)
class CycleDatabase extends _$CycleDatabase {
  // Accepts any QueryExecutor; tests pass NativeDatabase.memory(), the
  // platform wiring (lib/db/database_opener.dart) passes a lazy
  // native/wasm executor.
  CycleDatabase(super.executor);

  /// A UI-level reset (the settings pane's danger card): deletes everything
  /// from the TRACKED data tables — cycle_entries, user_marks,
  /// measurement_methods and infertile_start_entries, all inside ONE
  /// transaction (all-or-nothing) — and reports the removed row counts. It
  /// is deliberately NOT part of the domain export/import module
  /// (that one transfers data; this wipes it) and it deliberately touches
  /// NO app_settings row: settings are user choices (language, theme,
  /// temperature range…), and the onboarding flag must stay so the
  /// completed welcome page does not replay after a data wipe.
  Future<({int entries, int marks, int methods, int infertileStarts})>
  deleteAllTrackedData() {
    return transaction(() async {
      final entries = await entriesDao.deleteAll();
      final marks = await marksDao.deleteAll();
      final methods = await measurementMethodsDao.deleteAll();
      final infertileStarts = await infertileStartEntriesDao.deleteAll();
      return (
        entries: entries,
        marks: marks,
        methods: methods,
        infertileStarts: infertileStarts,
      );
    });
  }

  @override
  int get schemaVersion => 17;

  /// Whether `cycle_entries` already carries [column]. A resumed upgrade can
  /// rerun an ADD COLUMN after it committed but before user_version advanced;
  /// ADD COLUMN is not idempotent.
  Future<bool> _cycleEntryColumnExists(String column) async {
    final rows = await customSelect('PRAGMA table_info(cycle_entries)').get();
    return rows.any((row) => row.data['name'] == column);
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      // Every upgrade is a graceful, incremental migration: one schema
      // version step at a time, never dropping or recreating anything,
      // so user data always survives (ADR-0005, amendment 2026-09-22 —
      // destructive upgrades are no longer permitted).
      //
      // Files OLDER than v9 have no migration promise (they are
      // pre-release artifacts whose table layouts were never published
      // and are not reconstructed anywhere): the supported steps below
      // still run best-effort for them, nothing is erased, and their
      // old-shaped/orphaned tables are simply left untouched.
      if (from < 10) {
        // The only SQL delta of v9 → v10: the app_settings key-value
        // table appears (ADR-0010); no data is transformed.
        await m.createTable(appSettings);
      }
      // v10 → v11 changed no SQL: the bleeding vocabulary gained its
      // level-5 member at the converter level, and the bleeding column's
      // INTEGER DDL is unchanged (ADR-0010) — nothing to migrate.

      if (from < 12) {
        // The `bleeding` column joins the engine-CHECK-guarded columns:
        // SQLite cannot add a CHECK to a column in place, so drift
        // recreates the table from the new definition and copies the rows
        // (the unique index is re-established with the table). The
        // `custom_marks` (v14) and `sex_contraception_timings` (v17)
        // columns do not exist in a pre-v12 file yet, so they are listed
        // as new to keep the row copy off them; a pre-existing
        // out-of-range bleeding row makes the copy fail loudly — no
        // clamping, no dropped row: the fail-loud reading of such corrupt
        // data is the settled posture (ADR-0005, update 2026-09-25).
        await m.alterTable(
          TableMigration(
            cycleEntries,
            newColumns: [
              cycleEntries.customMarks,
              cycleEntries.sexContraceptionTimings,
            ],
          ),
        );
      }

      // Each future schema-version bump adds its own guarded block here
      // (e.g. `if (from < N) { ... }`), using Migrator helpers
      // (createTable, addColumn, alterTable, …) or a raw `customStatement`
      // for data rewrites; disruptive table shape changes copy data into
      // the new table instead of dropping anything. Skipped steps (from
      // several versions behind) run every missing block in order, so any
      // distance migrates step-wise.

      if (from < 13) {
        // The methods snapshot table is NEW in v13 (no SELECT data is
        // transformed): an existing install's tracked data is untouched,
        // older-version files simply did not store methods yet. createTable
        // is IF NOT EXISTS, but drift's createIndex is a plain CREATE INDEX,
        // so a resumed upgrade needs the idempotent statement.
        await m.createTable(measurementMethods);
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS '
          'measurement_methods_date_unique '
          'ON measurement_methods (date)',
        );
      }

      // The custom_marks column is NEW in v14 (see lib/db/tables.dart for
      // the stored shape): a nullable ADD COLUMN needs no data copy, and
      // a pre-v12 file already gains it with the table recreation above.
      // A resumed upgrade can rerun this step after the column committed,
      // so check for it first.
      if (from >= 12 && from < 14) {
        if (!await _cycleEntryColumnExists('custom_marks')) {
          await m.addColumn(cycleEntries, cycleEntries.customMarks);
        }
      }

      // v15 rewrites the temperature-rise mark token. The literals are
      // deliberate: a migration describes the bytes that were on disk, so
      // it must not follow the current constants.
      if (from < 15) {
        // Both spellings on one day are one mark; dropping the legacy twin
        // keeps the rename from colliding.
        await customStatement(
          "DELETE FROM user_marks "
          "WHERE mark_type = 'firstHigherMeasurement' "
          "AND entry_date IN ("
          "SELECT entry_date FROM user_marks "
          "WHERE mark_type = 'temperatureRise'"
          ")",
        );
        await customStatement(
          "UPDATE user_marks SET mark_type = 'temperatureRise' "
          "WHERE mark_type = 'firstHigherMeasurement'",
        );
      }

      if (from < 16) {
        // The infertile-start history table is NEW in v16; existing tracked
        // data is untouched. Its effective-day unique index belongs to the
        // same delta and is created idempotently: drift's createIndex emits a
        // plain CREATE INDEX, which would fail if an interrupted upgrade left
        // the index behind without recording the new user_version.
        await m.createTable(infertileStartEntries);
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS '
          'infertile_start_entries_effective_from_unique '
          'ON infertile_start_entries (effective_from)',
        );
      }

      // Schema versions 12–16 gain the column here; a pre-v12 file receives
      // it during the table recreation above. The column is NOT NULL with its
      // own default, so the ADD COLUMN needs no data copy. The same
      // resumability guard as the v14 step applies.
      if (from >= 12 && from < 17) {
        if (!await _cycleEntryColumnExists('sex_contraception_timings')) {
          await m.addColumn(cycleEntries, cycleEntries.sexContraceptionTimings);
        }
      }
    },
    // SQLite only enforces FOREIGN KEY constraints when the pragma is
    // enabled for the connection; make that explicit. Idempotent if
    // drift's defaults already set it. (There are no foreign keys left
    // in the profile-free schema; the pragma costs nothing.)
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );
}
