// Pins: the no-time fallback to the clock, stored-time seeding that survives a
// reopen (never the clock), confirm, cancel, and the reopen after clearing.

import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/diary_harness.dart';
import 'support/finders.dart';

// The pinned clock: the time-of-day the time picker falls back to whenever
// the form carries no stored time.
final _now = DateTime(2026, 4, 10, 14, 35);
final _selected = DateOnly.normalize(_now);

final _harness = DiaryHarness(now: _now);

Future<void> _openTimePicker(WidgetTester tester) async {
  await tester.tap(measuredTimeField());
  await tester.pumpAndSettle();
}

TimePickerDialog _timeDialog(WidgetTester tester) =>
    tester.widget<TimePickerDialog>(find.byType(TimePickerDialog));

Future<void> _confirmDialog(WidgetTester tester, String label) async {
  await tester.tap(find.text(label), warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('with no stored time the time picker applies the current time', (
    WidgetTester tester,
  ) async {
    _harness.tallSurface(tester);
    await tester.pumpWidget(
      _harness.scope(
        seed: (db) async {
          await db.entriesDao.upsertDaily(
            DailyEntry(date: _selected, bbtC: 36.4),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('nicht erfasst'), findsOneWidget);

    await _openTimePicker(tester);

    final dialog = _timeDialog(tester);
    expect(dialog.initialTime, const TimeOfDay(hour: 14, minute: 35));

    await _confirmDialog(tester, 'OK');

    expect(find.text('14:35'), findsOneWidget);

    await tester.tap(diarySaveButton());
    await tester.pumpAndSettle();

    final stored = (await _harness.db!.entriesDao.entryFor(_selected))!;
    expect(
      stored.measuredAtMinutes,
      14 * 60 + 35,
      reason: 'the confirmed current time is stored with the temperature',
    );
  });

  testWidgets('a stored time seeds the picker and confirm and cancel keep it', (
    WidgetTester tester,
  ) async {
    _harness.tallSurface(tester);
    await tester.pumpWidget(
      _harness.scope(
        seed: (db) async {
          await db.entriesDao.upsertDaily(
            DailyEntry(date: _selected, bbtC: 36.4, measuredAtMinutes: 407),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('06:47'), findsOneWidget);

    await _openTimePicker(tester);

    var dialog = _timeDialog(tester);
    expect(dialog.initialTime, const TimeOfDay(hour: 6, minute: 47));

    await _confirmDialog(tester, 'OK');
    expect(find.text('06:47'), findsOneWidget);

    await _openTimePicker(tester);
    dialog = _timeDialog(tester);
    expect(dialog.initialTime, const TimeOfDay(hour: 6, minute: 47));

    await _confirmDialog(tester, 'Abbrechen');
    expect(find.text('06:47'), findsOneWidget);

    await tester.tap(diarySaveButton());
    await tester.pumpAndSettle();

    final stored = (await _harness.db!.entriesDao.entryFor(_selected))!;
    expect(
      stored.measuredAtMinutes,
      407,
      reason: 'neither confirm nor cancel rewrote the stored time',
    );
  });

  testWidgets('after clearing, the time row reopens on the current time', (
    WidgetTester tester,
  ) async {
    _harness.tallSurface(tester);
    await tester.pumpWidget(
      _harness.scope(
        seed: (db) async {
          await db.entriesDao.upsertDaily(
            DailyEntry(date: _selected, bbtC: 36.4, measuredAtMinutes: 407),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('06:47'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('measuredTimeClearButton')));
    await tester.pumpAndSettle();
    expect(find.text('nicht erfasst'), findsOneWidget);

    await _openTimePicker(tester);

    final dialog = _timeDialog(tester);
    expect(dialog.initialTime, const TimeOfDay(hour: 14, minute: 35));

    await _confirmDialog(tester, 'OK');
    expect(find.text('14:35'), findsOneWidget);
  });
}
