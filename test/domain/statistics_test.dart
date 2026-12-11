// Domain tests: statistics arithmetic. NO fertility interpretation —
// lengths, averages, and histograms only (see lib/domain/statistics.dart).

import 'package:flutter_test/flutter_test.dart';

import 'package:cycle_app/domain/cycle_grouping.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/evaluation.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/statistics.dart';

import 'mark_fixtures.dart';
import '../support/fixtures.dart' show evaluationScenarioEntries;

DailyEntry d(
  int year,
  int month,
  int day, {
  Bleeding bleeding = Bleeding.none,
  double? bbtC,
}) {
  return DailyEntry(
    date: DateTime(year, month, day),
    bleeding: bleeding,
    bbtC: bbtC,
  );
}

// start/excludedDay: the shared domain mark fixtures (mark_fixtures.dart).

/// A user-placed mucus-peak mark on (year, month, day).
CycleMark mucusPeak(int year, int month, int day) => CycleMark(
  date: DateTime(year, month, day),
  type: CycleMarkTypes.mucusPeakDay,
);

/// A user-placed temperature-rise mark on (year, month, day).
CycleMark riseMark(int year, int month, int day) => CycleMark(
  date: DateTime(year, month, day),
  type: CycleMarkTypes.temperatureRise,
);

/// Three clean cycles: marked starts Mar 2 / Mar 30 / Apr 27 / May 25.
/// Consecutive lengths: 28, 28, 28.
List<DailyEntry> threeCycleData() => [
  d(2026, 3, 2, bleeding: Bleeding.medium),
  d(2026, 3, 3, bleeding: Bleeding.medium),
  d(2026, 3, 4),
  d(2026, 3, 30, bleeding: Bleeding.medium),
  d(2026, 4, 1),
  d(2026, 4, 10, bleeding: Bleeding.spotting),
  d(2026, 4, 27, bleeding: Bleeding.medium),
  d(2026, 5, 1),
  d(2026, 5, 25, bleeding: Bleeding.medium),
  d(2026, 5, 26, bleeding: Bleeding.medium),
];

List<CycleMark> threeCycleStarts() => [
  start(2026, 3, 2),
  start(2026, 3, 30),
  start(2026, 4, 27),
  start(2026, 5, 25),
];

/// [threeCycleData] with a measured low and a measured rise in each cycle:
/// Mar 19/20 (cycle day 19), Apr 5/6 (day 8), Apr 30/May 1 (day 5).
/// Tests add the peak and rise marks that turn those rises into circles.
List<DailyEntry> circledThreeCycleData() => [
  d(2026, 3, 2, bleeding: Bleeding.medium),
  d(2026, 3, 3, bleeding: Bleeding.medium),
  d(2026, 3, 4),
  d(2026, 3, 19, bbtC: 36.4),
  d(2026, 3, 20, bbtC: 36.7),
  d(2026, 3, 30, bleeding: Bleeding.medium),
  d(2026, 4, 1),
  d(2026, 4, 5, bbtC: 36.4),
  d(2026, 4, 6, bbtC: 36.7),
  d(2026, 4, 10, bleeding: Bleeding.spotting),
  d(2026, 4, 27, bleeding: Bleeding.medium),
  d(2026, 4, 30, bbtC: 36.4),
  d(2026, 5, 1, bbtC: 36.7),
  d(2026, 5, 25, bleeding: Bleeding.medium),
  d(2026, 5, 26, bleeding: Bleeding.medium),
];

