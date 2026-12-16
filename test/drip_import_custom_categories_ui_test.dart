// Widget coverage for generated drip custom categories: the imported day's
// generated definitions drive the diary form's chip sections, the stored
// ticks load selected, and the full vocabulary lets a save add an unused
// label without dropping imported ticks.

import 'dart:io' show File;

import 'package:cycle_app/db/export_adapter.dart';
import 'package:cycle_app/db/mappers.dart';
import 'package:cycle_app/domain/custom_categories.dart';
import 'package:cycle_app/domain/drip_import.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/ui/section_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/diary_harness.dart';
import 'support/finders.dart';

final String _dripExportSampleCsv = File(
  'examples/drip-export-sample.csv',
).readAsStringSync();

Finder customMarkChip(String category, String entry) =>
    find.byKey(ValueKey('customMarkChip-$category-$entry'));

void main() {
  testWidgets(
    'imported generated definitions render full vocabulary and edit ticks',
    (tester) async {
      final mapping = dripCsvToExportJson(_dripExportSampleCsv);
      final definitions = parseExportJson(
        mapping.json,
      ).customCategories.map(CustomCategory.fromJson).toList();
      expect(definitions.map((c) => c.name).toList(), [
        'Mood',
        'Pain kinds',
        'Sex details',
      ]);
      expect(definitions.singleWhere((c) => c.name == 'Sex details').items, [
        'solo',
        'partner',
        'condom',
        'pill',
        'iud',
        'patch',
        'ring',
        'implant',
        'diaphragm',
        'other',
      ]);

      final harness = DiaryHarness(now: DateTime(2026, 7, 17, 9));
      await tester.pumpWidget(
        harness.scope(
          customCategories: definitions,
          seed: (db) async {
            await importJsonToDatabase(db, mapping.json);
          },
        ),
      );
      await tester.pumpAndSettle();
      harness.tallSurface(tester, height: 3200);
      await tester.pumpAndSettle();

      for (final category in definitions) {
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is SectionHeader && widget.title == category.name,
          ),
          findsOneWidget,
          reason: '${category.name} section renders',
        );
        for (final item in category.items) {
          final chip = customMarkChip(category.name, item);
          expect(
            chip,
            findsOneWidget,
            reason: '${category.name}/$item chip renders',
          );
          final expectedSelected =
              category.name == 'Sex details' &&
              (item == 'partner' || item == 'condom');
          expect(
            tester.widget<FilterChip>(chip).selected,
            expectedSelected,
            reason: '${category.name}/$item imported tick state',
          );
        }
      }

      await tester.ensureVisible(customMarkChip('Sex details', 'pill'));
      await tester.pumpAndSettle();
      await tester.tap(customMarkChip('Sex details', 'pill'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(diarySaveButton());
      await tester.pumpAndSettle();
      await tester.tap(diarySaveButton());
      await tester.pumpAndSettle();

      final row = await harness.db!.entriesDao.entryFor(harness.selectedDay);
      expect(row, isNotNull);
      expect(dailyEntryFromDrift(row!).customMarks, {
        'Sex details': ['partner', 'condom', 'pill'],
      });
    },
  );
}
