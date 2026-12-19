// The settings card's stream availability states: pending input streams keep
// the content and suggestion in a loading state instead of rendering masked
// empty data, and a failed history or cycle-input read shows a retryable error
// that restores the real content.
import 'dart:async';

import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/l10n/app_localizations.dart';
import 'package:cycle_app/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/database.dart';
import '../support/provider_fixtures.dart';
import '../support/viewport.dart';

final de = lookupAppLocalizations(const Locale('de'));

Finder card() => find.byKey(const ValueKey('infertileStartCard'));
Finder inCard(Finder finder) => find.descendant(of: card(), matching: finder);
Finder loading() => inCard(find.byType(CircularProgressIndicator));
Finder addButton() => find.byKey(const ValueKey('infertileStartAddButton'));
Finder currentValue() =>
    find.byKey(const ValueKey('infertileStartCurrentValue'));
Finder liveCheck() => find.byKey(const ValueKey('infertileStartLiveRuleCheck'));
Finder streamLoadError(String scope) =>
    inCard(find.byKey(ValueKey('${scope}StreamLoadError')));
Finder streamRetryButton(String scope) =>
    inCard(find.byKey(ValueKey('${scope}StreamRetryButton')));

Future<CycleDatabase> pumpCard(
  WidgetTester tester, {
  Future<void> Function(CycleDatabase db)? seed,
  DateTime Function()? now,
  int? observedCyclesOutsideApp,
  int? shortestCycleLengthOutsideApp,
  List<Override> overrides = const [],
  bool settle = true,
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
      observedCyclesOutsideApp: observedCyclesOutsideApp,
      shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
      overrides: overrides,
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
    await scrollSettingsCardIntoView(tester, card());
  } else {
    await tester.pump();
  }
  return db;
}

