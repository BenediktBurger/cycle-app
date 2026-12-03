// Offboarding analysis export: an app export document becomes four CSV analysis tables plus a README.

import 'dart:convert';
import 'dart:io' show File;

import 'package:cycle_app/domain/converter/analysis_export.dart';
import 'package:flutter_test/flutter_test.dart';

const entriesHeader =
    'date,bbt_c,measured_at,bleeding,disturbance_late_bed,'
    'disturbance_frequent_waking,disturbance_alcohol,disturbance_illness,'
    'mucus_sign,mucus_quality,cervix_position,cervix_opening,'
    'cervix_firmness,pain_breast,pain_mittelschmerz,sex_morning,sex_midday,'
    'sex_evening,notes';

const marksHeader = 'entry_date,mark_type,author';
const customMarksHeader = 'date,category,label';
const methodsHeader = 'date,method,thermometer';

String exportDocument({
  int version = 6,
  List<Map<String, Object?>> entries = const [],
  List<Map<String, Object?>> marks = const [],
  List<Map<String, Object?>>? methods,
}) => jsonEncode({
  'schema_version': version,
  'exported_at': '2026-03-02T07:00:00Z',
  'entries': entries,
  'marks': marks,
  'methods': ?methods,
});

/// RFC-4180 reader for the test side: handles quoted commas, doubled quotes
/// and CRLF record separators.
List<List<String>> parseCsv(String raw) {
  final rows = <List<String>>[];
  var row = <String>[];
  var field = StringBuffer();
  var inQuotes = false;

  void endField() {
    row.add(field.toString());
    field = StringBuffer();
  }

  void endRow() {
    endField();
    rows.add(row);
    row = <String>[];
  }

  for (var i = 0; i < raw.length; i++) {
    final char = raw[i];
    if (inQuotes) {
      if (char == '"') {
        if (i + 1 < raw.length && raw[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(char);
      }
    } else if (char == '"') {
      inQuotes = true;
    } else if (char == ',') {
      endField();
    } else if (char == '\r') {
      if (i + 1 < raw.length && raw[i + 1] == '\n') i++;
      endRow();
    } else if (char == '\n') {
      endRow();
    } else {
      field.write(char);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

Map<String, String> recordBy(String csv, String keyColumn, String keyValue) {
  final rows = parseCsv(csv);
  final header = rows.first;
  final keyIndex = header.indexOf(keyColumn);
  expect(keyIndex, isNot(-1), reason: 'missing key column $keyColumn');
  final record = rows
      .skip(1)
      .firstWhere(
        (row) => row[keyIndex] == keyValue,
        orElse: () => throw StateError('no $keyColumn=$keyValue row in $csv'),
      );
  return {for (var i = 0; i < header.length; i++) header[i]: record[i]};
}

void main() {
  group('headers and record shape', () {
    test('every CSV starts with its exact ordered header', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01'},
          ],
        ),
      );

      expect(result.entriesCsv.split('\r\n').first, entriesHeader);
      expect(result.marksCsv.split('\r\n').first, marksHeader);
      expect(result.customMarksCsv.split('\r\n').first, customMarksHeader);
      expect(result.methodsCsv.split('\r\n').first, methodsHeader);
    });

    test('CSV records use CRLF, no BOM, and every record ends CRLF', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01'},
          ],
        ),
      );

      for (final csv in [
        result.entriesCsv,
        result.marksCsv,
        result.customMarksCsv,
        result.methodsCsv,
      ]) {
        expect(csv.startsWith('\uFEFF'), isFalse);
        expect(csv.endsWith('\r\n'), isTrue);
        expect(csv.replaceAll('\r\n', '').contains('\n'), isFalse);
      }
      expect(result.entriesCsv, contains('\r\n2026-03-01,'));
    });
  });

  group('entries.csv decoded values', () {
    test('a populated day maps every app field to its analysis column', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {
              'date': '2026-03-04',
              'bbt_c': 36.65,
              'measured_at_minutes': 405,
              'bleeding': 4,
              'temp_disturbances': 15,
              'mucus_sign': 's',
              'mucus_quality': 'ew',
              'cervix_position': 'veryHigh',
              'cervix_opening': 'middle',
              'cervix_firmness': 'halfSoft',
              'pain_breast': true,
              'pain_mittelschmerz': true,
              'sex_timings': 7,
              'notes': 'Notiz, mit "Zitat"',
            },
          ],
        ),
      );
      final row = recordBy(result.entriesCsv, 'date', '2026-03-04');

      expect(row, {
        'date': '2026-03-04',
        'bbt_c': '36.65',
        'measured_at': '06:45',
        'bleeding': '4',
        'disturbance_late_bed': 'true',
        'disturbance_frequent_waking': 'true',
        'disturbance_alcohol': 'true',
        'disturbance_illness': 'true',
        'mucus_sign': 's',
        'mucus_quality': 'ew',
        'cervix_position': 'veryHigh',
        'cervix_opening': 'middle',
        'cervix_firmness': 'halfSoft',
        'pain_breast': 'true',
        'pain_mittelschmerz': 'true',
        'sex_morning': 'true',
        'sex_midday': 'true',
        'sex_evening': 'true',
        'notes': 'Notiz, mit "Zitat"',
      });
      expect(result.entriesCsv, contains('"Notiz, mit ""Zitat"""'));
    });

    test('a neutral day keeps the numeric zero and blank optional fields', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01'},
          ],
        ),
      );
      final row = recordBy(result.entriesCsv, 'date', '2026-03-01');

      expect(row['bbt_c'], '');
      expect(row['measured_at'], '');
      expect(row['bleeding'], '0');
      expect(row['mucus_sign'], '');
      expect(row['mucus_quality'], '');
      expect(row['cervix_position'], '');
      expect(row['cervix_opening'], '');
      expect(row['cervix_firmness'], '');
      expect(row['notes'], '');
      for (final column in const [
        'disturbance_late_bed',
        'disturbance_frequent_waking',
        'disturbance_alcohol',
        'disturbance_illness',
        'pain_breast',
        'pain_mittelschmerz',
        'sex_morning',
        'sex_midday',
        'sex_evening',
      ]) {
        expect(row[column], 'false', reason: '$column is a neutral boolean');
      }
    });

    test('an embedded line break is quoted as one CSV field', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01', 'notes': 'line one\nline two'},
          ],
        ),
      );

      final rows = parseCsv(result.entriesCsv);
      expect(rows, hasLength(2));
      expect(rows.last.last, 'line one\nline two');
    });
  });

  group('spreadsheet formula neutralization', () {
    test('free-text fields starting with a formula character get an '
        'apostrophe', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {
              'date': '2026-03-01',
              'bbt_c': 36.65,
              'notes': '=SUM(A1:A2)',
              'custom_marks': {
                '+Kategorie': ['-Label'],
              },
            },
          ],
          marks: [
            {'entry_date': '2026-03-01', 'mark_type': '@mark', 'author': '=A1'},
          ],
          methods: [
            {
              'date': '2026-03-01',
              'method': 'vaginal',
              'thermometer': '-Thermo',
            },
          ],
        ),
      );

      final entry = recordBy(result.entriesCsv, 'date', '2026-03-01');
      expect(entry['notes'], "'=SUM(A1:A2)");
      expect(entry['bbt_c'], '36.65');

      final custom = recordBy(result.customMarksCsv, 'category', "'+Kategorie");
      expect(custom['label'], "'-Label");

      final mark = recordBy(result.marksCsv, 'mark_type', "'@mark");
      expect(mark['author'], "'=A1");

      final method = recordBy(result.methodsCsv, 'date', '2026-03-01');
      expect(method['thermometer'], "'-Thermo");
    });

    test('formula characters away from the start and numbers stay '
        'unchanged', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {
              'date': '2026-03-01',
              'bbt_c': -0.5,
              'bleeding': 2,
              'notes': 'value = 1 + 1',
            },
          ],
        ),
      );

      final entry = recordBy(result.entriesCsv, 'date', '2026-03-01');
      expect(entry['notes'], 'value = 1 + 1');
      expect(entry['bbt_c'], '-0.5');
      expect(entry['bleeding'], '2');
    });

    test('a leading carriage return is neutralized and CSV-quoted', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01', 'notes': '\r=cmd'},
          ],
        ),
      );

      expect(result.entriesCsv, contains('"\'\r=cmd"'));
    });

    test('a leading tab is neutralized', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01', 'notes': '\t=cmd'},
          ],
        ),
      );

      final entry = recordBy(result.entriesCsv, 'date', '2026-03-01');
      expect(entry['notes'], "'\t=cmd");
    });
  });

  group('marks.csv', () {
    test('known and unknown future mark tokens pass through unchanged', () {
      final result = buildAnalysisExport(
        exportDocument(
          marks: [
            {
              'entry_date': '2026-03-05',
              'mark_type': 'futureToken',
              'author': 'user',
            },
            {
              'entry_date': '2026-03-06',
              'mark_type': 'temperatureRise',
              'author': 'import',
            },
          ],
        ),
      );

      expect(recordBy(result.marksCsv, 'entry_date', '2026-03-05'), {
        'entry_date': '2026-03-05',
        'mark_type': 'futureToken',
        'author': 'user',
      });
      expect(
        recordBy(result.marksCsv, 'entry_date', '2026-03-06')['mark_type'],
        'temperatureRise',
      );
    });
  });

  group('custom-marks.csv', () {
    test(
      'ticks become rows and an entry-less category keeps a blank label',
      () {
        final result = buildAnalysisExport(
          exportDocument(
            entries: [
              {
                'date': '2026-03-06',
                'custom_marks': {
                  'Sport': ['Joggen', 'Kraft'],
                  'Leer': <String>[],
                },
              },
              {
                'date': '2026-03-07',
                'custom_marks': {
                  '': ['ohne Kategorie'],
                },
              },
            ],
          ),
        );

        final rows = parseCsv(result.customMarksCsv);
        expect(rows.skip(1).toList(), [
          ['2026-03-06', 'Sport', 'Joggen'],
          ['2026-03-06', 'Sport', 'Kraft'],
          ['2026-03-06', 'Leer', ''],
          ['2026-03-07', '', 'ohne Kategorie'],
        ]);
      },
    );
  });

  group('methods.csv', () {
    test('snapshot rows carry the route and an optional thermometer', () {
      final result = buildAnalysisExport(
        exportDocument(
          methods: [
            {
              'date': '2026-03-01',
              'method': 'vaginal',
              'thermometer': 'Thermo A',
            },
            {'date': '2026-03-05', 'method': 'rectal'},
          ],
        ),
      );

      final rows = parseCsv(result.methodsCsv);
      expect(rows.skip(1).toList(), [
        ['2026-03-01', 'vaginal', 'Thermo A'],
        ['2026-03-05', 'rectal', ''],
      ]);
    });
  });

  group('decoded rows and schema versions', () {
    test(
      'legacy v1 exclude flags translate and the generic pain flag drops',
      () {
        final result = buildAnalysisExport(
          exportDocument(
            version: 1,
            entries: [
              {
                'date': '2026-03-01',
                'bleeding': 'period',
                'exclude_illness': true,
                'exclude_alcohol': true,
                'exclude_travel': true,
                'exclude_other': true,
                'pain': true,
                'notes': 'legacy day',
              },
            ],
          ),
        );
        final row = recordBy(result.entriesCsv, 'date', '2026-03-01');

        expect(row['bleeding'], '3');
        expect(row['disturbance_illness'], 'true');
        expect(row['disturbance_alcohol'], 'true');
        expect(row['disturbance_late_bed'], 'false');
        expect(row['disturbance_frequent_waking'], 'false');
        expect(row['pain_breast'], 'false');
        expect(row['pain_mittelschmerz'], 'false');
        expect(row['notes'], 'legacy day');
      },
    );

    test('schema versions 1 through 6 are accepted', () {
      for (var version = 1; version <= 6; version++) {
        final result = buildAnalysisExport(
          exportDocument(
            version: version,
            entries: [
              {'date': '2026-03-01', 'bleeding': 'spotting'},
            ],
          ),
        );
        expect(
          recordBy(result.entriesCsv, 'date', '2026-03-01')['bleeding'],
          '1',
          reason: 'schema version $version is an accepted input',
        );
      }
    });

    test('schema version 7 is rejected by the shared parser', () {
      expect(
        () => buildAnalysisExport(exportDocument(version: 7)),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('skipped and duplicate rows', () {
    test('invalid entry, mark and method rows are skipped and counted', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01'},
            {'date': '2026-02-30'},
            {'date': '2026-03-02', 'bleeding': 99},
          ],
          marks: [
            {'entry_date': '2026-03-03', 'mark_type': 'cycleStart'},
            {'entry_date': 'bad', 'mark_type': 'cycleStart'},
            {'entry_date': '2026-03-04', 'mark_type': ''},
            {'entry_date': '2026-03-05', 'mark_type': 42},
          ],
          methods: [
            {'date': '2026-03-01', 'method': 'oral'},
            {'date': '2026-03-02', 'method': 'sauna'},
            {'date': 'nope', 'method': 'vaginal'},
          ],
        ),
      );

      expect(result.stats.entries, 1);
      expect(result.stats.entriesInvalid, 2);
      expect(result.stats.marks, 1);
      expect(result.stats.marksInvalid, 3);
      expect(result.stats.methods, 1);
      expect(result.stats.methodsInvalid, 2);
      expect(parseCsv(result.entriesCsv), hasLength(2));
      expect(parseCsv(result.marksCsv), hasLength(2));
      expect(parseCsv(result.methodsCsv), hasLength(2));
      expect(result.readme, contains('invalid rows skipped: 2'));
      expect(result.readme, contains('invalid rows skipped: 3'));
    });

    test('duplicate day keys keep the first occurrence', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01', 'bleeding': 1, 'notes': 'first'},
            {'date': '2026-03-01', 'bleeding': 4, 'notes': 'second'},
          ],
          marks: [
            {
              'entry_date': '2026-03-02',
              'mark_type': 'cycleStart',
              'author': 'first',
            },
            {
              'entry_date': '2026-03-02',
              'mark_type': 'cycleStart',
              'author': 'second',
            },
          ],
          methods: [
            {'date': '2026-03-03', 'method': 'vaginal'},
            {'date': '2026-03-03', 'method': 'rectal'},
          ],
        ),
      );

      expect(result.stats.entries, 1);
      expect(result.stats.entriesDuplicate, 1);
      expect(result.stats.marks, 1);
      expect(result.stats.marksDuplicate, 1);
      expect(result.stats.methods, 1);
      expect(result.stats.methodsDuplicate, 1);
      final entry = recordBy(result.entriesCsv, 'date', '2026-03-01');
      expect(entry['bleeding'], '1');
      expect(entry['notes'], 'first');
      expect(
        recordBy(result.marksCsv, 'entry_date', '2026-03-02')['author'],
        'first',
      );
      expect(
        recordBy(result.methodsCsv, 'date', '2026-03-03')['method'],
        'vaginal',
      );
      expect(result.readme, contains('first occurrence wins'));
    });
  });

  group('README', () {
    test('contains every column, token vocabulary and loss note', () {
      final result = buildAnalysisExport(
        exportDocument(
          entries: [
            {'date': '2026-03-01'},
          ],
        ),
      );
      final readme = result.readme;

      for (final header in [
        entriesHeader,
        marksHeader,
        customMarksHeader,
        methodsHeader,
      ]) {
        for (final column in header.split(',')) {
          expect(readme, contains('`$column`'));
        }
      }
      for (final token in const [
        'spotting',
        'maximum',
        'sp',
        'frequent',
        'alk',
        'kr',
        'nothing',
        'veryHigh',
        'halfSoft',
        'vaginal',
      ]) {
        expect(readme, contains(token));
      }
      for (final phrase in const [
        'Category definitions and unticked labels are not present',
        'Unknown future entry keys and unknown mask bits have no column',
        'pain: true',
        'exclude_travel',
        'exclude_other',
        'not restorable',
        'JSON export remains the only backup',
      ]) {
        expect(readme, contains(phrase));
      }
      expect(readme, contains('rows written: 1'));
      expect(readme, contains('first occurrence wins'));
      expect(
        readme,
        contains('prefixed with an apostrophe'),
        reason: 'the data dictionary must describe formula neutralization',
      );
      expect(
        readme,
        isNot(contains('first occurrence (first occurrence wins)')),
        reason: 'the row-handling sentence must not repeat its own rule',
      );
    });
  });

  group('example-cycle.json fixture', () {
    final raw = File('examples/example-cycle.json').readAsStringSync();

    test('decodes the committed example cycle into the analysis tables', () {
      final result = buildAnalysisExport(raw);

      expect(result.stats.entries, 27);
      expect(result.stats.entriesInvalid, 0);
      expect(result.stats.entriesDuplicate, 0);
      expect(result.stats.marks, 7);
      expect(result.stats.methods, 0);
    });

    test('reads temperature, time, mucus and sex timings from the fixture', () {
      final result = buildAnalysisExport(raw);
      final row = recordBy(result.entriesCsv, 'date', '2026-08-25');

      expect(row['bbt_c'], '36.8');
      expect(row['measured_at'], '08:30');
      expect(row['mucus_sign'], 't');
      expect(row['sex_midday'], 'true');
      expect(row['sex_morning'], 'false');
      expect(row['sex_evening'], 'false');
    });

    test(
      'disturbance mask and quoted notes survive the fixture round trip',
      () {
        final result = buildAnalysisExport(raw);
        final row = recordBy(result.entriesCsv, 'date', '2026-08-26');

        expect(row['disturbance_late_bed'], 'true');
        expect(row['disturbance_frequent_waking'], 'false');
        expect(row['disturbance_alcohol'], 'true');
        expect(row['disturbance_illness'], 'false');
        expect(row['notes'], '[temp] alk, sp');
        expect(result.entriesCsv, contains('"[temp] alk, sp"'));
      },
    );

    test('translates the legacy temperature-rise mark token', () {
      final result = buildAnalysisExport(raw);

      expect(
        recordBy(result.marksCsv, 'entry_date', '2026-09-02')['mark_type'],
        'temperatureRise',
      );
    });
  });
}
