// The boundary between the diary's watched streams and its widget-local form
// state: the entry list follows the streams live, the entry form only reloads
// on a calendar-day change (and never on its own save).
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/mucus.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/diary_harness.dart';
import 'support/finders.dart';
import 'support/temperature_wheel.dart';

final _harness = DiaryHarness(now: DateTime.utc(2026, 9, 15, 14, 35));

DateTime get _day => _harness.selectedDay;

Finder get _excludeSwitch =>
    find.byKey(const ValueKey('diaryExcludeTemperatureSwitch'));

Finder get _cycleStartSwitch =>
    find.byKey(const ValueKey('diaryCycleStartSwitch'));

bool _switchValue(WidgetTester tester, Finder switchTile) =>
    tester.widget<SwitchListTile>(switchTile).value;

bool _chipSelected(WidgetTester tester, Finder chip) =>
    tester.widget<ChoiceChip>(chip).selected;

/// Writes through the harness database behind the widget, then lets the
/// watched streams rebuild — the "another surface" of these scenarios.
Future<void> _writeOutOfBand(
  WidgetTester tester,
  Future<void> Function(CycleDatabase db) write,
) async {
  await write(_harness.db!);
  await tester.pumpAndSettle();
}

/// Steps off the selected day and back, which is the only path that reloads
/// the form (`selectedDateProvider` listener), then settles the reload.
Future<void> _leaveAndReturn(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.chevron_right));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.chevron_left));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'a mark placed or removed by another surface leaves the form switches '
    'unchanged until the day is reloaded',
    (tester) async {
      _harness.tallSurface(tester);
      await tester.pumpWidget(_harness.scope());
      await tester.pumpAndSettle();

      expect(
        _switchValue(tester, _excludeSwitch),
        isFalse,
        reason: 'guard: the fresh day loads both switches off',
      );
      expect(_switchValue(tester, _cycleStartSwitch), isFalse);

      await _writeOutOfBand(tester, (db) async {
        await db.marksDao.addMark(_day, CycleMarkTypes.ignoreTemperature);
        await db.marksDao.addMark(_day, CycleMarkTypes.cycleStart);
      });

      expect(
        _switchValue(tester, _excludeSwitch),
        isFalse,
        reason:
            'a mark written while the form is open does not live-switch '
            'the exclude toggle',
      );
      expect(
        _switchValue(tester, _cycleStartSwitch),
        isFalse,
        reason:
            'a mark written while the form is open does not live-switch '
            'the cycle-start toggle either',
      );

      await _leaveAndReturn(tester);

      expect(
        _switchValue(tester, _excludeSwitch),
        isTrue,
        reason:
            'a day change reloads the form, which seeds the exclude switch '
            'from the actual mark state',
      );
      expect(
        _switchValue(tester, _cycleStartSwitch),
        isTrue,
        reason:
            'a day change reloads the form, which seeds the cycle-start '
            'switch from the actual mark state',
      );

      await _writeOutOfBand(tester, (db) async {
        await db.marksDao.deleteMark(_day, CycleMarkTypes.ignoreTemperature);
        await db.marksDao.deleteMark(_day, CycleMarkTypes.cycleStart);
      });

      expect(
        _switchValue(tester, _excludeSwitch),
        isTrue,
        reason:
            'removing the mark from another surface while the form is open '
            'leaves the exclude switch untouched',
      );
      expect(
        _switchValue(tester, _cycleStartSwitch),
        isTrue,
        reason:
            'removing the mark from another surface while the form is open '
            'leaves the cycle-start switch untouched',
      );

      await _leaveAndReturn(tester);

      expect(
        _switchValue(tester, _excludeSwitch),
        isFalse,
        reason:
            'the reload after the removal seeds the exclude switch off — '
            'the mark state, not a stale widget flag, decides',
      );
      expect(
        _switchValue(tester, _cycleStartSwitch),
        isFalse,
        reason: 'the reload after the removal seeds the cycle-start switch off',
      );
    },
  );

  testWidgets(
    'an entry rewritten by another surface does not replace the in-progress '
    'form state',
    (tester) async {
      _harness.tallSurface(tester);
      await tester.pumpWidget(
        _harness.scope(
          seed: (db) async {
            await db.entriesDao.upsertDaily(
              DailyEntry(date: _day, bbtC: 36.5, bleeding: Bleeding.light),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      expect(
        find.text('36,50 °C'),
        findsOneWidget,
        reason: 'fixture: the tile renders the stored row',
      );

      await tester.tap(diaryChip('bleeding', Bleeding.heavy.name));
      await tester.pumpAndSettle();
      await scrollTemperatureWheel(tester, from: 36.50, to: 36.60);
      expect(
        diaryTemperatureCenteredValue(tester),
        '36,60',
        reason: 'fixture: the unsaved temperature edit is on the wheel',
      );

      await _writeOutOfBand(tester, (db) async {
        await db.entriesDao.upsertDaily(
          DailyEntry(
            date: _day,
            bbtC: 36.8,
            bleeding: Bleeding.spotting,
            mucusSign: MucusSign.s,
            mucusQuality: MucusQuality.ew,
            notes: 'extern',
          ),
        );
      });

      expect(
        diaryTemperatureCenteredValue(tester),
        '36,60',
        reason:
            'the rewritten row never reaches the open form — the in-progress '
            'temperature edit survives the streams rebuild',
      );
      expect(
        diaryTemperatureWheelSolid(tester),
        isTrue,
        reason: 'the unsaved committed value is still the form\'s own',
      );
      expect(
        _chipSelected(tester, diaryChip('bleeding', 'heavy')),
        isTrue,
        reason: 'the in-progress bleeding edit survives the stream rebuild',
      );
      expect(
        _chipSelected(tester, diaryChip('bleeding', 'spotting')),
        isFalse,
        reason: 'the externally written bleeding never reaches the form',
      );
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        isEmpty,
        reason: 'the externally written note never reaches the notes field',
      );

      expect(
        find.text('36,80 °C'),
        findsOneWidget,
        reason: 'the day tile re-renders from the rewritten stream row',
      );
      expect(
        find.text('extern'),
        findsOneWidget,
        reason:
            'the external note shows on the tile — only there, not in the '
            'open form',
      );

      await tester.tap(diarySaveButton());
      await tester.pumpAndSettle();
      expect(
        find.text('Gespeichert.'),
        findsOneWidget,
        reason: 'guard: the save committed',
      );

      final stored = dailyEntryFromDrift(
        (await _harness.db!.entriesDao.entryFor(_day))!,
      );
      expect(
        stored.bbtC,
        36.6,
        reason: 'the form\'s own value wins over the externally written row',
      );
      expect(
        stored.measuredAtMinutes,
        14 * 60 + 35,
        reason: 'the form\'s stamped measurement time is saved with it',
      );
      expect(stored.bleeding, Bleeding.heavy);
      expect(
        stored.mucusSign,
        isNull,
        reason:
            'the full-replace save writes the form state, nulls included: '
            'the external sign is gone',
      );
      expect(stored.mucusQuality, isNull);
      expect(
        stored.notes,
        isNull,
        reason:
            'the externally written note is overwritten by the form\'s '
            'empty field',
      );
    },
  );

  testWidgets(
    'a save keeps the form state and the list gains the day through the '
    'stream',
    (tester) async {
      const noEntries =
          'Noch keine Einträge. Trage oben deinen ersten Tag ein.';

      _harness.tallSurface(tester);
      await tester.pumpWidget(_harness.scope());
      await tester.pumpAndSettle();

      expect(
        find.text(noEntries),
        findsOneWidget,
        reason: 'guard: the empty database shows the empty state',
      );

      await tester.tap(diaryChip('bleeding', Bleeding.heavy.name));
      await tester.pumpAndSettle();
      await scrollTemperatureWheel(tester, from: 36.25, to: 36.50);

      await tester.tap(diarySaveButton());
      await tester.pumpAndSettle();

      expect(
        find.text('Gespeichert.'),
        findsOneWidget,
        reason: 'guard: the save committed',
      );
      expect(
        find.text(noEntries),
        findsNothing,
        reason:
            'the save-driven entries-stream emission replaces the empty '
            'state — no explicit reload is needed',
      );

      expect(
        diaryTemperatureCenteredValue(tester),
        '36,50',
        reason: 'the form keeps its committed value after its own save',
      );
      expect(diaryTemperatureWheelSolid(tester), isTrue);
      expect(
        _chipSelected(tester, diaryChip('bleeding', 'heavy')),
        isTrue,
        reason: 'the form keeps its bleeding selection after the save',
      );
      expect(
        find.text('14:35'),
        findsOneWidget,
        reason: 'the stamped measurement time stays on the form',
      );

      expect(
        find.byType(ExpansionTile),
        findsOneWidget,
        reason: 'the list gained the saved day through the stream',
      );
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      expect(
        find.text('36,50 °C'),
        findsOneWidget,
        reason: 'the built tile of the saved day carries its stored value',
      );
    },
  );
}
