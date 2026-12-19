// The settings card's stream availability states: pending input streams keep
// the content and suggestion in a loading state instead of rendering masked
// empty data, and a failed history or cycle-input read shows a retryable error
// that restores the real content.
import 'dart:async';

import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/providers.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/infertile_start_harness.dart';
import '../support/provider_fixtures.dart';

void main() {
  final cycleStart = DateTime.utc(2026, 3, 1);
  final today = DateTime.utc(2026, 3, 5);

  testWidgets('a failed history read shows a retryable error instead of a '
      'false empty state', (WidgetTester tester) async {
    final retry = StreamRetryFixture<InfertileStartEntry>(const []);
    final db = await openCard(
      tester,
      seed: (database) => seedCycleStart(database, cycleStart),
      now: () => today,
      overrides: [
        infertileStartEntriesProvider.overrideWith((ref) => retry.stream()),
      ],
    );

    await tester.pumpAndSettle();
    final loadError = streamLoadError('infertileStartEntries');
    expect(loadError, findsOneWidget);
    expect(
      find.text(deL10n.settingsInfertileStartCurrentNoEntry),
      findsNothing,
    );
    expect(find.text(deL10n.settingsInfertileStartHistoryEmpty), findsNothing);

    await tester.tap(streamRetryButton('infertileStartEntries'));
    await tester.pumpAndSettle();

    expect(loadError, findsNothing);
    expect(
      find.text(deL10n.settingsInfertileStartCurrentNoEntry),
      findsOneWidget,
    );
    expect(
      find.text(deL10n.settingsInfertileStartHistoryEmpty),
      findsOneWidget,
    );
    expect(await db.infertileStartEntriesDao.allEntries(), isEmpty);
  });

  testWidgets('pending history shows a loading state instead of false empty '
      'states and keeps the add action available', (WidgetTester tester) async {
    final history = StreamController<List<InfertileStartEntry>>();
    addTearDown(history.close);
    await openCard(
      tester,
      seed: (database) => seedCycleStart(database, cycleStart),
      now: () => today,
      overrides: [
        infertileStartEntriesProvider.overrideWith((ref) => history.stream),
      ],
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(loading(), findsOneWidget);
    expect(currentValue(), findsNothing);
    expect(
      find.text(deL10n.settingsInfertileStartCurrentNoCycle),
      findsNothing,
    );
    expect(
      find.text(deL10n.settingsInfertileStartCurrentNoEntry),
      findsNothing,
    );
    expect(find.text(deL10n.settingsInfertileStartHistoryEmpty), findsNothing);
    expect(addButton(), findsOneWidget);

    history.add(const <InfertileStartEntry>[]);
    await tester.pumpAndSettle();

    expect(loading(), findsNothing);
    expect(currentValue(), findsOneWidget);
    expect(
      find.text(deL10n.settingsInfertileStartCurrentNoEntry),
      findsOneWidget,
    );
    expect(
      find.text(deL10n.settingsInfertileStartHistoryEmpty),
      findsOneWidget,
    );
  });

  testWidgets('pending daily entries or marks keep the suggestion loading '
      'until they deliver', (WidgetTester tester) async {
    final cycleMark = CycleMark(
      date: cycleStart,
      type: CycleMarkTypes.cycleStart,
    );
    final entry = InfertileStartEntry(effectiveFrom: cycleStart, days: 5);
    for (final pendingScope in ['entries', 'marks']) {
      final entries = StreamController<List<DailyEntry>>();
      final marks = StreamController<List<CycleMark>>();
      await openCard(
        tester,
        now: () => today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
        overrides: [
          dailyEntriesProvider.overrideWith(
            (ref) => pendingScope == 'entries'
                ? entries.stream
                : Stream.value(const <DailyEntry>[]),
          ),
          marksProvider.overrideWith(
            (ref) => pendingScope == 'marks'
                ? marks.stream
                : Stream.value([cycleMark]),
          ),
          infertileStartEntriesProvider.overrideWith(
            (ref) => Stream.value([entry]),
          ),
        ],
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(loading(), findsOneWidget, reason: 'pending $pendingScope');
      expect(cardLiveCheck(), findsNothing, reason: 'pending $pendingScope');

      if (pendingScope == 'entries') {
        entries.add(const <DailyEntry>[]);
      } else {
        marks.add([cycleMark]);
      }
      await tester.pumpAndSettle();

      expect(loading(), findsNothing, reason: 'delivered $pendingScope');
      expect(
        cardLiveCheck(),
        findsOneWidget,
        reason: 'delivered $pendingScope',
      );

      unawaited(entries.close());
      unawaited(marks.close());
    }
  });

  testWidgets('a failed daily-entries or marks read shows a retryable error '
      'and restores the suggestion after retry', (WidgetTester tester) async {
    final cycleMark = CycleMark(
      date: cycleStart,
      type: CycleMarkTypes.cycleStart,
    );
    final entry = InfertileStartEntry(effectiveFrom: cycleStart, days: 5);

    Future<void> expectRetry(String scope, List<Override> overrides) async {
      await openCard(
        tester,
        now: () => today,
        observedCyclesOutsideApp: 12,
        shortestCycleLengthOutsideApp: 30,
        overrides: overrides,
      );

      final loadError = streamLoadError(scope);
      expect(loadError, findsOneWidget);
      expect(cardLiveCheck(), findsNothing);
      expect(loading(), findsNothing);

      await tester.tap(streamRetryButton(scope));
      await tester.pumpAndSettle();

      expect(loadError, findsNothing);
      expect(loading(), findsNothing);
      expect(cardLiveCheck(), findsOneWidget);
    }

    final entriesRetry = StreamRetryFixture<DailyEntry>(const []);
    await expectRetry('entries', [
      dailyEntriesProvider.overrideWith((ref) => entriesRetry.stream()),
      marksProvider.overrideWith((ref) => Stream.value([cycleMark])),
      infertileStartEntriesProvider.overrideWith(
        (ref) => Stream.value([entry]),
      ),
    ]);

    final marksRetry = StreamRetryFixture<CycleMark>([cycleMark]);
    await expectRetry('marks', [
      dailyEntriesProvider.overrideWith(
        (ref) => Stream.value(const <DailyEntry>[]),
      ),
      marksProvider.overrideWith((ref) => marksRetry.stream()),
      infertileStartEntriesProvider.overrideWith(
        (ref) => Stream.value([entry]),
      ),
    ]);
  });
}
