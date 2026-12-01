// Widget tests of what the Tagebuch entry form hands to EntriesDao at the
// save boundary: the all-default row an untouched form writes, the notes
// trim rule, and the stored-note round trip.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/diary_harness.dart';
import 'support/finders.dart';

final _now = DateTime(2026, 5, 12, 9);
final _selectedDay = DateOnly.normalize(_now);

Future<DiaryHarness> pumpForm(
  WidgetTester tester, {
  Future<void> Function(CycleDatabase db)? seed,
}) async {
  final harness = DiaryHarness(now: _now, selectedDay: _selectedDay);
  harness.tallSurface(tester);
  await tester.pumpWidget(harness.scope(seed: seed));
  await tester.pumpAndSettle();
  return harness;
}

Future<void> save(WidgetTester tester) async {
  await tester.ensureVisible(diarySaveButton());
  await tester.pumpAndSettle();
  await tester.tap(diarySaveButton());
  await tester.pumpAndSettle();
}

Future<DailyEntry> storedDay(DiaryHarness harness, DateTime day) async {
  final row = await harness.db!.entriesDao.entryFor(day);
  expect(row, isNotNull, reason: 'the saved day must exist in the database');
  return dailyEntryFromDrift(row!);
}

String notesText(WidgetTester tester) =>
    tester.widget<TextFormField>(find.byType(TextFormField)).controller!.text;

Future<void> enterNote(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.byType(TextFormField));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField), text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('saving an untouched form stores an all-default day', (
    tester,
  ) async {
    final harness = await pumpForm(tester);

    await save(tester);

    expect(
      await storedDay(harness, harness.selectedDay),
      DailyEntry(date: harness.selectedDay),
      reason: 'saving the untouched form stores an all-default day',
    );
  });

  testWidgets('notes are stored trimmed and a whitespace-only note stores no '
      'note', (tester) async {
    final harness = await pumpForm(tester);

    await enterNote(tester, '  Arzt  ');
    await save(tester);
    expect(
      (await storedDay(harness, harness.selectedDay)).notes,
      'Arzt',
      reason: 'the stored note carries no surrounding whitespace',
    );

    await enterNote(tester, '   \n\t ');
    await save(tester);
    expect(
      (await storedDay(harness, harness.selectedDay)).notes,
      isNull,
      reason: 'a whitespace-only note stores no note',
    );
  });

  testWidgets('a stored note loads into the field and survives an untouched '
      'save', (tester) async {
    final harness = await pumpForm(
      tester,
      seed: (db) => db.entriesDao.upsertDaily(
        DailyEntry(date: _selectedDay, notes: 'Arzt'),
      ),
    );

    expect(
      notesText(tester),
      'Arzt',
      reason: 'the selected day\'s stored note is loaded into the field',
    );

    await save(tester);

    expect(
      (await storedDay(harness, harness.selectedDay)).notes,
      'Arzt',
      reason: 'an untouched save keeps the loaded note',
    );
  });
}
