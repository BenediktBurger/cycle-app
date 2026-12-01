// Widget tests of the Tagebuch entry form's hydration and day-change
// behavior: what the post-frame load seeds, what a day change reloads, what
// a provider write on the SAME calendar day leaves alone, how the
// temperature suggestion walks back past unmeasured days, and the
// full-field reset a blank day produces (saved defaults included).
//
// Harness: the pinned-clock DiaryHarness over the in-memory database, German
// locale. The day change is written through selectedDateProvider — the same
// seam chart taps and the date picker use — instead of the chevrons, whose
// navigation is pinned in diary_time_and_navigation_test.dart.
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/cervix.dart';
import 'package:cycle_app/domain/custom_categories.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/diary_track.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/mucus.dart';
import 'package:cycle_app/providers.dart';
import 'package:cycle_app/ui/diary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'support/diary_harness.dart';
import 'support/finders.dart';
import 'support/temperature_wheel.dart';

/// The pinned clock: today is 2026-05-12.
final _now = DateTime(2026, 5, 12, 9);

/// The form's initial (recorded) day in the changed-from scenario.
final _dayA = DateOnly.normalize(DateTime(2026, 5, 10));

/// The recorded day the populated-load scenario navigates to.
final _dayB = DateOnly.normalize(DateTime(2026, 5, 11));

/// The blank day the reset scenario navigates to.
final _blankDay = DateOnly.normalize(DateTime(2026, 5, 12));

const _categories = [
  CustomCategory(name: 'Sport', items: ['Joggen', 'Kraft']),
];

// A chip of the form's single-select rows.
bool choiceChipSelected(WidgetTester tester, String group, String value) =>
    tester.widget<ChoiceChip>(diaryChip(group, value)).selected;

// A chip of the form's multi-select rows.
bool filterChipSelected(WidgetTester tester, String group, String value) =>
    tester.widget<FilterChip>(diaryChip(group, value)).selected;

// A custom-category chip: its key is built here like diary.dart builds it,
// outside support/finders.dart's entry-form vocabulary.
bool customMarkSelected(WidgetTester tester, String category, String entry) =>
    tester
        .widget<FilterChip>(
          find.byKey(ValueKey('customMarkChip-$category-$entry')),
        )
        .selected;

bool switchValue(WidgetTester tester, String key) =>
    tester.widget<SwitchListTile>(find.byKey(ValueKey(key))).value;

String notesText(WidgetTester tester) =>
    tester.widget<TextFormField>(find.byType(TextFormField)).controller!.text;

/// Moves the form to [day] through the provider write a chart tap issues.
void moveToDay(WidgetTester tester, DateTime day) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(TagebuchScreen)),
  );
  container.read(selectedDateProvider.notifier).set(day);
}

// A day tile's plain yMd label; the form header uses the longer yMMMEd.
String tileLabel(DateTime day) =>
    DateFormat.yMd('de').format(DateOnly.normalize(day));

/// Expands the (single) cycle and taps the day tile for [day], scrolling the
/// lazy tile list into the built range first.
Future<void> tapDayTile(WidgetTester tester, DateTime day) async {
  await tester.tap(find.byType(ExpansionTile).first);
  await tester.pumpAndSettle();
  final tile = find.text(tileLabel(day));
  if (tile.evaluate().isEmpty) {
    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(tile, 300, scrollable: scrollable);
  }
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) async {
  await tester.ensureVisible(diarySaveButton());
  await tester.pumpAndSettle();
  await tester.tap(diarySaveButton());
  await tester.pumpAndSettle();
}

/// The fully populated day the load and reset scenarios seed.
DailyEntry allFieldsEntry(DateTime day) => DailyEntry(
  date: day,
  bbtC: 36.55,
  measuredAtMinutes: 7 * 60 + 15,
  bleeding: Bleeding.medium,
  tempDisturbances: TempDisturbance.sp.bit | TempDisturbance.kr.bit,
  mucusSign: MucusSign.s,
  mucusQuality: MucusQuality.ew,
  cervixPosition: CervixPosition.high,
  cervixOpening: CervixOpening.open,
  cervixFirmness: CervixFirmness.soft,
  painBreast: true,
  painMittelschmerz: true,
  sexTimings: SexTiming.morning.bit | SexTiming.evening.bit,
  customMarks: const {
    'Sport': ['Joggen'],
  },
  notes: 'Arzt',
);

