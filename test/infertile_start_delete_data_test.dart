// Delete-data dialog coverage for the infertile-start history: the
// confirmation pre-read counts its rows, the confirm wipes the table, and
// the settings survive.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/settings_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';

void main() {
  testWidgets(
    'the delete-data dialog counts and clears infertile-start entries while '
    'settings survive',
    (WidgetTester tester) async {
      late CycleDatabase db;
      await tester.pumpWidget(
        settingsHarness(
          seed: (database) async {
            db = database;
            await database.infertileStartEntriesDao.upsertByDate(
              effectiveFrom: DateTime.utc(2026, 9, 1),
              days: 6,
              note: 'Postpill',
            );
            final store = SettingsStore(database.settingsDao);
            await store.persistLocale(const Locale('de'));
            await store.persistEvaluatedCyclesOutsideApp(2);
          },
        ),
      );
      await tester.pumpAndSettle();

      await scrollSettingsCardIntoView(
        tester,
        find.byKey(const ValueKey('settingsDeleteDataButton')),
      );
      await tester.tap(find.byKey(const ValueKey('settingsDeleteDataButton')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('1 Eintrag zur unfruchtbaren Zeit'),
        findsOneWidget,
        reason: 'the confirmation dialog names the infertile-start rows',
      );

      await tester.tap(find.byKey(const ValueKey('deleteDataConfirm')));
      await tester.pumpAndSettle();

      expect(
        await db.infertileStartEntriesDao.allEntries(),
        isEmpty,
        reason: 'the wipe clears the infertile-start table',
      );
      expect(
        find.textContaining('1 Eintrag zur unfruchtbaren Zeit'),
        findsOneWidget,
        reason: 'the SnackBar reports the removed infertile-start count',
      );
      expect(
        await db.settingsDao.readValue(SettingKeys.locale),
        '"de"',
        reason: 'settings survive the wipe',
      );
      expect(
        await SettingsStore(
          db.settingsDao,
        ).readSetting(SettingKeys.evaluatedCyclesOutsideApp),
        2,
        reason: 'the paper-history evaluated-cycles setting survives the wipe',
      );
    },
  );
}
