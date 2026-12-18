// Dialog validation of the shared infertile-start days upper bound.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/database.dart';
import '../support/viewport.dart';

Finder card() => find.byKey(const ValueKey('infertileStartCard'));
Finder addButton() => find.byKey(const ValueKey('infertileStartAddButton'));
Finder dialog() => find.byType(AlertDialog);
Finder daysField() =>
    find.byKey(const ValueKey('infertileStartDialogDaysField'));
Finder noteField() =>
    find.byKey(const ValueKey('infertileStartDialogNoteField'));
Finder daysError() =>
    find.byKey(const ValueKey('infertileStartDialogDaysError'));
Finder saveButton() => find.byKey(const ValueKey('infertileStartDialogSave'));

Future<CycleDatabase> openAddDialog(WidgetTester tester) async {
  useTallSurface(tester, width: 900, height: 4200);
  late CycleDatabase db;
  await tester.pumpWidget(
    settingsHarness(
      locale: const Locale('de'),
      seed: (database) async {
        db = database;
        await database.marksDao.addMark(
          DateTime.utc(2026, 3, 1),
          CycleMarkTypes.cycleStart,
        );
      },
      now: () => DateTime.utc(2026, 3, 5),
    ),
  );
  await tester.pumpAndSettle();
  await scrollSettingsCardIntoView(tester, card());
  await tester.tap(addButton());
  await tester.pumpAndSettle();
  return db;
}

void main() {
  testWidgets('days above the realistic maximum are rejected while the '
      'boundary value saves', (WidgetTester tester) async {
    final db = await openAddDialog(tester);

    await tester.enterText(daysField(), '401');
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    expect(dialog(), findsOneWidget);
    expect(daysError(), findsOneWidget);
    expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);

    await tester.enterText(daysField(), '400');
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    expect(dialog(), findsNothing);
    final stored = await db.infertileStartEntriesDao.allEntries();
    expect(stored.single.days, 400);
  });

  testWidgets('the note field caps input at the shared note length bound', (
    WidgetTester tester,
  ) async {
    final db = await openAddDialog(tester);

    expect(
      tester.widget<TextField>(noteField()).maxLength,
      maxInfertileStartNoteLength,
    );
    await tester.enterText(
      noteField(),
      'x' * (maxInfertileStartNoteLength + 50),
    );
    await tester.pump();
    expect(
      tester.widget<TextField>(noteField()).controller!.text.length,
      maxInfertileStartNoteLength,
    );
    await tester.enterText(daysField(), '5');
    await tester.tap(saveButton());
    await tester.pumpAndSettle();

    final stored = await db.infertileStartEntriesDao.allEntries();
    expect(stored.single.note, 'x' * maxInfertileStartNoteLength);
  });
}