/// Asserts the form shows [allFieldsEntry]'s values — the seed/assertion pair.
void expectAllFieldsLoaded(WidgetTester tester) {
  expect(
    choiceChipSelected(tester, 'bleeding', 'medium'),
    isTrue,
    reason: 'the reloaded day brings its stored bleeding',
  );
  expect(choiceChipSelected(tester, 'bleeding', 'none'), isFalse);
  expect(
    filterChipSelected(tester, 'disturbance', 'sp'),
    isTrue,
    reason: 'the reloaded day brings its stored disturbance bits',
  );
  expect(filterChipSelected(tester, 'disturbance', 'kr'), isTrue);
  expect(filterChipSelected(tester, 'disturbance', 'a'), isFalse);
  expect(filterChipSelected(tester, 'disturbance', 'alk'), isFalse);
  expect(
    choiceChipSelected(tester, 'mucusSign', 's'),
    isTrue,
    reason: 'the reloaded day brings its stored mucus sign',
  );
  expect(
    find.byKey(const ValueKey('mucusQualityRow')),
    findsOneWidget,
    reason: 'an S sign renders the quality row',
  );
  expect(
    choiceChipSelected(tester, 'mucusQuality', 'ew'),
    isTrue,
    reason: 'the reloaded day brings its stored mucus quality',
  );
  expect(
    choiceChipSelected(tester, 'cervixPosition', 'high'),
    isTrue,
    reason: 'the reloaded day brings its stored cervix position',
  );
  expect(
    choiceChipSelected(tester, 'cervixOpening', 'open'),
    isTrue,
    reason: 'the reloaded day brings its stored cervix opening',
  );
  expect(
    choiceChipSelected(tester, 'cervixFirmness', 'soft'),
    isTrue,
    reason: 'the reloaded day brings its stored cervix firmness',
  );
  expect(filterChipSelected(tester, 'pain', 'breast'), isTrue);
  expect(filterChipSelected(tester, 'pain', 'mittelschmerz'), isTrue);
  expect(
    filterChipSelected(tester, 'sexTiming', 'morning'),
    isTrue,
    reason: 'the reloaded day brings its stored sex bits',
  );
  expect(filterChipSelected(tester, 'sexTiming', 'evening'), isTrue);
  expect(filterChipSelected(tester, 'sexTiming', 'midday'), isFalse);
  expect(
    customMarkSelected(tester, 'Sport', 'Joggen'),
    isTrue,
    reason: 'the reloaded day brings its stored custom marks',
  );
  expect(notesText(tester), 'Arzt');
  expect(
    diaryTemperatureCenteredValue(tester),
    '36,55',
    reason: 'the reloaded day brings its stored temperature',
  );
  expect(diaryTemperatureWheelSolid(tester), isTrue);
  expect(find.text('07:15'), findsOneWidget);
}

