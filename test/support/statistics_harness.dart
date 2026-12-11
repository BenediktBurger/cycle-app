// Shared fixtures and the pump harness for the Statistik screen widget tests.
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/l10n/app_localizations.dart';
import 'package:cycle_app/providers.dart';
import 'package:cycle_app/ui/statistics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'provider_fixtures.dart';

DateTime m(int month, int day) => DateTime.utc(2026, month, day);

/// Two marked cycles: a closed 28-day first cycle and an open second one.
List<DailyEntry> screenEntries() => [
  DailyEntry(date: m(3, 1), bbtC: 36.4, bleeding: Bleeding.heavy),
  DailyEntry(date: m(3, 2), bbtC: 36.4, bleeding: Bleeding.medium),
  DailyEntry(date: m(3, 3), bbtC: 36.4, bleeding: Bleeding.light),
  DailyEntry(date: m(3, 4), bbtC: 36.4),
  DailyEntry(date: m(3, 5), bbtC: 36.4),
  DailyEntry(date: m(3, 6), bbtC: 36.4),
  DailyEntry(date: m(3, 7), bbtC: 36.4),
  DailyEntry(date: m(3, 8), bbtC: 36.4),
  DailyEntry(date: m(3, 14), bbtC: 36.7),
  DailyEntry(date: m(3, 15), bbtC: 36.7),
  DailyEntry(date: m(3, 16), bbtC: 36.7),
  DailyEntry(date: m(3, 29), bbtC: 36.4, bleeding: Bleeding.medium),
  DailyEntry(date: m(3, 30), bbtC: 36.4, bleeding: Bleeding.light),
];

List<CycleMark> screenMarks() => [
  CycleMark(date: m(3, 1), type: CycleMarkTypes.cycleStart),
  CycleMark(date: m(3, 29), type: CycleMarkTypes.cycleStart),
  CycleMark(date: m(3, 12), type: CycleMarkTypes.mucusPeakDay),
  CycleMark(date: m(3, 14), type: CycleMarkTypes.temperatureRise),
];

/// [screenMarks] plus a cycle-2 rise on its start day (the same day as its
/// peak): the six-low window has no measured low there, so cycle 2 yields
/// no circle and cycle 1's circled day stays the figure.
List<CycleMark> divergentMarks() => [
  ...screenMarks(),
  CycleMark(date: m(3, 29), type: CycleMarkTypes.mucusPeakDay),
  CycleMark(date: m(3, 29), type: CycleMarkTypes.temperatureRise),
];

Finder countCard() => find.byKey(const ValueKey('statisticsCard-cyclesCount'));
Finder metricCard(String id) => find.byKey(ValueKey('statisticsCard-$id'));
Finder helpSheet() => find.byKey(const ValueKey('statisticsHelpSheet'));

/// The cycle table's cell for [column] (`Start`, `Bleeding`, `FirstHigher`,
/// `HighPhaseDuration`, `Length`) in the fact row [index]. `matchRoot`
/// covers the bleeding cell, which keys its `Text` directly while the other
/// columns key a wrapper.
Finder cycleTableCell(String column, int index) => find.descendant(
  of: find.byKey(ValueKey('statisticsRow$column-$index')),
  matching: find.byType(Text),
  matchRoot: true,
);

/// Every title/body pair the sheet renders, in sheet order.
List<(String, String)> helpEntries(AppLocalizations l10n) => [
  (l10n.statisticsObservedCyclesTitle, l10n.statisticsHelpObservedCycles),
  (l10n.statisticsShortest, l10n.statisticsHelpShortest),
  (l10n.statisticsEarliestFirstHigher, l10n.statisticsHelpEarliestFirstHigher),
  (l10n.statisticsMetricCycleLength, l10n.statisticsHelpCycleLength),
  (l10n.statisticsDistribution, l10n.statisticsHelpDistribution),
  (l10n.statisticsMetricBleedingDuration, l10n.statisticsHelpBleedingDuration),
  (l10n.statisticsMetricFirstHigherDay, l10n.statisticsHelpFirstHigherDay),
  (
    l10n.statisticsMetricFirstHigherUntilEnd,
    l10n.statisticsHelpFirstHigherUntilEnd,
  ),
  (l10n.statisticsMinimum, l10n.statisticsHelpMinimum),
  (l10n.statisticsMaximum, l10n.statisticsHelpMaximum),
  (l10n.statisticsAverage, l10n.statisticsHelpAverage),
  (l10n.statisticsStandardDeviation, l10n.statisticsHelpStandardDeviation),
  (l10n.statisticsCycleTable, l10n.statisticsHelpCycleTable),
];

final enL10n = lookupAppLocalizations(const Locale('en'));
final deL10n = lookupAppLocalizations(const Locale('de'));

Widget harness({
  List<DailyEntry> entries = const [],
  List<CycleMark> marks = const [],
  int observedOutsideApp = 0,
  int? paperShortestCycleLength,
  int? paperEarliestFirstHigherCycleDay,
  Locale locale = const Locale('en'),
  Stream<List<DailyEntry>> Function()? entriesStreamFactory,
  Stream<List<CycleMark>> Function()? marksStreamFactory,
}) => ProviderScope(
  overrides: [
    dailyEntriesProvider.overrideWith(
      (ref) => entriesStreamFactory?.call() ?? Stream.value(entries),
    ),
    marksProvider.overrideWith(
      (ref) => marksStreamFactory?.call() ?? Stream.value(marks),
    ),
    observedCyclesPin(observedOutsideApp),
    paperShortestPin(paperShortestCycleLength),
    paperEarliestPin(paperEarliestFirstHigherCycleDay),
  ],
  child: MaterialApp(
    theme: ThemeData(colorSchemeSeed: const Color(0xFF6750A4)),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: locale,
    home: const Scaffold(body: StatistikScreen()),
  ),
);

/// Pumps [harness] over the 800×1800 surface the cards lay out at — or over
/// [surfaceSize] when a scenario pins its own width — and settles it; the
/// surface reset rides [addTearDown].
Future<void> pumpStats(
  WidgetTester tester, {
  List<DailyEntry> entries = const [],
  List<CycleMark> marks = const [],
  int observedOutsideApp = 0,
  int? paperShortestCycleLength,
  int? paperEarliestFirstHigherCycleDay,
  Locale locale = const Locale('en'),
  Stream<List<DailyEntry>> Function()? entriesStreamFactory,
  Stream<List<CycleMark>> Function()? marksStreamFactory,
  Size? surfaceSize,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize ?? const Size(800, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    harness(
      entries: entries,
      marks: marks,
      observedOutsideApp: observedOutsideApp,
      paperShortestCycleLength: paperShortestCycleLength,
      paperEarliestFirstHigherCycleDay: paperEarliestFirstHigherCycleDay,
      locale: locale,
      entriesStreamFactory: entriesStreamFactory,
      marksStreamFactory: marksStreamFactory,
    ),
  );
  await tester.pumpAndSettle();
}
