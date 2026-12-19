// InfertileStartEntriesDao: effective-day-keyed history of the user's
// "Unfruchtbare Zeit am Zyklusanfang". Part of the cycle_database.dart
// library — see its header.
//
// Effective-day-keyed: an entry is identified by its calendar day alone (the
// (effective_from) unique index is the whole key).

part of 'cycle_database.dart';

@DriftAccessor(tables: [InfertileStartEntries])
class InfertileStartEntriesDao extends DatabaseAccessor<CycleDatabase>
    with _$InfertileStartEntriesDaoMixin {
  InfertileStartEntriesDao(super.db);

  /// Reads the entry effective on [effectiveFrom]; null when absent.
  Future<InfertileStartEntryRow?> entryFor(DateTime effectiveFrom) {
    return (select(infertileStartEntries)..where(
          (t) => t.effectiveFrom.equalsValue(DateOnly.normalize(effectiveFrom)),
        ))
        .getSingleOrNull();
  }

  /// Inserts the entry, or FULLY replaces the row for the same effective day:
  /// every field is written as given (a null note or snapshot clears the
  /// stored value), the existing id and created_at are kept, updated_at is
  /// bumped to now. [note] and [effectiveFrom] are normalized through the
  /// domain entry constructor before writing.
  Future<InfertileStartEntryRow> upsertByDate({
    required DateTime effectiveFrom,
    required int days,
    String? note,
    RuleSnapshot? ruleAtEntry,
  }) {
    final entry = InfertileStartEntry(
      effectiveFrom: effectiveFrom,
      days: days,
      note: note,
      ruleAtEntry: ruleAtEntry,
    );
    final companion = infertileStartEntryToCompanion(entry);
    return transaction(() async {
      final existing = await entryFor(entry.effectiveFrom);
      final now = DateTime.now();
      if (existing == null) {
        final id = await into(infertileStartEntries).insert(
          companion.copyWith(createdAt: Value(now), updatedAt: Value(now)),
        );
        return (select(
          infertileStartEntries,
        )..where((t) => t.id.equals(id))).getSingle();
      }
      await (update(infertileStartEntries)
            ..where((t) => t.id.equals(existing.id)))
          .write(companion.copyWith(updatedAt: Value(now)));
      return (select(
        infertileStartEntries,
      )..where((t) => t.id.equals(existing.id))).getSingle();
    });
  }

  /// Deletes the entry stored for [effectiveFrom]. Returns the number of
  /// removed rows (0 or 1).
  Future<int> deleteByDate(DateTime effectiveFrom) {
    return (delete(infertileStartEntries)..where(
          (t) => t.effectiveFrom.equalsValue(DateOnly.normalize(effectiveFrom)),
        ))
        .go();
  }

  /// All entries, ordered ascending by effective day (whole history — export
  /// and PDF support).
  Future<List<InfertileStartEntryRow>> allEntries() {
    return (select(
      infertileStartEntries,
    )..orderBy([(t) => OrderingTerm.asc(t.effectiveFrom)])).get();
  }

  /// Stream of every entry, ordered ascending by effective day — the
  /// whole-history companion to EntriesDao.watchAll.
  Stream<List<InfertileStartEntryRow>> watchAll() {
    return (select(
      infertileStartEntries,
    )..orderBy([(t) => OrderingTerm.asc(t.effectiveFrom)])).watch();
  }

  /// Deletes EVERY entry row. Returns the number of removed rows.
  Future<int> deleteAll() => delete(infertileStartEntries).go();
}