void expectAllFieldsCleared(WidgetTester tester) {
  expect(
    choiceChipSelected(tester, 'bleeding', 'none'),
    isTrue,
    reason: 'a blank day starts without bleeding',
  );
  expect(choiceChipSelected(tester, 'bleeding', 'medium'), isFalse);
  for (final disturbance in TempDisturbance.values) {
    expect(
      filterChipSelected(tester, 'disturbance', disturbance.name),
      isFalse,
      reason: 'a blank day starts without disturbance flags',
    );
  }
  expect(
    choiceChipSelected(tester, 'mucusSign', 'unset'),
    isTrue,
    reason: 'a blank day starts without a mucus sign',
  );
  expect(find.byKey(const ValueKey('mucusQualityRow')), findsNothing);
  for (final position in CervixPosition.values) {
    expect(
      choiceChipSelected(tester, 'cervixPosition', position.name),
      isFalse,
      reason: 'a blank day starts without a cervix position',
    );
  }
  for (final opening in CervixOpening.values) {
    expect(
      choiceChipSelected(tester, 'cervixOpening', opening.name),
      isFalse,
      reason: 'a blank day starts without a cervix opening',
    );
  }
  for (final firmness in CervixFirmness.values) {
    expect(
      choiceChipSelected(tester, 'cervixFirmness', firmness.name),
      isFalse,
      reason: 'a blank day starts without a cervix firmness',
    );
  }
  expect(filterChipSelected(tester, 'pain', 'breast'), isFalse);
  expect(filterChipSelected(tester, 'pain', 'mittelschmerz'), isFalse);
  for (final timing in SexTiming.values) {
    expect(
      filterChipSelected(tester, 'sexTiming', timing.name),
      isFalse,
      reason: 'a blank day starts without sex timings',
    );
  }
  expect(
    customMarkSelected(tester, 'Sport', 'Joggen'),
    isFalse,
    reason: 'a blank day starts without custom marks',
  );
  expect(notesText(tester), '');
  expect(
    switchValue(tester, 'diaryExcludeTemperatureSwitch'),
    isFalse,
    reason: 'a blank day carries no exclude mark to seed the switch',
  );
  expect(
    switchValue(tester, 'diaryCycleStartSwitch'),
    isFalse,
    reason: 'a blank day carries no cycle-start mark to seed the switch',
  );
  expect(
    diaryTemperatureWheelSolid(tester),
    isFalse,
    reason: 'a blank day carries no temperature value',
  );
  expect(diaryTemperatureClearButton(), findsNothing);
  expect(measuredTimeField(), findsNothing);
}

