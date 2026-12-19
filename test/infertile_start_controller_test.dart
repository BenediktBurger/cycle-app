// The write-side CRUD seam for "Unfruchtbare Zeit am Zyklusanfang":
// save/delete go through the provider (never the UI directly), normalize
// dates/notes, and move an edited entry to a new date inside ONE database
// transaction (delete old + upsert target).
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';
import 'support/faulty_db.dart';

ProviderContainer _containerFor(CycleDatabase db) {
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWith((ref) async {
        ref.onDispose(db.close);
        return db;
      }),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('infertile start writer', () {
    test(
      'save normalizes date and note and delete removes the entry',
      () async {
        final db = inMemoryCycleDatabase();
        final container = _containerFor(db);
        final writer = container.read(infertileStartWriterProvider);

        await writer.save(
          effectiveFrom: DateTime(2026, 3, 1, 14, 30),
          days: 8,
          note: '  Postpill  ',
        );

        final stored = await db.infertileStartEntriesDao.allEntries();
        expect(stored, hasLength(1));
        expect(stored.single.effectiveFrom, DateTime.utc(2026, 3, 1));
        expect(stored.single.days, 8);
        expect(stored.single.note, 'Postpill');

        await writer.delete(DateTime.utc(2026, 3, 1));
        expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
      },
    );

    test('editing an entry to a new date moves it (old date removed, target '
        'written)', () async {
      final db = inMemoryCycleDatabase();
      final container = _containerFor(db);
      final writer = container.read(infertileStartWriterProvider);
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime.utc(2026, 3, 1),
        days: 6,
        note: 'Alt',
      );

      await writer.save(
        effectiveFrom: DateTime.utc(2026, 4, 1),
        days: 8,
        note: 'Neu',
        replacingEffectiveFrom: DateTime.utc(2026, 3, 1),
      );

      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored, hasLength(1));
      expect(stored.single.effectiveFrom, DateTime.utc(2026, 4, 1));
      expect(stored.single.days, 8);
      expect(stored.single.note, 'Neu');
    });

    test('moving onto an occupied date replaces the target row and removes '
        'the old date', () async {
      final db = inMemoryCycleDatabase();
      final container = _containerFor(db);
      final writer = container.read(infertileStartWriterProvider);
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime.utc(2026, 3, 1),
        days: 6,
        note: 'Alt',
      );
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime.utc(2026, 4, 1),
        days: 4,
        note: 'Ziel',
      );

      await writer.save(
        effectiveFrom: DateTime.utc(2026, 4, 1),
        days: 9,
        note: 'Neu',
        replacingEffectiveFrom: DateTime.utc(2026, 3, 1),
      );

      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored, hasLength(1));
      expect(stored.single.effectiveFrom, DateTime.utc(2026, 4, 1));
      expect(stored.single.days, 9);
      expect(stored.single.note, 'Neu');
    });

    test('a failed target write rolls back the deleted old date', () async {
      final db = FaultyCycleDatabase();
      final container = _containerFor(db);
      final writer = container.read(infertileStartWriterProvider);
      await db.infertileStartEntriesDao.upsertByDate(
        effectiveFrom: DateTime.utc(2026, 3, 1),
        days: 6,
        note: 'Alt',
      );
      db.failInfertileStartUpsert = true;

      await expectLater(
        writer.save(
          effectiveFrom: DateTime.utc(2026, 4, 1),
          days: 8,
          note: 'Neu',
          replacingEffectiveFrom: DateTime.utc(2026, 3, 1),
        ),
        throwsA(isA<StateError>()),
      );

      final stored = await db.infertileStartEntriesDao.allEntries();
      expect(stored, hasLength(1));
      expect(
        stored.single.effectiveFrom,
        DateTime.utc(2026, 3, 1),
        reason: 'the delete and the target upsert share one transaction',
      );
      expect(stored.single.days, 6);
      expect(
        await db.infertileStartEntriesDao.entryFor(DateTime.utc(2026, 4, 1)),
        isNull,
      );
    });
  });
}
