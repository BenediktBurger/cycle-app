// The edit dialog's date picker accepts imported entries dated outside the
// common 2000–2100 range instead of hitting Flutter's initialDate assertion.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/database.dart';
import '../support/viewport.dart';

Finder card() => find.byKey(const ValueKey('infertileStartCard'));
Finder dialog() => find.byType(AlertDialog);
Finder editButton(String iso) =>
    find.byKey(ValueKey('infertileStartRowEdit-$iso'));
Finder dateButton() =>
    find.byKey(const ValueKey('infertileStartDialogDateButton'));

Future<CycleDatabase> openCard(
  WidgetTester tester,
  List<InfertileStartEntry> entries,
) async {
  useTallSurface(tester, width: 900, height: 4200);
  late CycleDatabase db;
  await tester.pumpWidget(
    settingsHarness(
      locale: const Locale('de'),
      seed: (database) async {
        db = database;
        await seedInfertileStartEntries(database, entries);
      },
      now: () => DateTime.utc(2026, 3, 5),
    ),
  );
  await tester.pumpAndSettle();
  await scrollSettingsCardIntoView(tester, card());
  return db;
}

Future<void> openPicker(WidgetTester tester, DateTime day) async {
  await tester.tap(editButton(formatIsoDate(day)));
  await tester.pumpAndSettle();
  expect(dialog(), findsOneWidget);
  await tester.tap(dateButton());
  await tester.pumpAndSettle();
  expect(find.byType(DatePickerDialog), findsOneWidget);
}

void main() {
  testWidgets('an imported old entry opens the date picker', (
    WidgetTester tester,
  ) async {
    final day = DateTime.utc(1990, 5, 15);
    await openCard(tester, [InfertileStartEntry(effectiveFrom: day, days: 4)]);
    await openPicker(tester, day);
  });

  testWidgets('an imported future entry opens the date picker', (
    WidgetTester tester,
  ) async {
    final day = DateTime.utc(2200, 5, 15);
    await openCard(tester, [InfertileStartEntry(effectiveFrom: day, days: 4)]);
    await openPicker(tester, day);
  });
}