void main() {
  testWidgets(
    'a day change into a blank day clears every field and saving stores the '
    'defaults',
    (tester) async {
      final harness = DiaryHarness(now: _now);
      final recorded = allFieldsEntry(_dayB);
      harness.tallSurface(tester);
      await tester.pumpWidget(
        harness.scope(
          selectedDay: _dayB,
          diaryTrack: const DiaryTrack(cervix: true),
          customCategories: _categories,
          seed: (db) async {
            await db.entriesDao.upsertDaily(recorded);
            await db.marksDao.addMark(
              _dayB,
              CycleMarkTypes.ignoreTemperature,
              author: 'user',
            );
            await db.marksDao.addMark(
              _dayB,
              CycleMarkTypes.cycleStart,
              author: 'user',
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // Guard: the recorded day is fully loaded before the change.
      expect(
        choiceChipSelected(tester, 'bleeding', 'medium'),
        isTrue,
        reason: 'the initial post-frame load hydrates the recorded day',
      );
      expect(
        switchValue(tester, 'diaryExcludeTemperatureSwitch'),
        isTrue,
        reason: 'the recorded day carries the exclude mark',
      );

      moveToDay(tester, _blankDay);
      await tester.pumpAndSettle();

      expectAllFieldsCleared(tester);

      await save(tester);

      final stored = (await harness.db!.entriesDao.entryFor(_blankDay))!;
      expect(
        dailyEntryFromDrift(stored),
        DailyEntry(date: _blankDay),
        reason: 'saving the cleared form stores an all-default day',
      );
    },
  );

  testWidgets(
    'a day change into a recorded day loads every stored field of that day',
    (tester) async {
      final harness = DiaryHarness(now: _now);
      final initial = DailyEntry(
        date: _dayA,
        bleeding: Bleeding.spotting,
        notes: 'Montag',
      );
      final target = allFieldsEntry(_dayB);
      harness.tallSurface(tester);
      await tester.pumpWidget(
        harness.scope(
          selectedDay: _dayA,
          diaryTrack: const DiaryTrack(cervix: true),
          customCategories: _categories,
          seed: (db) async {
            await db.entriesDao.upsertDaily(initial);
            await db.entriesDao.upsertDaily(target);
          },
        ),
      );
      await tester.pumpAndSettle();

      // Guard: the initial post-frame load hydrated the selected day.
      expect(
        choiceChipSelected(tester, 'bleeding', 'spotting'),
        isTrue,
        reason: 'the initial load seeds the selected day, not another day',
      );
      expect(notesText(tester), 'Montag');

      moveToDay(tester, _dayB);
      await tester.pumpAndSettle();

      expectAllFieldsLoaded(tester);

      await save(tester);

      final stored = (await harness.db!.entriesDao.entryFor(_dayB))!;
      expect(
        dailyEntryFromDrift(stored),
        target,
        reason: 'an untouched save round-trips every loaded field',
      );
    },
  );

  testWidgets(
    'an empty day\'s temperature suggestion skips unmeasured days and uses '
    'the latest earlier value',
    (tester) async {
      final harness = DiaryHarness(now: _now);
      final measured = DateOnly.addDays(harness.selectedDay, -3);
      harness.tallSurface(tester);
      await tester.pumpWidget(
        harness.scope(
          seed: (db) async {
            await db.entriesDao.upsertDaily(
              DailyEntry(date: measured, bbtC: 36.55),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(
        diaryTemperatureCenteredValue(tester),
        '36,55',
        reason:
            'the latest earlier measured day is proposed, across the '
            'two unmeasured days in between',
      );
      expect(
        diaryTemperatureWheelSolid(tester),
        isFalse,
        reason: 'a suggestion is not the selected day\'s own value',
      );
      expect(diaryTemperatureClearButton(), findsNothing);
    },
  );

  testWidgets(
    'writing the same calendar day with a different time of day keeps the '
    'loaded form',
    (tester) async {
      final harness = DiaryHarness(now: _now);
      final selected = harness.selectedDay;
      harness.tallSurface(tester);
      await tester.pumpWidget(
        harness.scope(
          seed: (db) => db.entriesDao.upsertDaily(
            DailyEntry(date: selected, bleeding: Bleeding.light, notes: 'Alt'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        choiceChipSelected(tester, 'bleeding', 'light'),
        isTrue,
        reason: 'guard: the selected day is loaded',
      );

      // An in-progress edit that no reload would preserve.
      await tester.ensureVisible(find.byType(TextFormField));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Neu');
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(TagebuchScreen)),
      );
      container
          .read(selectedDateProvider.notifier)
          .set(DateTime(selected.year, selected.month, selected.day, 18, 45));
      await tester.pumpAndSettle();

      expect(
        notesText(tester),
        'Neu',
        reason:
            'the in-progress note survives a same-day provider write — '
            'nothing reloaded the form',
      );
      expect(
        choiceChipSelected(tester, 'bleeding', 'light'),
        isTrue,
        reason: 'the loaded bleeding stays as it was',
      );
      expect(
        DateOnly.sameDay(container.read(selectedDateProvider), selected),
        isTrue,
        reason: 'the written value still names the same calendar day',
      );
      expect(container.read(selectedDateProvider).hour, 18);
    },
  );

  testWidgets('re-tapping the selected day\'s tile keeps unsaved form edits', (
    tester,
  ) async {
    final harness = DiaryHarness(now: _now);
    harness.tallSurface(tester);
    await tester.pumpWidget(
      harness.scope(
        selectedDay: _blankDay,
        seed: (db) async {
          await db.entriesDao.upsertDaily(
            DailyEntry(date: _blankDay, bbtC: 36.40),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    await scrollTemperatureWheel(tester, from: 36.40, to: 36.45);
    expect(
      diaryTemperatureCenteredValue(tester),
      '36,45',
      reason: 'guard: the wheel committed the unsaved value',
    );

    await tapDayTile(tester, _blankDay);

    expect(
      diaryTemperatureCenteredValue(tester),
      '36,45',
      reason:
          'tapping the already selected day\'s own tile does not reload, '
          'so the unsaved commit stays',
    );
    expect(diaryTemperatureWheelSolid(tester), isTrue);
    expect(
      find.text('09:00'),
      findsOneWidget,
      reason: 'the temperature commit stamped the pinned current time',
    );
  });
}
