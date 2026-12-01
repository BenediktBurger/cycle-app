// Widget tests of the chip transitions that shape what the Tagebuch form
// saves: the bleeding chip's tap-again fallback, the mucus sign/quality
// coupling, and the disturbance mask.
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/mucus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/diary_harness.dart';
import 'support/finders.dart';

final _now = DateTime(2026, 5, 12, 9);

Future<DiaryHarness> pumpForm(WidgetTester tester) async {
  final harness = DiaryHarness(now: _now);
  harness.tallSurface(tester);
  await tester.pumpWidget(harness.scope());
  await tester.pumpAndSettle();
  return harness;
}

bool choiceChipSelected(WidgetTester tester, String group, String value) =>
    tester.widget<ChoiceChip>(diaryChip(group, value)).selected;

bool filterChipSelected(WidgetTester tester, String group, String value) =>
    tester.widget<FilterChip>(diaryChip(group, value)).selected;

Future<void> tapChip(WidgetTester tester, String group, String value) async {
  await tester.ensureVisible(diaryChip(group, value));
  await tester.pumpAndSettle();
  await tester.tap(diaryChip(group, value));
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) async {
  await tester.ensureVisible(diarySaveButton());
  await tester.pumpAndSettle();
  await tester.tap(diarySaveButton());
  await tester.pumpAndSettle();
}

Future<DailyEntry> storedDay(DiaryHarness harness, DateTime day) async {
  final row = await harness.db!.entriesDao.entryFor(day);
  expect(row, isNotNull, reason: 'the saved day must exist in the database');
  return dailyEntryFromDrift(row!);
}

Finder _qualityRow() => find.byKey(const ValueKey('mucusQualityRow'));

void main() {
  testWidgets('re-tapping the selected bleeding chip falls back to none', (
    tester,
  ) async {
    final harness = await pumpForm(tester);

    await tapChip(tester, 'bleeding', 'heavy');
    expect(
      choiceChipSelected(tester, 'bleeding', 'heavy'),
      isTrue,
      reason: 'guard: the heavy chip is selected',
    );

    await tapChip(tester, 'bleeding', 'heavy');
    expect(
      choiceChipSelected(tester, 'bleeding', 'none'),
      isTrue,
      reason: 'the re-tapped chip falls back to the none option',
    );

    await save(tester);

    expect(
      (await storedDay(harness, harness.selectedDay)).bleeding,
      Bleeding.none,
      reason: 're-tapping the selected bleeding chip saves no bleeding',
    );
  });

  testWidgets('leaving the S sign clears the quality and the save stores the '
      'sign alone', (tester) async {
    final harness = await pumpForm(tester);

    await tapChip(tester, 'mucusSign', 's');
    expect(
      _qualityRow(),
      findsOneWidget,
      reason: 'the S sign offers the quality choices',
    );
    await tapChip(tester, 'mucusQuality', 'ew');

    await tapChip(tester, 'mucusSign', 'f');
    expect(
      _qualityRow(),
      findsNothing,
      reason: 'a sign other than S hides the quality choices',
    );

    await save(tester);

    final stored = await storedDay(harness, harness.selectedDay);
    expect(
      stored.mucusSign,
      MucusSign.f,
      reason: 'the save stores the sign the form moved to',
    );
    expect(
      stored.mucusQuality,
      isNull,
      reason: 'a quality never survives the sign leaving S',
    );
  });

  testWidgets('the unset mucus chip clears sign and quality and the save '
      'stores neither', (tester) async {
    final harness = await pumpForm(tester);

    await tapChip(tester, 'mucusSign', 's');
    await tapChip(tester, 'mucusQuality', 'ew');

    await tapChip(tester, 'mucusSign', 'unset');
    expect(
      _qualityRow(),
      findsNothing,
      reason: 'without a sign the quality choices stay hidden',
    );

    await save(tester);

    final stored = await storedDay(harness, harness.selectedDay);
    expect(
      stored.mucusSign,
      isNull,
      reason: 'the unset chip clears the mucus sign',
    );
    expect(
      stored.mucusQuality,
      isNull,
      reason: 'the unset chip clears the mucus quality with the sign',
    );
  });

  testWidgets('disturbance chips combine into one mask and clearing one keeps '
      'the others', (tester) async {
    final harness = await pumpForm(tester);

    await tapChip(tester, 'disturbance', 'sp');
    await tapChip(tester, 'disturbance', 'kr');
    expect(
      filterChipSelected(tester, 'disturbance', 'sp'),
      isTrue,
      reason: 'guard: the sp chip stays selected beside kr',
    );
    expect(filterChipSelected(tester, 'disturbance', 'kr'), isTrue);

    await save(tester);
    expect(
      (await storedDay(harness, harness.selectedDay)).tempDisturbances,
      TempDisturbance.sp.bit | TempDisturbance.kr.bit,
      reason: 'independent disturbance chips save as the OR of their bits',
    );

    await tapChip(tester, 'disturbance', 'sp');
    expect(filterChipSelected(tester, 'disturbance', 'kr'), isTrue);
    await save(tester);
    expect(
      (await storedDay(harness, harness.selectedDay)).tempDisturbances,
      TempDisturbance.kr.bit,
      reason: 'clearing one disturbance keeps the other bits',
    );
  });
}