void main() {
  group('cycleLengthsInDays', () {
    test('counts days between consecutive marked cycle starts', () {
      expect(cycleLengthsInDays(threeCycleData(), threeCycleStarts()), [
        28,
        28,
        28,
      ]);
    });

    test('lengths are mark-driven, not bleeding-driven', () {
      // Only the user-placed cycleStart marks anchor the lengths (never the
      // bleeding onsets) — the bleeding pattern below as cycle-start
      // pattern below would have produced different boundaries. (Raw
      // disturbance flags on the middle day would not matter either:
      // statistics are purely mark-driven.)
      final entries = [
        d(2026, 4, 1, bleeding: Bleeding.medium),
        DailyEntry(date: DateTime(2026, 4, 28), bleeding: Bleeding.medium),
        d(2026, 4, 29, bleeding: Bleeding.medium),
      ];
      // Marks on Apr 1 and Apr 29: a single length from Apr 1 to Apr 29.
      expect(
        cycleLengthsInDays(entries, [start(2026, 4, 1), start(2026, 4, 29)]),
        [28],
      );
      // Without marks there are no boundaries and no lengths at all.
      expect(cycleLengthsInDays(entries, const []), isEmpty);
    });

    test('a mark in an untracked gap anchors the length at the mark date', () {
      final entries = [
        d(2026, 3, 1),
        // Mar 2–3 untracked — the Mar 2 mark sits INSIDE the gap.
        for (var day = 4; day <= 12; day++) d(2026, 3, day),
        // Tracked days around the second mark, so the next cycle exists.
        d(2026, 4, 3),
        d(2026, 4, 4),
        d(2026, 4, 5),
      ];
      // The last mark has NO tracked day on/after it: under the span rule
      // it opens its own DATA-LESS cycle, so the interval from the previous
      // marked start (Apr 4) to it IS a counted length (that cycle really
      // ended at the fresh mark).
      final marks = [start(2026, 3, 2), start(2026, 4, 4), start(2026, 6, 1)];

      // Length = mark date to mark date: Mar 2 → Apr 4 = 33 days, even
      // though the first tracked day of the cycle is Mar 4; Apr 4 → Jun 1
      // = 58 days into the fresh, data-less cycle.
      expect(cycleLengthsInDays(entries, marks), [33, 58]);
      // The onsets are the mark dates themselves (the Mar 2 onset is an
      // untracked gap day; the Jun 1 onset is the data-less fresh mark).
      expect(menstruationOnsetDates(entries, marks), [
        DateOnly.normalize(DateTime(2026, 3, 2)),
        DateOnly.normalize(DateTime(2026, 4, 4)),
        DateOnly.normalize(DateTime(2026, 6, 1)),
      ]);
    });

    test('a mark on an excluded day anchors a length too', () {
      final entries = [
        d(2026, 4, 1, bleeding: Bleeding.medium),
        DailyEntry(date: DateTime(2026, 4, 28), bleeding: Bleeding.medium),
        d(2026, 4, 29, bleeding: Bleeding.medium),
      ];
      // The Apr 28 mark sits on an EXCLUDED day (the analysis exclusion is
      // the ignoreTemperature mark — raw flags do not exclude); the
      // cycle-start mark binds wherever placed (no exclusion interplay),
      // so it anchors a length.
      final lengths = cycleLengthsInDays(entries, [
        start(2026, 4, 1),
        excludedDay(2026, 4, 28),
        start(2026, 4, 28),
        start(2026, 4, 29),
      ]);
      expect(lengths, [27, 1]);
    });

    test('incomplete trailing cycle contributes no length', () {
      final entries = [
        d(2026, 1, 5, bleeding: Bleeding.medium),
        d(2026, 2, 2, bleeding: Bleeding.medium),
        // no known next start: cycle 2 is open-ended
      ];
      expect(
        cycleLengthsInDays(entries, [start(2026, 1, 5), start(2026, 2, 2)]),
        [28],
      );
    });

    test('no marks -> no lengths', () {
      expect(cycleLengthsInDays([d(2026, 1, 1)], const []), isEmpty);
      expect(cycleLengthsInDays(const [], const []), isEmpty);
    });
  });

  group('summarizeCycleLengths', () {
    test('average, min, max over the length list', () {
      final summary = summarizeCycleLengths(const [26, 28, 30, 28]);
      expect(summary.lengths, [26, 28, 30, 28]);
      expect(summary.average, closeTo(28.0, 0.0001));
      expect(summary.shortest, 26);
      expect(summary.longest, 30);
    });

    test('empty input yields null scalars without throwing', () {
      final summary = summarizeCycleLengths(const []);
      expect(summary.lengths, isEmpty);
      expect(summary.average, isNull);
      expect(summary.shortest, isNull);
      expect(summary.longest, isNull);
    });
  });

  group('cycleLengthDistribution', () {
    test('counts lengths into the fixed buckets', () {
      final buckets = cycleLengthDistribution(const [
        18,
        21,
        25,
        26,
        30,
        31,
        36,
        40,
        41,
        45,
      ]);
      final byLabel = <String, int>{for (final b in buckets) b.label: b.count};
      expect(byLabel['<=20'], 1); // 18
      expect(byLabel['21-25'], 2); // 21, 25
      expect(byLabel['26-30'], 2); // 26, 30
      expect(byLabel['31-35'], 1); // 31
      expect(byLabel['36-40'], 2); // 36, 40
      expect(byLabel['41+'], 2); // 41, 45
    });

    test('all buckets are returned even when empty', () {
      final buckets = cycleLengthDistribution(const [28]);
      expect(buckets.map((b) => b.count), containsAll([1]));
      final total = buckets.fold<int>(0, (sum, b) => sum + b.count);
      expect(total, 1);
    });

    test('empty input -> all counts zero', () {
      final buckets = cycleLengthDistribution(const []);
      for (final b in buckets) {
        expect(b.count, 0);
      }
    });
  });

  group('cycleFacts', () {
    test('one fact per mark-opened cycle: start, bleeding days, length', () {
      final facts = cycleFacts(threeCycleData(), threeCycleStarts());
      expect(facts, hasLength(4));

      expect(facts[0].cycleStart, DateTime.utc(2026, 3, 2));
      expect(facts[0].bleedingDays, 2); // Mar 2 + Mar 3
      expect(facts[0].lengthDays, 28);

      // The spotting day on Apr 10 counts as a bleeding day as well
      // TODO(user-review): level >= 1 (spotting included) is a flagged
      // owner decision pending confirmation with INER experts.
      expect(facts[1].cycleStart, DateTime.utc(2026, 3, 30));
      expect(facts[1].bleedingDays, 2); // Mar 30 + Apr 10 spotting
      expect(facts[1].lengthDays, 28);

      expect(facts[2].cycleStart, DateTime.utc(2026, 4, 27));
      expect(facts[2].bleedingDays, 1); // Apr 27
      expect(facts[2].lengthDays, 28);

      // Trailing cycle: bleeding days are counted, length stays null.
      expect(facts[3].cycleStart, DateTime.utc(2026, 5, 25));
      expect(facts[3].bleedingDays, 2); // May 25 + May 26
      expect(facts[3].lengthDays, isNull);
    });

    test('the leading pre-mark group produces no fact', () {
      final entries = [
        d(2026, 1, 5, bleeding: Bleeding.medium),
        d(2026, 1, 6, bleeding: Bleeding.medium),
        ...threeCycleData(),
      ];
      final facts = cycleFacts(entries, threeCycleStarts());
      expect(facts, hasLength(4));
      expect(facts.first.cycleStart, DateTime.utc(2026, 3, 2));
    });

    test('both per-cycle facts are null without a rise mark', () {
      final facts = cycleFacts(threeCycleData(), threeCycleStarts());
      for (final fact in facts) {
        expect(fact.firstHigherDay, isNull);
        expect(fact.riseMarkUntilCycleEndDays, isNull);
      }
    });

    test('a marked temperature rise without a circled measurement leaves '
        'the day null and keeps its duration', () {
      // No mucus peak and no measured temperatures: no candidate can
      // exist, so the day statistic dashes while the rise mark still
      // anchors the high-phase duration.
      final facts = cycleFacts(threeCycleData(), [
        ...threeCycleStarts(),
        riseMark(2026, 3, 20),
      ]);
      expect(facts[0].firstHigherDay, isNull);
      // The cycle runs to the next marked start (Mar 30): Mar 20..29
      // inclusive = 10 days.
      expect(facts[0].riseMarkUntilCycleEndDays, 10);
      expect(facts[1].firstHigherDay, isNull);
      expect(facts[3].firstHigherDay, isNull);
    });

    test('several rise marks in one cycle: the latest anchors the '
        'duration', () {
      // Re-marking supersedes: the earlier Mar 10 mark stays stored but
      // does not anchor; Mar 20 anchors the duration. Neither mark carries
      // a measured candidate, so the day statistic dashes.
      final facts = cycleFacts(threeCycleData(), [
        ...threeCycleStarts(),
        riseMark(2026, 3, 10),
        riseMark(2026, 3, 20),
      ]);
      expect(facts[0].firstHigherDay, isNull);
      expect(facts[0].riseMarkUntilCycleEndDays, 10);
    });

    test('a rise mark on an ignored day still anchors the duration', () {
      // The ignoreTemperature mark excludes Mar 20 from the baseline, the
      // numbered lows and the candidate walk; it is not a mark deletion,
      // so the user's rise anchor stands verbatim. With no measured
      // candidate the day statistic dashes.
      final facts = cycleFacts(threeCycleData(), [
        ...threeCycleStarts(),
        excludedDay(2026, 3, 20),
        riseMark(2026, 3, 20),
      ]);
      expect(facts[0].firstHigherDay, isNull);
      expect(facts[0].riseMarkUntilCycleEndDays, 10);
    });

    test('a rise mark on the cycle start day counts its duration, not a '
        'cycle day', () {
      final facts = cycleFacts(threeCycleData(), [
        ...threeCycleStarts(),
        riseMark(2026, 3, 2),
      ]);
      expect(facts[0].firstHigherDay, isNull);
      // Mar 2..Mar 29 inclusive: 28 days.
      expect(facts[0].riseMarkUntilCycleEndDays, 28);
    });

    test('a rise mark at/after the trailing cycle\'s observed end observes '
        'no duration', () {
      // Tracked days end on Mar 3: a rise on the observed-end day Mar 4 or a
      // later untracked span day Mar 5 leaves no high-phase day.
      final entries = [d(2026, 3, 2, bleeding: Bleeding.medium), d(2026, 3, 3)];
      for (final riseDay in [4, 5]) {
        final facts = cycleFacts(entries, [
          start(2026, 3, 2),
          riseMark(2026, 3, riseDay),
        ]);
        expect(facts.single.firstHigherDay, isNull);
        expect(facts.single.riseMarkUntilCycleEndDays, isNull);
      }
    });

    test('a rise at/before the mucus peak keeps the first circle as the day '
        'fact and the rise as the duration anchor', () {
      // The shared September scenario with a cycle-start mark on its first
      // tracked day: the rise mark sits on Sep 14 BEFORE the peak on Sep 15,
      // so the candidate walk starts with arrows — the day fact is the first
      // circle Sep 16, while the duration starts at the rise mark.
      final facts = cycleFacts(evaluationScenarioEntries(), [
        start(2026, 9, 6),
        mucusPeak(2026, 9, 15),
        riseMark(2026, 9, 14),
      ]);
      expect(facts, hasLength(1));
      expect(facts.single.cycleStart, DateTime.utc(2026, 9, 6));
      expect(facts.single.firstHigherDay, DateTime.utc(2026, 9, 16));
      // Trailing cycle: end exclusive is one day past the last tracked
      // day (Sep 16), so the rise until the cycle end is 3 days
      // (Sep 14..Sep 16, inclusively counted).
      expect(facts.single.riseMarkUntilCycleEndDays, 3);
      // The scenario carries no bleeding: zero bleeding days.
      expect(facts.single.bleedingDays, 0);
    });

    test('a data-less trailing cycle observes no end — its day and duration '
        'stay null', () {
      // The fresh May 10 mark opens a cycle with no tracked day after it:
      // nothing is measured and no observed end exists.
      final entries = [d(2026, 3, 2, bleeding: Bleeding.medium), d(2026, 3, 3)];
      final facts = cycleFacts(entries, [
        start(2026, 3, 2),
        start(2026, 5, 10),
        riseMark(2026, 5, 15),
      ]);
      expect(facts, hasLength(2));
      expect(facts[1].cycleStart, DateTime.utc(2026, 5, 10));
      expect(facts[1].firstHigherDay, isNull);
      expect(facts[1].lengthDays, isNull);
      expect(facts[1].riseMarkUntilCycleEndDays, isNull);
      expect(facts[1].bleedingDays, 0);
    });

    test('the cycle before a data-less FRESH mark counts its span to the '
        'fresh mark', () {
      final entries = [
        d(2026, 3, 2, bleeding: Bleeding.medium),
        d(2026, 3, 30, bbtC: 36.4),
        d(2026, 3, 31, bbtC: 36.8),
      ];
      final marks = [
        start(2026, 3, 2),
        start(2026, 3, 30),
        start(2026, 5, 10),
        riseMark(2026, 3, 5),
        mucusPeak(2026, 3, 30),
        riseMark(2026, 3, 31),
      ];
      final facts = cycleFacts(entries, marks);
      // Cycle 2: Mar 30 is its measured low and its peak, Mar 31 the rise
      // above it — the first circle on Mar 31; the fresh May 10 start is
      // its observed cycle end exclusive -> Mar 31..May 9 inclusive = 40
      // days from the rise mark.
      expect(facts[1].firstHigherDay, DateTime.utc(2026, 3, 31));
      expect(facts[1].riseMarkUntilCycleEndDays, 40);
      // The fresh data-less cycle itself: no circle, no span.
      expect(facts[2].firstHigherDay, isNull);
      expect(facts[2].riseMarkUntilCycleEndDays, isNull);
    });

    test('an unmeasured rise day reports the later circle as the day fact', () {
      // The unmeasured rise Mar 5 is followed by the peak Mar 6 and the
      // measured Mar 8 — the first circle; the duration starts at the rise.
      final entries = [
        d(2026, 3, 1, bleeding: Bleeding.medium),
        d(2026, 3, 2, bbtC: 36.4),
        d(2026, 3, 3, bbtC: 36.4),
        d(2026, 3, 4, bbtC: 36.4),
        d(2026, 3, 8, bbtC: 36.7),
        d(2026, 3, 29, bleeding: Bleeding.medium),
      ];
      final facts = cycleFacts(entries, [
        start(2026, 3, 1),
        start(2026, 3, 29),
        mucusPeak(2026, 3, 6),
        riseMark(2026, 3, 5),
      ]);
      expect(facts[0].firstHigherDay, DateTime.utc(2026, 3, 8));
      // Rise Mar 5 to the next start Mar 29: Mar 5..28 = 24 days.
      expect(facts[0].riseMarkUntilCycleEndDays, 24);
    });

    test('a measured rise day after the peak is the circle and the duration '
        'anchor alike', () {
      final entries = [
        d(2026, 3, 1, bleeding: Bleeding.medium),
        d(2026, 3, 2, bbtC: 36.4),
        d(2026, 3, 3, bbtC: 36.4),
        d(2026, 3, 4, bbtC: 36.4),
        d(2026, 3, 5, bbtC: 36.7),
        d(2026, 3, 29, bleeding: Bleeding.medium),
      ];
      final facts = cycleFacts(entries, [
        start(2026, 3, 1),
        start(2026, 3, 29),
        mucusPeak(2026, 3, 4),
        riseMark(2026, 3, 5),
      ]);
      expect(facts[0].firstHigherDay, DateTime.utc(2026, 3, 5));
      expect(facts[0].riseMarkUntilCycleEndDays, 24);
    });
  });

  group('cycleStatistics', () {
    test('no cycles -> empty aggregates without throwing', () {
      final stats = cycleStatistics(const [], const []);
      expect(stats.facts, isEmpty);
      expect(stats.cycleCount, 0);
      expect(stats.cycleLengths.min, isNull);
      expect(stats.cycleLengths.max, isNull);
      expect(stats.cycleLengths.average, isNull);
      expect(stats.cycleLengths.stdDev, isNull);
      expect(stats.bleedingDays.average, isNull);
      expect(stats.riseMarkUntilCycleEnd.average, isNull);
      expect(stats.firstHigherCycleDays.min, isNull);
      expect(stats.firstHigherCycleDays.max, isNull);
      expect(stats.firstHigherCycleDays.average, isNull);
      expect(stats.firstHigherCycleDays.stdDev, isNull);
      expect(stats.cycleLengths.count, 0);
      expect(stats.bleedingDays.count, 0);
      expect(stats.riseMarkUntilCycleEnd.count, 0);
      expect(stats.firstHigherCycleDays.count, 0);
    });

    test('aggregates min/max/avg/population std over the metrics', () {
      final stats = cycleStatistics(circledThreeCycleData(), [
        ...threeCycleStarts(),
        mucusPeak(2026, 3, 15),
        riseMark(2026, 3, 20),
      ]);
      expect(stats.cycleCount, 4);

      // The per-metric counts are the input lists' lengths — lengths
      // without the open trailing cycle, bleeding across every fact row,
      // the circled-day and duration metrics on their qualifying facts.
      expect(stats.cycleLengths.count, 3);
      expect(stats.bleedingDays.count, 4);
      expect(stats.riseMarkUntilCycleEnd.count, 1);
      expect(stats.firstHigherCycleDays.count, 1);

      // Lengths [28, 28, 28] (the trailing cycle contributes none).
      expect(stats.cycleLengths.min, 28);
      expect(stats.cycleLengths.max, 28);
      expect(stats.cycleLengths.average, closeTo(28.0, 0.0001));
      expect(stats.cycleLengths.stdDev, closeTo(0.0, 0.0001));

      // Bleeding days [2, 2, 1, 2]: population std = sqrt(0.1875).
      expect(stats.bleedingDays.min, 1);
      expect(stats.bleedingDays.max, 2);
      expect(stats.bleedingDays.average, closeTo(1.75, 0.0001));
      expect(stats.bleedingDays.stdDev, closeTo(0.4330127, 0.0001));

      // High-phase duration: only cycle 1 carries a rise mark (Mar 20 to
      // the next start Mar 30 = 10 days).
      expect(stats.riseMarkUntilCycleEnd.min, 10);
      expect(stats.riseMarkUntilCycleEnd.max, 10);
      expect(stats.riseMarkUntilCycleEnd.average, closeTo(10.0, 0.0001));
      expect(stats.riseMarkUntilCycleEnd.stdDev, closeTo(0.0, 0.0001));
    });

    test('earliest circled measurement prefers the smallest day-of-cycle '
        'offset', () {
      // Cycle 1: circle Mar 20, start Mar 2 -> cycle day 19; cycle 3
      // (Apr 27..): circle May 1 -> cycle day 5 — the fifth day wins.
      final stats = cycleStatistics(circledThreeCycleData(), [
        ...threeCycleStarts(),
        mucusPeak(2026, 3, 15),
        riseMark(2026, 3, 20),
        mucusPeak(2026, 4, 28),
        riseMark(2026, 5, 1),
      ]);
      expect(stats.firstHigherCycleDays.min, 5);
      expect(stats.firstHigherCycleDays.max, 19);
      expect(stats.firstHigherCycleDays.average, closeTo(12.0, 0.0001));
      expect(stats.firstHigherCycleDays.stdDev, closeTo(7.0, 0.0001));
    });

    test('a three-cycle circled-day distribution: min, max, mean, std', () {
      // Cycle 1 (start Mar 2): circle Mar 20 -> day 19; cycle 2 (start
      // Mar 30): circle Apr 6 -> day 8; cycle 3 (start Apr 27): circle
      // May 1 -> day 5. Mean 32/3; population std = sqrt(36.2222...).
      final stats = cycleStatistics(circledThreeCycleData(), [
        ...threeCycleStarts(),
        mucusPeak(2026, 3, 15),
        riseMark(2026, 3, 20),
        mucusPeak(2026, 4, 1),
        riseMark(2026, 4, 6),
        mucusPeak(2026, 4, 28),
        riseMark(2026, 5, 1),
      ]);
      expect(stats.firstHigherCycleDays.min, 5);
      expect(stats.firstHigherCycleDays.max, 19);
      expect(stats.firstHigherCycleDays.average, closeTo(32 / 3, 0.0001));
      expect(stats.firstHigherCycleDays.stdDev, closeTo(6.0184877, 0.0001));
    });

    test('a temperature-rise mark in the leading pre-mark group contributes '
        'no day number', () {
      final entries = [d(2026, 2, 20), ...threeCycleData()];
      final stats = cycleStatistics(entries, [
        riseMark(2026, 2, 25),
        ...threeCycleStarts(),
      ]);
      // The mark sits inside the leading group (no cycle start to count
      // from); the four mark-opened cycles carry none.
      expect(stats.facts, hasLength(4));
      expect(stats.firstHigherCycleDays.min, isNull);
    });

    test('rise-only cycles feed the duration metric only', () {
      // Two mark-driven cycles without any measured temperature: their
      // rise marks anchor the duration, while no circled candidate exists,
      // so the day metric stays empty.
      final stats = cycleStatistics(threeCycleData(), [
        ...threeCycleStarts(),
        riseMark(2026, 3, 20),
        riseMark(2026, 4, 6),
      ]);
      // Cycle 1: Mar 20 to Mar 30 = 10 days. Cycle 2: Apr 6 to Apr 27 =
      // 21 days.
      expect(stats.riseMarkUntilCycleEnd.count, 2);
      expect(stats.riseMarkUntilCycleEnd.min, 10);
      expect(stats.riseMarkUntilCycleEnd.max, 21);
      expect(stats.firstHigherCycleDays.count, 0);
      expect(stats.firstHigherCycleDays.min, isNull);
      expect(stats.firstHigherCycleDays.max, isNull);
      expect(stats.firstHigherCycleDays.average, isNull);
      expect(stats.firstHigherCycleDays.stdDev, isNull);
    });
  });

  // The per-cycle statistics scenario: three marked cycles
  //   cycle 1: start Mar 1 — bleeding Mar 1-4 with an interruption on Mar 3
  //            (4 bleeding-window days, interruption counts through), rise
  //            mark Mar 14, mucus peak Mar 12; six measured lows Mar 8-13
  //            at 36.4 and the rise day Mar 14 at 36.7
  //   cycle 2: start Mar 29 — no bleeding day, rise mark Mar 31, mucus
  //            peak Mar 30; one measured low Mar 29 (36.4) and the rise day
  //            Mar 31 at 36.7
  //   cycle 3: start Apr 27 — bleeding Apr 27-28, no temperature-rise mark
  // (Mar 3 clear: shows the interruption counting through the span.)
  List<DailyEntry> perCycleEntries() => [
    d(2026, 3, 1, bleeding: Bleeding.heavy),
    d(2026, 3, 2, bleeding: Bleeding.medium),
    d(2026, 3, 3),
    d(2026, 3, 4, bleeding: Bleeding.light),
    d(2026, 3, 8, bbtC: 36.4),
    d(2026, 3, 9, bbtC: 36.4),
    d(2026, 3, 10, bbtC: 36.4),
    d(2026, 3, 11, bbtC: 36.4),
    d(2026, 3, 12, bbtC: 36.4),
    d(2026, 3, 13, bbtC: 36.4),
    d(2026, 3, 14, bbtC: 36.7),
    d(2026, 3, 29, bleeding: Bleeding.none, bbtC: 36.4),
    d(2026, 3, 31, bbtC: 36.7),
    d(2026, 4, 27, bleeding: Bleeding.medium),
    d(2026, 4, 28, bleeding: Bleeding.medium),
  ];

  List<CycleMark> perCycleMarks() => [
    start(2026, 3, 1),
    start(2026, 3, 29),
    start(2026, 4, 27),
    mucusPeak(2026, 3, 12),
    riseMark(2026, 3, 14),
    mucusPeak(2026, 3, 30),
    riseMark(2026, 3, 31),
  ];

  List<CycleEvaluation> perCycleEvaluations() => evaluateCycles(
    perCycleEntries(),
    perCycleMarks(),
    today: DateTime(2026, 6, 1),
  );

  group('markDrivenCycleCount', () {
    test('counts the mark-opened cycles of the grouping', () {
      // The threeCycleData scenario has FOUR mark-opened groups (starts
      // Mar 2 / Mar 30 / Apr 27 / May 25 — the last one is the still-open
      // cycle, hence 3 lengths but 4 observed cycles).
      expect(markDrivenCycleCount(threeCycleData(), threeCycleStarts()), 4);
      expect(markDrivenCycleCount(perCycleEntries(), perCycleMarks()), 3);
    });

    test('no marks -> zero cycles', () {
      expect(markDrivenCycleCount(threeCycleData(), const []), 0);
      expect(markDrivenCycleCount(const [], const []), 0);
    });
  });

  group('summarizeInts', () {
    test('min, max, average and population std-dev over the list', () {
      // Mean 6; population variance ((4-6)² + 0 + (8-6)² + 0) / 4 = 2,
      // std-dev = sqrt(2). Population (divide by N), because the observed
      // cycles are the whole recorded data set here — a descriptive
      // fact, not a sample-of-a-population estimate.
      final summary = summarizeInts(const [4, 6, 8, 6]);
      expect(summary.minimum, 4);
      expect(summary.maximum, 8);
      expect(summary.average, closeTo(6.0, 0.0001));
      expect(summary.standardDeviation, closeTo(1.4142135, 0.0001));
      expect(summary.count, 4);
    });

    test('a single value has zero std-dev', () {
      final summary = summarizeInts(const [28]);
      expect(summary.minimum, 28);
      expect(summary.maximum, 28);
      expect(summary.average, closeTo(28.0, 0.0001));
      expect(summary.standardDeviation, closeTo(0.0, 0.0001));
      expect(summary.count, 1);
    });

    test('empty input yields nulls without throwing', () {
      final summary = summarizeInts(const []);
      expect(summary.minimum, isNull);
      expect(summary.maximum, isNull);
      expect(summary.average, isNull);
      expect(summary.standardDeviation, isNull);
      expect(summary.count, 0);
    });
  });

  group('bleedingSpanInDays (the per-window helper, directly)', () {
    test('first-to-last inclusive span; null without a bleeding day', () {
      // The helper is the one documented definition behind the per-cycle
      // statistics (see the docstring); these thin asserts pin its
      // contract at the direct call level — the statistics screen passes
      // evaluateCycles() windows in [cycleBleedingDurationsInDays] below.
      // 1st gap case: Mar 1, 2 and 4 bleed, Mar 3 does not — the span is
      // 4 (interruption counts through, "Mensbeginn -> Mensende"); the
      // interruption-free single-day case stays 1.
      expect(
        bleedingSpanInDays([
          d(2026, 3, 1, bleeding: Bleeding.medium),
          d(2026, 3, 2, bleeding: Bleeding.light),
          d(2026, 3, 3, bleeding: Bleeding.none),
          d(2026, 3, 4, bleeding: Bleeding.heavy),
        ]),
        4,
      );
      expect(bleedingSpanInDays([d(2026, 3, 2, bleeding: Bleeding.medium)]), 1);
      expect(
        bleedingSpanInDays([d(2026, 3, 2, bleeding: Bleeding.none)]),
        isNull,
      );
    });
  });

  group('cycleBleedingDurationsInDays (per marked cycle over the spans)', () {
    test('first to last bleeding day, interruptions count through', () {
      // Mar 1, 2, 4 bleed; Mar 3 does not — the span Mar 1..Mar 4 is an
      // INCLUSIVE calendar-day count of 4 (like "Mensbeginn -> Mensende",
      // first-to-last days, not the number of bleeding days itself).
      final summary = summarizeInts(
        cycleBleedingDurationsInDays(
          evaluateCycles(perCycleEntries(), perCycleMarks()),
        ).nonNulls.toList(),
      );
      // Cycle 1: 4, cycle 2: no bleeding -> dropped from the aggregate.
      expect(summary.minimum, 2);
      expect(summary.maximum, 4);
      expect(summary.average, closeTo(3.0, 0.0001));
      // The count follows the feed: only the cycles with a bleeding day
      // (the non-null durations) count, not every fact row.
      expect(summary.count, 2);
    });

    test('a cycle without any bleeding day contributes null', () {
      // perCycleEvaluations(): the third cycle is filtered out above; test
      // the nulls directly. The bleeding day rule: level >= 1 (spotting
      // included) — level 0 (none) is not a bleeding day.
      final durations = cycleBleedingDurationsInDays(perCycleEvaluations());
      expect(durations, [4, null, 2]);
    });

    test('the leading pre-mark group never contributes', () {
      final entries = [
        d(2026, 2, 25, bleeding: Bleeding.heavy),
        d(2026, 2, 26, bleeding: Bleeding.heavy),
        d(2026, 3, 1, bleeding: Bleeding.light),
        d(2026, 3, 29),
      ];
      final marks = [start(2026, 3, 1)];
      // Exactly ONE mark-driven cycle: the leading group's bleeding
      // (Feb 25-26) is not a numbered cycle, exactly as the cycle page's
      // evaluation table shows the dash for it; the Mar 1 group spans the
      // rest (Mar 1..Mar 29, only Mar 1 bleeds -> duration 1).
      expect(cycleBleedingDurationsInDays(evaluateCycles(entries, marks)), [1]);
    });
  });

  test('a trailing FRESH mark (no data after it) counts its interval: '
      'the previous cycle ran to it, lengths and counts grow', () {
    final entries = [d(2026, 3, 2, bleeding: Bleeding.medium), d(2026, 3, 30)];
    final marks = [start(2026, 3, 2), start(2026, 3, 30), start(2026, 5, 10)];

    // The fresh May 10 mark opens a data-less cycle; onsets now include
    // it, so one more length is counted (mark-to-mark, Mar 2 -> May 10).
    expect(cycleLengthsInDays(entries, marks), [28, 41]);
    expect(markDrivenCycleCount(entries, marks), 3);
  });

  group('earliestFirstHigherCycleDay', () {
    test('cycle-day minimum over the first circled candidates', () {
      // Cycle 1's first circle Mar 14 (after the peak Mar 12) is cycle day
      // 14; cycle 2's Mar 31 circle is cycle day 3 — the minimum wins.
      final day = earliestFirstHigherCycleDay(perCycleEvaluations());
      expect(day, 3, reason: 'the minimum over the first circles');
    });

    test('a rise at/before the mucus peak qualifies at the first measured '
        'above-baseline day after it', () {
      // Cycle 1: rise Mar 4, peak Mar 6 — the first measured
      // above-baseline day after the peak is Mar 7 (cycle day 7), while the
      // mark sits on day 4. Cycle 2's measured rise Apr 6 circles on its
      // rise day (cycle day 9).
      final entries = [
        d(2026, 3, 1, bbtC: 36.4),
        d(2026, 3, 2, bbtC: 36.4),
        d(2026, 3, 3, bbtC: 36.4),
        d(2026, 3, 7, bbtC: 36.8),
        d(2026, 3, 29, bleeding: Bleeding.spotting, bbtC: 36.4),
        d(2026, 4, 2, bbtC: 36.4),
        d(2026, 4, 6, bbtC: 36.7),
      ];
      final marks = [
        start(2026, 3, 1),
        start(2026, 3, 29),
        mucusPeak(2026, 3, 6),
        riseMark(2026, 3, 4),
        mucusPeak(2026, 4, 2),
        riseMark(2026, 4, 6),
      ];
      final day = earliestFirstHigherCycleDay(evaluateCycles(entries, marks));
      expect(
        day,
        7,
        reason:
            'the minimum over the first circled candidates: Mar 7 '
            '(measured above the baseline, the day after the peak) '
            'beats the Apr 6 circle',
      );
    });

    test('on-peak, after-peak and gap-stopped rises follow the '
        "evaluation's circles", () {
      // The arrow/circle rule matrix lives in the evaluation tests; only
      // the three rule outcomes are pinned here.
      var earliest = earliestFirstHigherCycleDay(
        evaluateCycles(
          [
            for (var day = 1; day <= 5; day++) d(2026, 3, day, bbtC: 36.4),
            d(2026, 3, 7, bbtC: 36.8),
          ],
          [start(2026, 3, 1), mucusPeak(2026, 3, 6), riseMark(2026, 3, 6)],
        ),
      );
      // The rise mark sits ON the peak day and is unmeasured: the first
      // circle is the measured day after the peak (Mar 7, cycle day 7).
      expect(earliest, 7);
      // Rise fully after the peak with its marked day measured: the rise
      // day is itself the first circle.
      earliest = earliestFirstHigherCycleDay(
        evaluateCycles(
          [
            for (var day = 2; day <= 7; day++) d(2026, 3, day, bbtC: 36.4),
            d(2026, 3, 8, bbtC: 36.7),
          ],
          [start(2026, 3, 1), mucusPeak(2026, 3, 6), riseMark(2026, 3, 8)],
        ),
      );
      expect(earliest, 8);

      // App convention "gap tolerance" gap-stopped evaluation: the
      // candidates stay at/before the peak, so the cycle carries no circle.
      final stopped = evaluateCycles(
        [
          for (var day = 1; day <= 4; day++) d(2026, 3, day, bbtC: 36.4),
          d(2026, 3, 5, bbtC: 36.7),
          d(2026, 3, 8, bbtC: 36.7),
        ],
        [start(2026, 3, 1), mucusPeak(2026, 3, 20), riseMark(2026, 3, 5)],
      );
      earliest = earliestFirstHigherCycleDay(stopped);
      expect(earliest, isNull);
      expect(
        stopped.single.evaluationStopped,
        isTrue,
        reason: 'the null outcome rides on the stop itself',
      );
    });

    test('a qualifying day can never collide with the next cycle start', () {
      // Cycle 1 (Mar 1..Mar 5) peaks on Mar 4; its last day Mar 5 measures
      // 36.9 above the baseline, so the first circle is cycle day 5. Peak + 1
      // (Mar 6) is cycle 2's start and is never counted for cycle 1.
      final entries = [
        d(2026, 3, 1, bbtC: 36.4),
        d(2026, 3, 2, bbtC: 36.4),
        d(2026, 3, 3, bbtC: 36.7),
        d(2026, 3, 4, bbtC: 36.8),
        d(2026, 3, 5, bbtC: 36.9),
      ];
      final marks = [
        start(2026, 3, 1),
        start(2026, 3, 6),
        mucusPeak(2026, 3, 4),
        riseMark(2026, 3, 3),
      ];
      final day = earliestFirstHigherCycleDay(evaluateCycles(entries, marks));
      expect(
        day,
        5,
        reason:
            "the day before the next cycle's start is still this "
            "cycle's circle",
      );
    });

    test('the day after the peak without a measured above-baseline '
        'temperature does not qualify — the first later circle does', () {
      // Peak Mar 6, rise mark Mar 5: Mar 7 (peak + 1) is unmeasured, so
      // nothing circles there; the first measured above-baseline day is
      // Mar 8 (36.7 above the 36.4 low) — the first circle, cycle day 8.
      final entries = [
        for (var day = 1; day <= 4; day++) d(2026, 3, day, bbtC: 36.4),
        d(2026, 3, 8, bbtC: 36.7),
      ];
      final marks = [
        start(2026, 3, 1),
        mucusPeak(2026, 3, 6),
        riseMark(2026, 3, 5),
      ];
      final day = earliestFirstHigherCycleDay(evaluateCycles(entries, marks));
      expect(day, 8);
    });

    test('no measured above-baseline day after the peak: no circle', () {
      // Nothing is ever measured above the baseline after the peak, so the
      // cycle carries no circle.
      final entries = [
        for (var day = 1; day <= 4; day++) d(2026, 3, day, bbtC: 36.4),
      ];
      final marks = [
        start(2026, 3, 1),
        mucusPeak(2026, 3, 6),
        riseMark(2026, 3, 5),
      ];
      final day = earliestFirstHigherCycleDay(evaluateCycles(entries, marks));
      expect(day, isNull);
    });

    test('a rise after the peak whose marked day carries no above-baseline '
        'temperature qualifies at the first circle, not at the mark', () {
      // The rise mark (Mar 8) is after the peak (Mar 6) but unmeasured:
      // the first circle is the later Mar 9, cycle day 9, not the mark.
      final entries = [
        for (var day = 2; day <= 7; day++) d(2026, 3, day, bbtC: 36.4),
        d(2026, 3, 9, bbtC: 36.7),
      ];
      final marks = [
        start(2026, 3, 1),
        mucusPeak(2026, 3, 6),
        riseMark(2026, 3, 8),
      ];
      final evaluations = evaluateCycles(entries, marks);
      expect(evaluations.single.riseMarkConsistent, isFalse);
      final day = earliestFirstHigherCycleDay(evaluations);
      expect(day, 9);
    });

    test('null when nothing qualifies', () {
      // No temperature-rise marks at all.
      var earliest = earliestFirstHigherCycleDay(
        evaluateCycles(threeCycleData(), threeCycleStarts()),
      );
      expect(earliest, isNull);

      // A rise but no marked peak: the candidate walk yields arrows only.
      earliest = earliestFirstHigherCycleDay(
        evaluateCycles(
          [DailyEntry(date: DateTime(2026, 3, 1))],
          [start(2026, 3, 1), riseMark(2026, 3, 3)],
        ),
      );
      expect(earliest, isNull);
    });

    test('several rise marks in one cycle: the latest mark anchors the '
        'walk', () {
      // The latest rise Mar 12 opens the six-low window Mar 6-11
      // (measured 36.4) and the candidate walk; Mar 14 is the first
      // measured day above that baseline after the peak — cycle day 14.
      // The superseded Mar 5 mark would find no baseline at all.
      final entries = [
        DailyEntry(date: DateTime(2026, 3, 1)),
        for (var day = 6; day <= 11; day++) d(2026, 3, day, bbtC: 36.4),
        d(2026, 3, 14, bbtC: 36.8),
      ];
      final marks = [
        start(2026, 3, 1),
        mucusPeak(2026, 3, 12),
        riseMark(2026, 3, 5),
        riseMark(2026, 3, 12),
      ];
      final day = earliestFirstHigherCycleDay(evaluateCycles(entries, marks));
      expect(day, 14);
    });

    test('the leading pre-mark group is ignored', () {
      final entries = [d(2026, 2, 20), d(2026, 3, 1)];
      final marks = [
        // A temperature-rise mark BEFORE the first cycleStart mark belongs to
        // the leading group (it does not start at a mark): no cycle day,
        // so it must not contribute (the cycle day would be undefined).
        riseMark(2026, 2, 25),
        start(2026, 3, 1),
      ];
      final day = earliestFirstHigherCycleDay(evaluateCycles(entries, marks));
      expect(day, isNull);
    });
  });

  group('the one-pass derived bundle', () {
    // The evaluation clock the per-cycle scenario pins (its own longer
    // span extension could otherwise shift nothing, but pinning keeps the
    // derived pass deterministic anyway).
    final perCycleToday = DateTime(2026, 6, 1);

    // CycleFact has no structural equality, so the equivalence assertions
    // pair against plain field records (records compare structurally).
    List<
      ({
        DateTime start,
        int bleedingDays,
        DateTime? firstHigherDay,
        int? lengthDays,
        int? riseMarkUntilCycleEndDays,
      })
    >
    factRecords(List<CycleFact> facts) => [
      for (final fact in facts)
        (
          start: fact.cycleStart,
          bleedingDays: fact.bleedingDays,
          firstHigherDay: fact.firstHigherDay,
          lengthDays: fact.lengthDays,
          riseMarkUntilCycleEndDays: fact.riseMarkUntilCycleEndDays,
        ),
    ];

    test('lengths, onsets, count, facts and aggregates equal the '
        'whole-stream functions', () {
      for (final (entries, marks) in <(List<DailyEntry>, List<CycleMark>)>[
        (threeCycleData(), threeCycleStarts()),
        (
          threeCycleData(),
          [...threeCycleStarts(), riseMark(2026, 3, 20), riseMark(2026, 5, 1)],
        ),
        (perCycleEntries(), perCycleMarks()),
        (
          evaluationScenarioEntries(),
          [start(2026, 9, 6), mucusPeak(2026, 9, 15), riseMark(2026, 9, 14)],
        ),
      ]) {
        final derived = deriveCycleData(entries, marks, today: perCycleToday);
        final lengths = cycleLengthsInDaysFrom(derived.cycles);
        expect(
          lengths,
          cycleLengthsInDays(entries, marks),
          reason: 'lengths derive from the one pass',
        );
        expect(
          menstruationOnsetDatesFrom(derived.cycles),
          menstruationOnsetDates(entries, marks),
          reason: 'onsets derive from the one pass',
        );
        expect(
          markDrivenCycleCountFrom(derived.cycles),
          markDrivenCycleCount(entries, marks),
          reason: 'the count derives from the one pass',
        );
        expect(
          factRecords(
            cycleFactsFromCycles(derived.cycles, derived.evaluations),
          ),
          factRecords(cycleFacts(entries, marks)),
          reason: 'fact rows pair with the one pass',
        );

        final whole = cycleStatistics(entries, marks);
        final fromPass = cycleStatisticsFromCycles(
          derived.cycles,
          derived.evaluations,
        );
        expect(fromPass.cycleCount, whole.cycleCount);
        expect(
          factRecords(fromPass.facts),
          factRecords(whole.facts),
          reason: 'the aggregates share the whole pass',
        );
        expect(
          (
            fromPass.cycleLengths.min,
            fromPass.cycleLengths.max,
            fromPass.cycleLengths.average,
            fromPass.cycleLengths.stdDev,
            fromPass.cycleLengths.count,
          ),
          (
            whole.cycleLengths.min,
            whole.cycleLengths.max,
            whole.cycleLengths.average,
            whole.cycleLengths.stdDev,
            whole.cycleLengths.count,
          ),
          reason: 'the cycle-length aggregates',
        );
        expect(
          (
            fromPass.bleedingDays.min,
            fromPass.bleedingDays.max,
            fromPass.bleedingDays.average,
            fromPass.bleedingDays.stdDev,
            fromPass.bleedingDays.count,
          ),
          (
            whole.bleedingDays.min,
            whole.bleedingDays.max,
            whole.bleedingDays.average,
            whole.bleedingDays.stdDev,
            whole.bleedingDays.count,
          ),
          reason: 'the bleeding-day aggregates',
        );
        expect(
          (
            fromPass.riseMarkUntilCycleEnd.min,
            fromPass.riseMarkUntilCycleEnd.max,
            fromPass.riseMarkUntilCycleEnd.average,
            fromPass.riseMarkUntilCycleEnd.stdDev,
            fromPass.riseMarkUntilCycleEnd.count,
          ),
          (
            whole.riseMarkUntilCycleEnd.min,
            whole.riseMarkUntilCycleEnd.max,
            whole.riseMarkUntilCycleEnd.average,
            whole.riseMarkUntilCycleEnd.stdDev,
            whole.riseMarkUntilCycleEnd.count,
          ),
          reason: 'the rise-mark-until-end aggregates',
        );
        expect(
          (
            fromPass.firstHigherCycleDays.min,
            fromPass.firstHigherCycleDays.max,
            fromPass.firstHigherCycleDays.average,
            fromPass.firstHigherCycleDays.stdDev,
            fromPass.firstHigherCycleDays.count,
          ),
          (
            whole.firstHigherCycleDays.min,
            whole.firstHigherCycleDays.max,
            whole.firstHigherCycleDays.average,
            whole.firstHigherCycleDays.stdDev,
            whole.firstHigherCycleDays.count,
          ),
          reason: 'the circled-day aggregates',
        );
      }
    });
  });

  group('the index-paired fact rows (graceful degradation, no throw)', () {
    test('a shorter evaluation list degrades the missing rows to '
        'data-only facts', () {
      final entries = threeCycleData();
      final marks = threeCycleStarts();
      final cycles = groupIntoCycles(entries, marks);
      final evaluations = evaluateCycles(entries, marks);
      expect(cycles, hasLength(4));
      expect(evaluations, hasLength(4));

      final facts = cycleFactsFromCycles(cycles, evaluations.sublist(0, 2));
      expect(facts, hasLength(4));
      // Unaffected rows keep the full values their evaluations resolve.
      expect(facts[0].cycleStart, DateTime.utc(2026, 3, 2));
      expect(facts[0].bleedingDays, 2);
      expect(facts[0].lengthDays, 28);
      expect(facts[1].cycleStart, DateTime.utc(2026, 3, 30));
      expect(facts[1].bleedingDays, 2);
      expect(facts[1].lengthDays, 28);
      // Missing rows keep the data-only facts: bleeding days and length
      // still derive from the cycles; the evaluation-based facts stay null.
      expect(facts[2].cycleStart, DateTime.utc(2026, 4, 27));
      expect(facts[2].bleedingDays, 1);
      expect(facts[2].lengthDays, 28);
      expect(facts[2].firstHigherDay, isNull);
      expect(facts[2].riseMarkUntilCycleEndDays, isNull);
      expect(facts[3].cycleStart, DateTime.utc(2026, 5, 25));
      expect(facts[3].bleedingDays, 2);
      expect(facts[3].lengthDays, isNull);
      expect(facts[3].firstHigherDay, isNull);
    });

    test('a longer evaluation list adds no rows and drops the surplus', () {
      final entries = threeCycleData();
      final marks = threeCycleStarts();
      final cycles = groupIntoCycles(entries, marks);
      final evaluations = evaluateCycles(entries, marks);
      final padded = [...evaluations, evaluations.first];

      final facts = cycleFactsFromCycles(cycles, padded);
      expect(facts, hasLength(4));
      // The surviving rows equal the full-pass pairing of the same fixture.
      final full = [
        for (final fact in cycleFactsFromCycles(cycles, evaluations))
          (
            start: fact.cycleStart,
            bleedingDays: fact.bleedingDays,
            firstHigherDay: fact.firstHigherDay,
            lengthDays: fact.lengthDays,
          ),
      ];
      expect(
        facts.map(
          (fact) => (
            start: fact.cycleStart,
            bleedingDays: fact.bleedingDays,
            firstHigherDay: fact.firstHigherDay,
            lengthDays: fact.lengthDays,
          ),
        ),
        full,
      );
    });
  });
}
