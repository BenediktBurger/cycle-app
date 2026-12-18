/// Write-side CRUD seam for "Unfruchtbare Zeit am Zyklusanfang" entries.
///
/// The UI never touches the database directly: saves and deletes go through
/// this writer, and a date-changing edit moves the entry in one transaction.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/date_only.dart';
import '../domain/infertile_start.dart';
import 'database.dart';

part 'infertile_start.g.dart';

/// Persists effective-dated infertile-start entries. A save that changes an
/// entry's effective date deletes the old day and upserts the target day
/// inside one database transaction, so a failed target write rolls the
/// deletion back.
@Riverpod(keepAlive: true)
InfertileStartWriter infertileStartWriter(Ref ref) => InfertileStartWriter(ref);

final class InfertileStartWriter {
  InfertileStartWriter(this._ref);

  final Ref _ref;

  Future<void> save({
    required DateTime effectiveFrom,
    required int days,
    String? note,
    RuleSnapshot? ruleAtEntry,
    DateTime? replacingEffectiveFrom,
  }) async {
    final db = await _ref.read(databaseProvider.future);
    final target = DateOnly.normalize(effectiveFrom);
    final old = replacingEffectiveFrom == null
        ? null
        : DateOnly.normalize(replacingEffectiveFrom);
    await db.transaction(() async {
      if (old != null && !DateOnly.sameDay(old, target)) {
        await db.infertileStartEntriesDao.deleteByDate(old);
      }
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: target,
        days: days,
        note: note,
        ruleAtEntry: ruleAtEntry,
      );
    });
  }

  Future<void> delete(DateTime effectiveFrom) async {
    final db = await _ref.read(databaseProvider.future);
    await db.infertileStartEntriesDao.deleteByDate(effectiveFrom);
  }
}
