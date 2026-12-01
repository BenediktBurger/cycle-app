// The cycle list's expansion set is widget state keyed by cycle start: it
// survives stream-driven rebuilds and outlives a cycle that leaves the data.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'support/diary_harness.dart';
import 'support/finders.dart';

final _now = DateTime.utc(2026, 9, 15);
final _augStart = DateTime.utc(2026, 8, 10);
final _sepStart = DateTime.utc(2026, 9, 10);

DateTime _day(int month, int day) => DateTime.utc(2026, month, day);

Future<void> _seedTwoCycles(CycleDatabase db) async {
  await db.transaction(() async {
    for (var i = 0; i < 5; i++) {
      await db.entriesDao.upsertDaily(
        DailyEntry(date: _day(8, 10 + i), bbtC: 36.4),
      );
    }
    for (var i = 0; i < 5; i++) {
      await db.entriesDao.upsertDaily(
        DailyEntry(date: _day(9, 10 + i), bbtC: 36.5),
      );
    }
    await db.marksDao.addMark(_augStart, CycleMarkTypes.cycleStart);
    await db.marksDao.addMark(_sepStart, CycleMarkTypes.cycleStart);
  });
}

final _harness = DiaryHarness(now: _now);

Future<void> _pumpList(WidgetTester tester, {DateTime? selectedDay}) async {
  _harness.tallSurface(tester);
  await tester.pumpWidget(
    _harness.scope(seed: _seedTwoCycles, selectedDay: selectedDay),
  );
  await tester.pumpAndSettle();
}

String _tileLabel(DateTime day) =>
    DateFormat.yMd('de').format(DateOnly.normalize(day));

Finder _tile(DateTime day) => find.text(_tileLabel(day));

void main() {
  testWidgets('collapsing a cycle removes its day tiles and re-expanding '
      'rebuilds them', (tester) async {
    await _pumpList(tester);

    final header = find.byType(ExpansionTile).first;
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(
      _tile(_now),
      findsOneWidget,
      reason: 'the expanded cycle builds its newest day tile',
    );

    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(
      _tile(_now),
      findsNothing,
      reason:
          'a collapsed cycle carries no day-list sliver, so no day tile '
          'is built',
    );

    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(
      _tile(_now),
      findsOneWidget,
      reason: 're-expanding rebuilds the day tiles',
    );
  });

  testWidgets('expanding one cycle leaves the other collapsed', (tester) async {
    await _pumpList(tester);

    final headers = find.byType(ExpansionTile);
    expect(
      headers,
      findsNWidgets(2),
      reason: 'the fixture carries both cycles',
    );

    await tester.tap(headers.last);
    await tester.pumpAndSettle();
    expect(
      _tile(DateOnly.previousDay(_sepStart)),
      findsOneWidget,
      reason: 'the expanded older cycle builds its newest day tile',
    );
    expect(
      _tile(_now),
      findsNothing,
      reason: 'the collapsed newer cycle builds no day tile',
    );
  });

  testWidgets('an expanded cycle stays expanded when a save re-emits the '
      'entries stream', (tester) async {
    await _pumpList(tester, selectedDay: _day(9, 12));

    final headers = find.byType(ExpansionTile);
    await tester.tap(headers.first);
    await tester.pumpAndSettle();
    final retained = tester.element(headers.first);
    expect(_tile(_now), findsOneWidget);

    await tester.tap(diarySaveButton());
    await tester.pumpAndSettle();

    // Guard: the write committed, so the watched entries stream emitted.
    expect(find.text('Gespeichert.'), findsOneWidget);

    expect(
      _tile(_now),
      findsOneWidget,
      reason: 'the expanded cycle keeps its day tiles through the re-emission',
    );
    expect(
      tester.element(headers.first),
      same(retained),
      reason: 'the keyed header element survives the save-driven rebuild',
    );
  });

  testWidgets('a cycle that vanishes and reappears renders expanded again', (
    tester,
  ) async {
    await _pumpList(tester);

    final headers = find.byType(ExpansionTile);
    await tester.tap(headers.first);
    await tester.pumpAndSettle();
    expect(_tile(_now), findsOneWidget);
    final retained = tester.element(headers.first);

    await _harness.db!.marksDao.deleteMark(
      _sepStart,
      CycleMarkTypes.cycleStart,
    );
    await tester.pumpAndSettle();
    expect(
      find.byType(ExpansionTile),
      findsOneWidget,
      reason: 'the fixture sanity: the newer cycle left the stream',
    );
    expect(_tile(_now), findsNothing);

    await _harness.db!.marksDao.addMark(_sepStart, CycleMarkTypes.cycleStart);
    await tester.pumpAndSettle();
    expect(find.byType(ExpansionTile), findsNWidgets(2));
    expect(
      tester.element(find.byType(ExpansionTile).first),
      isNot(same(retained)),
      reason: 'the reappeared cycle built a new header element',
    );
    expect(
      _tile(_now),
      findsOneWidget,
      reason: 'the retained expansion key re-expands the reappeared cycle',
    );
  });
}