void main() {
  final cycleStart = DateTime.utc(2026, 3, 1);
  final today = DateTime.utc(2026, 3, 5);

  testWidgets('a failed history read shows a retryable error instead of a '
      'false empty state', (WidgetTester tester) async {
    final retry = StreamRetryFixture<InfertileStartEntry>(const []);
    final db = await pumpCard(
      tester,
      seed: (database) =>
          database.marksDao.addMark(cycleStart, CycleMarkTypes.cycleStart),
      now: () => today,
      overrides: [
        infertileStartEntriesProvider.overrideWith((ref) => retry.stream()),
      ],
    );

    await tester.pumpAndSettle();
    final loadError = streamLoadError('infertileStartEntries');
    expect(loadError, findsOneWidget);
    expect(find.text(de.settingsInfertileStartCurrentNoEntry), findsNothing);
    expect(find.text(de.settingsInfertileStartHistoryEmpty), findsNothing);

    await tester.tap(streamRetryButton('infertileStartEntries'));
    await tester.pumpAndSettle();

    expect(retry.attempts, 2);
    expect(loadError, findsNothing);
    expect(find.text(de.settingsInfertileStartCurrentNoEntry), findsOneWidget);
    expect(find.text(de.settingsInfertileStartHistoryEmpty), findsOneWidget);
    expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
  });

  testWidgets('pending history shows a loading state instead of false empty '
      'states and keeps the add action available', (WidgetTester tester) async {
    final history = StreamController<List<InfertileStartEntry>>();
    addTearDown(history.close);
    await pumpCard(
      tester,
      seed: (database) =>
          database.marksDao.addMark(cycleStart, CycleMarkTypes.cycleStart),
      now: () => today,
      overrides: [
        infertileStartEntriesProvider.overrideWith((ref) => history.stream),
      ],
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(loading(), findsOneWidget);
    expect(currentValue(), findsNothing);
    expect(find.text(de.settingsInfertileStartCurrentNoCycle), findsNothing);
    expect(find.text(de.settingsInfertileStartCurrentNoEntry), findsNothing);
    expect(find.text(de.settingsInfertileStartHistoryEmpty), findsNothing);
    expect(addButton(), findsOneWidget);

    history.add(const <InfertileStartEntry>[]);
    await tester.pumpAndSettle();

    expect(loading(), findsNothing);
    expect(currentValue(), findsOneWidget);
    expect(find.text(de.settingsInfertileStartCurrentNoEntry), findsOneWidget);
    expect(find.text(de.settingsInfertileStartHistoryEmpty), findsOneWidget);
  });

  testWidgets('pending daily entries keep the suggestion loading until the '
      'entries deliver', (WidgetTester tester) async {
    final entries = StreamController<List<DailyEntry>>();
    addTearDown(entries.close);
    await pumpCard(
      tester,
      now: () => today,
      observedCyclesOutsideApp: 12,
      shortestCycleLengthOutsideApp: 30,
      overrides: [
        dailyEntriesProvider.overrideWith((ref) => entries.stream),
        marksProvider.overrideWith(
          (ref) => Stream.value([
            CycleMark(date: cycleStart, type: CycleMarkTypes.cycleStart),
          ]),
        ),
        infertileStartEntriesProvider.overrideWith(
          (ref) => Stream.value([
            InfertileStartEntry(effectiveFrom: cycleStart, days: 5),
          ]),
        ),
      ],
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(loading(), findsOneWidget);
    expect(liveCheck(), findsNothing);

    entries.add(const <DailyEntry>[]);
    await tester.pumpAndSettle();

    expect(loading(), findsNothing);
    expect(liveCheck(), findsOneWidget);
  });

  testWidgets('pending marks keep the suggestion loading until the marks '
      'deliver', (WidgetTester tester) async {
    final marks = StreamController<List<CycleMark>>();
    addTearDown(marks.close);
    await pumpCard(
      tester,
      now: () => today,
      observedCyclesOutsideApp: 12,
      shortestCycleLengthOutsideApp: 30,
      overrides: [
        dailyEntriesProvider.overrideWith(
          (ref) => Stream.value(const <DailyEntry>[]),
        ),
        marksProvider.overrideWith((ref) => marks.stream),
        infertileStartEntriesProvider.overrideWith(
          (ref) => Stream.value([
            InfertileStartEntry(effectiveFrom: cycleStart, days: 5),
          ]),
        ),
      ],
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(loading(), findsOneWidget);
    expect(liveCheck(), findsNothing);

    marks.add([CycleMark(date: cycleStart, type: CycleMarkTypes.cycleStart)]);
    await tester.pumpAndSettle();

    expect(loading(), findsNothing);
    expect(liveCheck(), findsOneWidget);
  });

  testWidgets('a failed daily-entries read shows a retryable error and '
      'restores the suggestion after retry', (WidgetTester tester) async {
    final retry = StreamRetryFixture<DailyEntry>(const []);
    await pumpCard(
      tester,
      now: () => today,
      observedCyclesOutsideApp: 12,
      shortestCycleLengthOutsideApp: 30,
      overrides: [
        dailyEntriesProvider.overrideWith((ref) => retry.stream()),
        marksProvider.overrideWith(
          (ref) => Stream.value([
            CycleMark(date: cycleStart, type: CycleMarkTypes.cycleStart),
          ]),
        ),
        infertileStartEntriesProvider.overrideWith(
          (ref) => Stream.value([
            InfertileStartEntry(effectiveFrom: cycleStart, days: 5),
          ]),
        ),
      ],
    );

    final loadError = streamLoadError('entries');
    expect(loadError, findsOneWidget);
    expect(liveCheck(), findsNothing);
    expect(loading(), findsNothing);

    await tester.tap(streamRetryButton('entries'));
    await tester.pumpAndSettle();

    expect(retry.attempts, 2);
    expect(loadError, findsNothing);
    expect(loading(), findsNothing);
    expect(liveCheck(), findsOneWidget);
  });

  testWidgets('a failed marks read shows a retryable error and restores the '
      'suggestion after retry', (WidgetTester tester) async {
    final retry = StreamRetryFixture<CycleMark>([
      CycleMark(date: cycleStart, type: CycleMarkTypes.cycleStart),
    ]);
    await pumpCard(
      tester,
      now: () => today,
      observedCyclesOutsideApp: 12,
      shortestCycleLengthOutsideApp: 30,
      overrides: [
        dailyEntriesProvider.overrideWith(
          (ref) => Stream.value(const <DailyEntry>[]),
        ),
        marksProvider.overrideWith((ref) => retry.stream()),
        infertileStartEntriesProvider.overrideWith(
          (ref) => Stream.value([
            InfertileStartEntry(effectiveFrom: cycleStart, days: 5),
          ]),
        ),
      ],
    );

    final loadError = streamLoadError('marks');
    expect(loadError, findsOneWidget);
    expect(liveCheck(), findsNothing);
    expect(loading(), findsNothing);

    await tester.tap(streamRetryButton('marks'));
    await tester.pumpAndSettle();

    expect(retry.attempts, 2);
    expect(loadError, findsNothing);
    expect(loading(), findsNothing);
    expect(liveCheck(), findsOneWidget);
  });
}
