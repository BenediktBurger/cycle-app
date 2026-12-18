// Memory-basis setting persistence for "Unfruchtbare Zeit am Zyklusanfang":
// the three-state user memory (aboutFourWeeks / aboutThreeWeeks / notGiven)
// lives in app_settings under SettingKeys.infertileStartMemoryBasis.
//
// Store-level tests run pure Dart against NativeDatabase.memory(); the
// hydration and write-through tests pump the real CycleApp so the settings
// registrar's table entry is exercised end to end.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/settings_store.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/main.dart';
import 'package:cycle_app/providers.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';

void main() {
  group('memory basis store', () {
    late CycleDatabase db;
    late SettingsStore store;

    setUp(() {
      db = CycleDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      store = SettingsStore(db.settingsDao);
    });

    test('an empty table loads to notGiven', () async {
      expect((await store.load()).cycleMemoryBasis, CycleMemoryBasis.notGiven);
    });

    test('every token round-trips under its key', () async {
      for (final basis in CycleMemoryBasis.values) {
        await store.persistCycleMemoryBasis(basis);
        expect(
          await store.readSetting(SettingKeys.infertileStartMemoryBasis),
          basis.name,
          reason: '${basis.name} is stored as its enum-name token',
        );
        expect((await store.load()).cycleMemoryBasis, basis);
      }
    });

    test('corrupt or unknown values fall back to notGiven without touching '
        'other settings', () async {
      await store.persistObservedCyclesOutsideApp(4);
      for (final raw in [
        '"weekly"', // unknown token
        '"AboutFourWeeks"', // wrong case is not a token
        '3', // JSON number, not a string token
        'true', // JSON bool
        'garbage{', // not JSON at all
      ]) {
        await db.settingsDao.writeValue(
          SettingKeys.infertileStartMemoryBasis,
          raw,
        );
        final snapshot = await store.load();
        expect(
          snapshot.cycleMemoryBasis,
          CycleMemoryBasis.notGiven,
          reason: 'corrupt stored value "$raw" must keep the default',
        );
        expect(
          snapshot.observedCyclesOutsideApp,
          4,
          reason: 'a corrupt row degrades only its own key',
        );
      }
    });

    test('snapshots differing only in the memory basis are unequal', () {
      const defaults = PersistedSettings.defaults();
      const aboutThreeWeeks = PersistedSettings(
        cycleMemoryBasis: CycleMemoryBasis.aboutThreeWeeks,
      );

      expect(defaults.cycleMemoryBasis, CycleMemoryBasis.notGiven);
      expect(aboutThreeWeeks == defaults, isFalse);
      expect(
        aboutThreeWeeks ==
            const PersistedSettings(
              cycleMemoryBasis: CycleMemoryBasis.aboutThreeWeeks,
            ),
        isTrue,
      );
      expect(
        aboutThreeWeeks.hashCode,
        const PersistedSettings(
          cycleMemoryBasis: CycleMemoryBasis.aboutThreeWeeks,
        ).hashCode,
      );
    });
  });

  group('memory basis registrar', () {
    testWidgets('a persisted basis hydrates into the provider on start', (
      WidgetTester tester,
    ) async {
      Future<void> seed(CycleDatabase db) => SettingsStore(
        db.settingsDao,
      ).persistCycleMemoryBasis(CycleMemoryBasis.aboutFourWeeks);

      await tester.pumpWidget(appScope(locale: const Locale('de'), seed: seed));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CycleApp)),
      );
      expect(
        container.read(cycleMemoryBasisProvider),
        CycleMemoryBasis.aboutFourWeeks,
        reason: 'the stored basis must fill the untouched provider',
      );
    });

    testWidgets('a provider change writes through to app_settings', (
      WidgetTester tester,
    ) async {
      CycleDatabase? db;
      await tester.pumpWidget(
        appScope(
          locale: const Locale('de'),
          onCreated: (created) => db = created,
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CycleApp)),
      );
      expect(
        container.read(cycleMemoryBasisProvider),
        CycleMemoryBasis.notGiven,
        reason: 'the untouched sentinel is the default memory basis',
      );

      container
          .read(cycleMemoryBasisProvider.notifier)
          .set(CycleMemoryBasis.aboutThreeWeeks);
      await tester.pumpAndSettle();

      expect(
        await SettingsStore(
          db!.settingsDao,
        ).readSetting(SettingKeys.infertileStartMemoryBasis),
        'aboutThreeWeeks',
        reason: 'a provider change must land in app_settings as its token',
      );
    });
  });
}
