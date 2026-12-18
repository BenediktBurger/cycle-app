// Dialog past-cycle warning accuracy: an unchanged stored rule snapshot is no
// warning, while a note-only edit of a past entry warns that past output can
// change.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/database.dart';
import '../support/viewport.dart';

Finder card() => find.byKey(const ValueKey('infertileStartCard'));
Finder dialog() => find.byType(AlertDialog);
Finder editButton(String iso) =>
    find.byKey(ValueKey('infertileStartRowEdit-$iso'));
Finder pastWarning() =>
    find.byKey(const ValueKey('infertileStartDialogPastWarning'));
Finder noteField() =>
    find.byKey(const ValueKey('infertileStartDialogNoteField'));

RuleSnapshot storedSnapshot() => const RuleSnapshot(
  kind: InfertileStartRuleKind.doring,
  bound: 5,
  evaluatedCycles: 14,
  inAppCompletedCycles: 16,
  observedCyclesOutsideApp: 0,
  earliestFirstHigherDay: 13,
);

Future<CycleDatabase> openCard(
  WidgetTester tester, {
  required Future<void> Function(CycleDatabase db) seed,
}) async {
  useTallSurface(tester, width: 900, height: 4200);
  late CycleDatabase db;
  await tester.pumpWidget(
    settingsHarness(
      locale: const Locale('de'),
      seed: (database) async {
        db = database;
        await seed(database);
      },
      now: () => DateTime.utc(2026, 3, 5),
    ),
  );
  await tester.pumpAndSettle();
  await scrollSettingsCardIntoView(tester, card());
  return db;
}

Future<void> openEdit(WidgetTester tester, DateTime day) async {
  await tester.tap(editButton(formatIsoDate(day)));
  await tester.pumpAndSettle();
  expect(dialog(), findsOneWidget);
}

void main() {
  final earlierCycleStart = DateTime.utc(2026, 2, 1);
  final cycleStart = DateTime.utc(2026, 3, 1);

  Future<CycleDatabase> seedPastEntry(
    CycleDatabase db, {
    String? note,
    bool withSnapshot = false,
  }) async {
    await db.marksDao.addMark(earlierCycleStart, CycleMarkTypes.cycleStart);
    await db.marksDao.addMark(cycleStart, CycleMarkTypes.cycleStart);
    await seedInfertileStartEntries(db, [
      InfertileStartEntry(
        effectiveFrom: earlierCycleStart,
        days: 6,
        note: note,
        ruleAtEntry: withSnapshot ? storedSnapshot() : null,
      ),
    ]);
    return db;
  }

  testWidgets('editing a past entry without changing date, days or note does '
      'not warn even when a rule snapshot is stored', (
    WidgetTester tester,
  ) async {
    await openCard(tester, seed: (db) => seedPastEntry(db, withSnapshot: true));
    await openEdit(tester, earlierCycleStart);

    expect(pastWarning(), findsNothing);
  });

  testWidgets('adding a note to a past entry warns that past charts and PDFs '
      'may change', (WidgetTester tester) async {
    await openCard(tester, seed: (db) => seedPastEntry(db));
    await openEdit(tester, earlierCycleStart);

    await tester.enterText(noteField(), 'Neu');
    await tester.pump();

    expect(pastWarning(), findsOneWidget);
  });
}
