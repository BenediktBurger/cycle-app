// The drip onboarding wrapper: the foreign-converter registry, the summary
// shown before download, and the schema gate applied before any mapping.

import 'dart:convert';
import 'dart:io' show File;

import 'package:cycle_app/domain/converter/onboarding.dart';
import 'package:cycle_app/domain/converter/schema_contract.dart';
import 'package:cycle_app/domain/drip_import.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// The committed drip export specimen, read straight from disk (working dir
/// is the repo root when the host test runner starts).
final String dripExportSampleCsv = File(
  'examples/drip-export-sample.csv',
).readAsStringSync();

Map<String, Object?> decodeDocument(String raw) =>
    jsonDecode(raw) as Map<String, Object?>;

Map<String, Object?> entryOn(String document, String date) {
  final entries = decodeDocument(document)['entries']! as List;
  return entries.cast<Map<String, Object?>>().singleWhere(
    (entry) => entry['date'] == date,
  );
}

void main() {
  final converter = foreignConverters.single;

  test('the registry carries drip as its only foreign converter', () {
    expect(foreignConverters, hasLength(1));
    expect(converter.id, 'drip');
  });

  test('a valid drip export becomes a current-version app export document', () {
    final result = convertForeignExport(converter, dripExportSampleCsv);
    final document = decodeDocument(result.document);

    expect(document['schema_version'], exportSchemaVersion);
    final parsed = parseExportJson(result.document);
    expect(parsed.entries, isNotEmpty);
    expect(parsed.marks, isNotEmpty);
  });

  test('the converted document carries the mapper custom categories and '
      'entry marks', () {
    final mapped = dripCsvToExportJson(dripExportSampleCsv);
    final result = convertForeignExport(converter, dripExportSampleCsv);
    final mappedDocument = decodeDocument(mapped.json);
    final document = decodeDocument(result.document);

    expect(document['schema_version'], 6);
    expect(document['customCategories'], mappedDocument['customCategories']);
    expect(parseExportJson(result.document).customCategories, hasLength(3));
    expect(entryOn(result.document, '2026-07-06')['custom_marks'], {
      'Pain kinds': ['cramps'],
    });
    expect(entryOn(result.document, '2026-07-17')['custom_marks'], {
      'Sex details': ['partner', 'condom'],
    });
    expect(entryOn(result.document, '2026-08-20')['custom_marks'], {
      'Mood': ['happy', 'energetic'],
    });
    expect(
      entryOn(result.document, '2026-08-16').containsKey('custom_marks'),
      isFalse,
      reason: 'native partner sex carries no custom mark',
    );
  });

  test('a rescued-only CSV carries only its observed family definition', () {
    final result = convertForeignExport(
      converter,
      'date,mood.sad\n2026-01-01,true',
    );
    final document = decodeDocument(result.document);

    expect(document['schema_version'], 6);
    expect(document['customCategories'], [
      {
        'name': 'Mood',
        'visible': true,
        'items': [
          'happy',
          'sad',
          'stressed',
          'balanced',
          'fine',
          'anxious',
          'energetic',
          'fatigue',
          'angry',
          'other',
        ],
      },
    ]);
    expect(entryOn(result.document, '2026-01-01')['custom_marks'], {
      'Mood': ['sad'],
    });
    final parsed = parseExportJson(result.document);
    expect(parsed.entries, hasLength(1));
    expect(parsed.customCategories, hasLength(1));
  });

  test('the summary rows match the shared drip mapper statistics', () {
    final mapped = dripCsvToExportJson(dripExportSampleCsv);
    final result = convertForeignExport(converter, dripExportSampleCsv);

    expect(result.rowsTotal, mapped.stats.rowsTotal);
    expect(result.rowsImported, mapped.stats.rowsImported);
    expect(result.rowsSkippedEmpty, mapped.stats.rowsSkippedEmpty);
    expect(result.rowsInvalid, mapped.stats.rowsInvalid);
    expect(result.rowsTotal, greaterThan(0));
    expect(result.rowsImported, greaterThan(0));
  });

  test('the summary shows the derived cycle-start and exclusion marks', () {
    final result = convertForeignExport(converter, dripExportSampleCsv);
    final marks = parseExportJson(result.document).marks;
    int countOf(String markType) =>
        marks.where((row) => row['mark_type'] == markType).length;

    expect(result.cycleStartMarks, countOf('cycleStart'));
    expect(result.ignoreTemperatureMarks, countOf('ignoreTemperature'));
    expect(result.cycleStartMarks, greaterThan(0));
    expect(result.ignoreTemperatureMarks, greaterThan(0));
  });

  test('the summary lists fields the drip mapping cannot carry', () {
    final result = convertForeignExport(converter, dripExportSampleCsv);

    expect(result.lostFields, isNotEmpty);
    expect(result.lostFields.join(' ').toLowerCase(), contains('mucus'));
  });

  test('an invalid foreign CSV throws the mapper format error', () {
    expect(
      () => convertForeignExport(converter, 'note.value,desire.value\na,1'),
      throwsA(isA<FormatException>()),
    );
  });

  test('maxSchema below the floor is rejected before the CSV is read', () {
    expect(
      () => convertForeignExport(
        converter,
        'this is not a drip export',
        maxSchemaHint: '5',
      ),
      throwsA(isA<SchemaFloorViolation>()),
    );
  });

  test('the sparse projection drops a neutral contraception key and keeps '
      'a non-zero one', () {
    final result = convertForeignExport(converter, dripExportSampleCsv);

    final condomDay = entryOn(result.document, '2026-07-17');
    expect(condomDay['sex_contraception_timings'], SexTiming.midday.bit);
    expect(
      condomDay.containsKey('sex_timings'),
      isFalse,
      reason: 'partner + condom is contraception only',
    );

    final noMethodDay = entryOn(result.document, '2026-08-16');
    expect(noMethodDay['sex_timings'], SexTiming.midday.bit);
    expect(
      noMethodDay.containsKey('sex_contraception_timings'),
      isFalse,
      reason: 'a neutral 0 mask is omitted by the sparse projection',
    );
  });

  test('a bleeding-free day stays sparse in the v6 document and is never '
      'relabelled v1', () {
    final result = convertForeignExport(converter, dripExportSampleCsv);
    final document = decodeDocument(result.document);

    expect(document['schema_version'], exportSchemaVersion);
    final temperatureOnlyDay = entryOn(result.document, '2026-07-18');
    expect(temperatureOnlyDay['bbt_c'], 36.5);
    expect(
      temperatureOnlyDay.containsKey('bleeding'),
      isFalse,
      reason:
          'a bleeding-free day keeps the app writer\'s sparse v6 shape; '
          'relabelling the document v1 would make a ≤v5 app silently '
          'drop that day',
    );
    expect(entryOn(result.document, '2026-07-05')['bleeding'], 3);
  });
}
