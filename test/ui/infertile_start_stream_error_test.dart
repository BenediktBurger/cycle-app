// The settings card's failed-history state: a retryable error replaces the
// false "no entry"/"no entries" empty states and restores the real empty
// state on retry.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/l10n/app_localizations.dart';
import 'package:cycle_app/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/database.dart';
import '../support/provider_fixtures.dart';
import '../support/viewport.dart';

final de = lookupAppLocalizations(const Locale('de'));

Finder card() => find.byKey(const ValueKey('infertileStartCard'));

Future<CycleDatabase> openCard(
  WidgetTester tester, {
  required Stream<List<InfertileStartEntry>> Function() stream,
  Future<void> Function(CycleDatabase db)? seed,
  DateTime Function()? now,
}) async {
  useTallSurface(tester, width: 900, height: 4200);
  late CycleDatabase db;
  await tester.pumpWidget(
    settingsHarness(
      locale: const Locale('de'),
      seed: (database) async {
        db = database;
        await seed?.call(database);
      },
      now: now,
      overrides: [
        infertileStartEntriesProvider.overrideWith((ref) => stream()),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await scrollSettingsCardIntoView(tester, card());
  return db;
}

void main() {
  testWidgets('a failed history read shows a retryable error instead of a '
      'false empty state', (WidgetTester tester) async {
    final retry = StreamRetryFixture<InfertileStartEntry>(const []);
    final db = await openCard(
      tester,
      stream: retry.stream,
      seed: (database) => database.marksDao.addMark(
        DateTime.utc(2026, 3, 1),
        CycleMarkTypes.cycleStart,
      ),
      now: () => DateTime.utc(2026, 3, 5),
    );

    final loadError = find.descendant(
      of: card(),
      matching: find.byKey(
        const ValueKey('infertileStartEntriesStreamLoadError'),
      ),
    );
    expect(loadError, findsOneWidget);
    expect(find.text(de.settingsInfertileStartCurrentNoEntry), findsNothing);
    expect(find.text(de.settingsInfertileStartHistoryEmpty), findsNothing);

    await tester.tap(
      find.descendant(
        of: card(),
        matching: find.byKey(
          const ValueKey('infertileStartEntriesStreamRetryButton'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(retry.attempts, 2);
    expect(loadError, findsNothing);
    expect(find.text(de.settingsInfertileStartCurrentNoEntry), findsOneWidget);
    expect(find.text(de.settingsInfertileStartHistoryEmpty), findsOneWidget);
    expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
  });
}
