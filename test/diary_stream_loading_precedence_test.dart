// The marks stream owns the list area when both streams fail; a still-loading
// entries stream renders nothing — no tiles, no error, no empty-state line.
import 'dart:async';

import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/l10n/app_localizations.dart';
import 'package:cycle_app/providers.dart';
import 'package:cycle_app/ui/diary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';
import 'support/finders.dart';
import 'support/provider_fixtures.dart';
import 'support/viewport.dart';

final _diaryDay = DateOnly.normalize(DateTime(2026, 9, 5));

/// The screen over an in-memory database (so the form's hydration never
/// reaches the real opener) with both stream providers replaced.
Widget _scope({
  required Stream<List<DailyEntry>> entries,
  required Stream<List<CycleMark>> marks,
}) => ProviderScope(
  overrides: [
    inMemoryDatabase(),
    dailyEntriesProvider.overrideWith((ref) => entries),
    marksProvider.overrideWith((ref) => marks),
    selectedDatePin(_diaryDay),
  ],
  child: MaterialApp(
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4)),
    ),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: const Scaffold(body: TagebuchScreen()),
  ),
);

Future<void> _pumpList(
  WidgetTester tester, {
  required Stream<List<DailyEntry>> entries,
  required Stream<List<CycleMark>> marks,
}) async {
  useTallSurface(tester);
  await tester.pumpWidget(_scope(entries: entries, marks: marks));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('with both streams failing only the marks error surface '
      'renders', (tester) async {
    await _pumpList(
      tester,
      entries: Stream<List<DailyEntry>>.error(StateError('entries failed')),
      marks: Stream<List<CycleMark>>.error(StateError('marks failed')),
    );

    expect(
      find.byKey(const ValueKey('marksStreamRetryButton')),
      findsOneWidget,
    );
    expect(find.text('Loading failed'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('entriesStreamRetryButton')),
      findsNothing,
      reason: 'the marks error short-circuits the entries-driven list branch',
    );
    expect(find.byType(ExpansionTile), findsNothing);
    expect(
      find.byKey(const ValueKey('diaryTemperatureField')),
      findsOneWidget,
      reason: 'the form above the list stays rendered',
    );
    expect(find.byKey(const ValueKey('diarySaveAction')), findsOneWidget);
  });

  testWidgets('an entries stream that never emits leaves the list area blank '
      'while the form stays usable', (tester) async {
    final entries = StreamController<List<DailyEntry>>();
    addTearDown(entries.close);
    await _pumpList(
      tester,
      entries: entries.stream,
      marks: Stream.value(const <CycleMark>[]),
    );

    expect(find.byType(ExpansionTile), findsNothing);
    expect(
      find.byKey(const ValueKey('entriesStreamRetryButton')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('marksStreamRetryButton')), findsNothing);
    expect(find.text('Loading failed'), findsNothing);
    expect(
      find.text('No entries yet. Enter your first day above.'),
      findsNothing,
      reason:
          'the loading branch renders neither tiles nor the empty-state '
          'line',
    );
    expect(find.byKey(const ValueKey('diarySaveAction')), findsOneWidget);

    await tester.tap(diaryChip('bleeding', 'spotting'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(diaryChip('bleeding', 'spotting')).selected,
      isTrue,
      reason: 'the form above the blank list area still takes input',
    );
  });
}
