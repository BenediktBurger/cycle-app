// Widget tests of the Tagebuch screen's date picker: the form's date button
// opens the Material picker on the selected day, a confirmed pick moves the
// form and selectedDateProvider onto that day and loads its entry,
// cancelling leaves the day and the form's unsaved edits alone, and the
// picker's selectable window follows the real clock even though the
// chevrons follow the pinned nowProvider.

import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/providers.dart';
import 'package:cycle_app/ui/diary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/diary_harness.dart';
import 'support/finders.dart';
import 'support/formatting.dart';

// The real calendar anchors the fixed pair: the previous month is always
// fully inside the picker's past window, and both days sit in one month, so
// a confirmed pick needs no month walk on any machine date.
final _realToday = DateOnly.normalize(DateTime.now());
final _now = DateTime(
  _realToday.year,
  _realToday.month,
  _realToday.day,
  14,
  35,
);
final _selected = DateTime.utc(_realToday.year, _realToday.month - 1, 3);
final _picked = DateTime.utc(_realToday.year, _realToday.month - 1, 5);

final _harness = DiaryHarness(now: _now);

Finder _dateButton(DateTime day, {DateTime? today}) => find.widgetWithText(
  OutlinedButton,
  germanDayLabel(day, today: today ?? _now),
);

DateTime _selectedDay(WidgetTester tester) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(TagebuchScreen)),
  );
  return container.read(selectedDateProvider);
}

Future<void> _openDatePicker(
  WidgetTester tester,
  DateTime day, {
  DateTime? today,
}) async {
  await tester.tap(_dateButton(day, today: today));
  await tester.pumpAndSettle();
}

DatePickerDialog _dateDialog(WidgetTester tester) =>
    tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));

Future<void> _confirmDialog(WidgetTester tester, String label) async {
  await tester.tap(find.text(label), warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'the date button opens the picker on the selected day and a confirmed '
    'pick loads that day',
    (WidgetTester tester) async {
      _harness.tallSurface(tester);
      await tester.pumpWidget(
        _harness.scope(
          selectedDay: _selected,
          seed: (db) async {
            await db.entriesDao.upsertDaily(
              DailyEntry(date: _selected, bbtC: 36.4),
            );
            await db.entriesDao.upsertDaily(
              DailyEntry(date: _picked, bbtC: 36.5),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(_dateButton(_selected), findsOneWidget);
      expect(diaryTemperatureCenteredValue(tester), '36,40');

      await _openDatePicker(tester, _selected);

      final dialog = _dateDialog(tester);
      expect(
        DateOnly.sameDay(dialog.initialDate!, _selected),
        isTrue,
        reason: 'the picker opens on the form\'s selected day',
      );

      await tester.tap(find.text('${_picked.day}').last, warnIfMissed: false);
      await tester.pumpAndSettle();
      await _confirmDialog(tester, 'OK');

      expect(
        _selectedDay(tester),
        _picked,
        reason: 'the confirmed pick writes the selected day',
      );
      expect(_dateButton(_picked), findsOneWidget);
      expect(
        diaryTemperatureCenteredValue(tester),
        '36,50',
        reason: 'the confirmed day\'s stored entry is loaded into the form',
      );
    },
  );

  testWidgets('cancelling the date picker keeps the day and the unsaved '
      'edits', (WidgetTester tester) async {
    _harness.tallSurface(tester);
    await tester.pumpWidget(
      _harness.scope(
        selectedDay: _selected,
        seed: (db) async {
          await db.entriesDao.upsertDaily(
            DailyEntry(date: _selected, bbtC: 36.4),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(diaryChip('bleeding', 'heavy'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(diaryChip('bleeding', 'heavy')).selected,
      isTrue,
    );

    await _openDatePicker(tester, _selected);
    await _confirmDialog(tester, 'Abbrechen');

    expect(_selectedDay(tester), _selected);
    expect(_dateButton(_selected), findsOneWidget);
    expect(
      tester.widget<ChoiceChip>(diaryChip('bleeding', 'heavy')).selected,
      isTrue,
      reason:
          'cancelling returns null: the day and the unsaved edits stay '
          'exactly as they were',
    );
    expect(diaryTemperatureCenteredValue(tester), '36,40');

    final stored = (await _harness.db!.entriesDao.entryFor(_selected))!;
    expect(
      stored.bleeding,
      Bleeding.none,
      reason: 'no save ran while the picker was open',
    );
  });

  testWidgets('the picker window follows the real clock, not the pinned one', (
    WidgetTester tester,
  ) async {
    final realToday = DateOnly.normalize(DateTime.now());
    final pinnedNow = realToday.subtract(const Duration(days: 30));
    final harness = DiaryHarness(now: pinnedNow);
    final selectedDay = DateOnly.normalize(pinnedNow);

    harness.tallSurface(tester);
    await tester.pumpWidget(harness.scope(selectedDay: selectedDay));
    await tester.pumpAndSettle();

    await _openDatePicker(tester, selectedDay, today: pinnedNow);

    final dialog = _dateDialog(tester);
    expect(
      dialog.lastDate.isAfter(DateOnly.addDays(pinnedNow, 1)),
      isTrue,
      reason:
          'the picker\'s window ends at the real tomorrow, beyond the '
          'pinned clock\'s tomorrow',
    );

    // Walk the calendar from the pinned month to the real current month.
    final months =
        (realToday.year - selectedDay.year) * 12 +
        (realToday.month - selectedDay.month);
    for (var month = 0; month < months; month++) {
      await tester.tap(find.byTooltip('Nächster Monat'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('${realToday.day}').last, warnIfMissed: false);
    await tester.pumpAndSettle();
    await _confirmDialog(tester, 'OK');

    expect(
      _selectedDay(tester),
      realToday,
      reason:
          'the picker\'s window follows the real clock, so the real '
          'current day is selectable although it lies beyond the pinned '
          'clock\'s tomorrow',
    );

    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    expect(
      next.onPressed,
      isNull,
      reason:
          'the chevrons follow nowProvider and refuse to step past its '
          'pinned tomorrow, unlike the picker that just accepted the day',
    );
  });
}
