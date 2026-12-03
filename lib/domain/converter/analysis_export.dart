// Offboarding analysis export: a validated app export document becomes four
// RFC-4180 CSV tables plus a README.

import '../export_import.dart';
import '../export_row.dart';
import '../models.dart';

/// One documented CSV column; the CSV header and the README table both come
/// from these definitions.
final class AnalysisColumn {
  const AnalysisColumn(this.name, this.description);

  final String name;
  final String description;
}

const List<AnalysisColumn> entriesColumns = [
  AnalysisColumn('date', '`YYYY-MM-DD`'),
  AnalysisColumn(
    'bbt_c',
    'basal body temperature in °C; blank when not measured',
  ),
  AnalysisColumn(
    'measured_at',
    'measurement time of day as `HH:MM`; blank when not recorded',
  ),
  AnalysisColumn(
    'bleeding',
    'numeric level: 0 none, 1 spotting, 2 light, 3 medium, 4 heavy, '
        '5 maximum',
  ),
  AnalysisColumn(
    'disturbance_late_bed',
    '`true`/`false` (app token `sp`, late to bed)',
  ),
  AnalysisColumn(
    'disturbance_frequent_waking',
    '`true`/`false` (app token `a`, frequent night waking)',
  ),
  AnalysisColumn('disturbance_alcohol', '`true`/`false` (app token `alk`)'),
  AnalysisColumn(
    'disturbance_illness',
    '`true`/`false` (app token `kr`, illness)',
  ),
  AnalysisColumn(
    'mucus_sign',
    'app token (`t`, `nothing`, `f`, `s`, `fs`, `a`); blank when not '
        'observed',
  ),
  AnalysisColumn(
    'mucus_quality',
    'app token (`w`, `mi`, `cr`, `kl`, `glb`, `g`, `ew`, `gl`, `fl`, `ns`); '
        'blank when not observed',
  ),
  AnalysisColumn(
    'cervix_position',
    'app token (`low`, `medium`, `high`, `veryHigh`, `unreachable`); blank '
        'when not observed',
  ),
  AnalysisColumn(
    'cervix_opening',
    'app token (`closed`, `middle`, `open`); blank when not observed',
  ),
  AnalysisColumn(
    'cervix_firmness',
    'app token (`hard`, `halfSoft`, `soft`); blank when not observed',
  ),
  AnalysisColumn('pain_breast', '`true`/`false` (letter B)'),
  AnalysisColumn('pain_mittelschmerz', '`true`/`false` (letter M)'),
  AnalysisColumn('sex_morning', '`true`/`false` (morning timing)'),
  AnalysisColumn('sex_midday', '`true`/`false` (midday timing)'),
  AnalysisColumn('sex_evening', '`true`/`false` (evening timing)'),
  AnalysisColumn('notes', 'free text, CSV-quoted'),
];

const List<AnalysisColumn> marksColumns = [
  AnalysisColumn('entry_date', '`YYYY-MM-DD`'),
  AnalysisColumn(
    'mark_type',
    'open mark token; unknown future tokens pass through unchanged',
  ),
  AnalysisColumn('author', 'who placed the mark'),
];

const List<AnalysisColumn> customMarksColumns = [
  AnalysisColumn('date', '`YYYY-MM-DD`'),
  AnalysisColumn('category', 'custom category name'),
  AnalysisColumn(
    'label',
    'ticked label; blank for a category carried without a tick',
  ),
];

const List<AnalysisColumn> methodsColumns = [
  AnalysisColumn('date', '`YYYY-MM-DD` of the state snapshot'),
  AnalysisColumn(
    'method',
    'route token (`vaginal`, `rectal`, `oral`, `other`)',
  ),
  AnalysisColumn('thermometer', 'thermometer name; blank when none'),
];

/// What the analysis tables cannot carry. The generated README lists each
/// entry; `docs/converters.md` is the durable copy.
const List<String> analysisLossNotes = [
  'Category definitions and unticked labels are not present: only the ticks '
      'stored on days are exported, so a label defined but never ticked is '
      'absent.',
  'Unknown future entry keys and unknown mask bits have no column.',
  'A generic `pain: true` from legacy documents has no B/M identity and is '
      'dropped by the app reader.',
  'The legacy `exclude_travel` and `exclude_other` flags have no equivalent '
      'disturbance bit and no column.',
  'The analysis export is not restorable; the app JSON export remains the '
      'only backup.',
];

/// Counts of what the analysis export wrote and skipped.
final class AnalysisExportStats {
  const AnalysisExportStats({
    required this.entries,
    required this.entriesInvalid,
    required this.entriesDuplicate,
    required this.marks,
    required this.marksInvalid,
    required this.marksDuplicate,
    required this.customMarkRows,
    required this.methods,
    required this.methodsInvalid,
    required this.methodsDuplicate,
  });

  final int entries;
  final int entriesInvalid;
  final int entriesDuplicate;
  final int marks;
  final int marksInvalid;
  final int marksDuplicate;
  final int customMarkRows;
  final int methods;
  final int methodsInvalid;
  final int methodsDuplicate;
}

/// The complete offboarding result: four CSV tables plus their README.
final class AnalysisExport {
  const AnalysisExport({
    required this.entriesCsv,
    required this.marksCsv,
    required this.customMarksCsv,
    required this.methodsCsv,
    required this.readme,
    required this.stats,
  });

  final String entriesCsv;
  final String marksCsv;
  final String customMarksCsv;
  final String methodsCsv;
  final String readme;
  final AnalysisExportStats stats;
}

/// Decodes [raw] through the app's own export parser and row decoders, then
/// builds the analysis tables. A document-level error propagates unchanged
/// (unsupported schema versions, broken JSON, broken table lists); invalid
/// rows are skipped and counted, and duplicate keys keep the first occurrence.
AnalysisExport buildAnalysisExport(String raw) {
  final document = parseExportJson(raw);

  final entryRows = <List<String>>[];
  final customMarkRows = <List<String>>[];
  final seenEntryKeys = <String>{};
  var entriesInvalid = 0;
  var entriesDuplicate = 0;

  for (final row in document.entries) {
    final entry = tryDailyEntryFromExport(row);
    if (entry == null) {
      entriesInvalid++;
      continue;
    }
    final day = formatIsoDay(entry.date);
    if (!seenEntryKeys.add(importEntryKey(day))) {
      entriesDuplicate++;
      continue;
    }
    entryRows.add(_entryRow(day, entry));
    for (final category in entry.customMarks.entries) {
      if (category.value.isEmpty) {
        customMarkRows.add([day, _formulaSafe(category.key), '']);
      } else {
        for (final label in category.value) {
          customMarkRows.add([
            day,
            _formulaSafe(category.key),
            _formulaSafe(label),
          ]);
        }
      }
    }
  }

  final markRows = <List<String>>[];
  final seenMarkKeys = <String>{};
  var marksInvalid = 0;
  var marksDuplicate = 0;

  for (final row in document.marks) {
    final rawDay = row['entry_date'];
    final day = rawDay is String ? tryParseIsoDay(rawDay) : null;
    final type = row['mark_type'];
    if (day == null || type is! String || type.isEmpty) {
      marksInvalid++;
      continue;
    }
    final dayText = formatIsoDay(day);
    if (!seenMarkKeys.add(importMarkKey(dayText, type))) {
      marksDuplicate++;
      continue;
    }
    final author = row['author'];
    markRows.add([
      dayText,
      _formulaSafe(type),
      _formulaSafe(author is String && author.isNotEmpty ? author : 'user'),
    ]);
  }

  final methodRows = <List<String>>[];
  final seenMethodKeys = <String>{};
  var methodsInvalid = 0;
  var methodsDuplicate = 0;

  for (final row in document.methods) {
    final snapshot = tryMethodSnapshotFromExport(row);
    if (snapshot == null) {
      methodsInvalid++;
      continue;
    }
    final day = formatIsoDay(snapshot.date);
    if (!seenMethodKeys.add(importMethodKey(day))) {
      methodsDuplicate++;
      continue;
    }
    methodRows.add([
      day,
      snapshot.route.name,
      _formulaSafe(snapshot.thermometer ?? ''),
    ]);
  }

  final stats = AnalysisExportStats(
    entries: entryRows.length,
    entriesInvalid: entriesInvalid,
    entriesDuplicate: entriesDuplicate,
    marks: markRows.length,
    marksInvalid: marksInvalid,
    marksDuplicate: marksDuplicate,
    customMarkRows: customMarkRows.length,
    methods: methodRows.length,
    methodsInvalid: methodsInvalid,
    methodsDuplicate: methodsDuplicate,
  );

  return AnalysisExport(
    entriesCsv: _csv(entriesColumns, entryRows),
    marksCsv: _csv(marksColumns, markRows),
    customMarksCsv: _csv(customMarksColumns, customMarkRows),
    methodsCsv: _csv(methodsColumns, methodRows),
    readme: _readme(stats),
    stats: stats,
  );
}

List<String> _entryRow(String day, DailyEntry entry) {
  final mask = entry.tempDisturbances;
  final timings = entry.sexTimings;
  return [
    day,
    entry.bbtC?.toString() ?? '',
    _formatTime(entry.measuredAtMinutes),
    entry.bleeding.level.toString(),
    _bool((mask & TempDisturbance.sp.bit) != 0),
    _bool((mask & TempDisturbance.a.bit) != 0),
    _bool((mask & TempDisturbance.alk.bit) != 0),
    _bool((mask & TempDisturbance.kr.bit) != 0),
    entry.mucusSign?.name ?? '',
    entry.mucusQuality?.name ?? '',
    entry.cervixPosition?.name ?? '',
    entry.cervixOpening?.name ?? '',
    entry.cervixFirmness?.name ?? '',
    _bool(entry.painBreast),
    _bool(entry.painMittelschmerz),
    _bool((timings & SexTiming.morning.bit) != 0),
    _bool((timings & SexTiming.midday.bit) != 0),
    _bool((timings & SexTiming.evening.bit) != 0),
    _formulaSafe(entry.notes ?? ''),
  ];
}

String _formatTime(int? minutes) {
  if (minutes == null) return '';
  final hour = (minutes ~/ 60).toString().padLeft(2, '0');
  final minute = (minutes % 60).toString().padLeft(2, '0');
  return '$hour:$minute';
}

String _bool(bool value) => value ? 'true' : 'false';

String _csv(List<AnalysisColumn> columns, List<List<String>> rows) {
  final buffer = StringBuffer()
    ..write(columns.map((column) => _csvField(column.name)).join(','))
    ..write('\r\n');
  for (final row in rows) {
    buffer
      ..write(row.map(_csvField).join(','))
      ..write('\r\n');
  }
  return buffer.toString();
}

/// Spreadsheet apps evaluate a cell starting with `=`, `+`, `-`, `@`, a tab,
/// or a carriage return as a formula; a leading apostrophe keeps it literal.
String _formulaSafe(String value) {
  if (value.isEmpty) return value;
  const leading = {'=', '+', '-', '@', '\t', '\r'};
  return leading.contains(value[0]) ? "'$value" : value;
}

String _csvField(String value) {
  if (value.contains('"') ||
      value.contains(',') ||
      value.contains('\n') ||
      value.contains('\r')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String _readme(AnalysisExportStats stats) {
  final buffer = StringBuffer()
    ..writeln('# Cycle analysis export')
    ..writeln()
    ..writeln('This export is an analysis view of an app export document.')
    ..writeln()
    ..writeln('## Files')
    ..writeln()
    ..writeln('| File | Contents |')
    ..writeln('| --- | --- |')
    ..writeln('| `entries.csv` | one row per tracked day |')
    ..writeln('| `marks.csv` | one row per analysis mark |')
    ..writeln(
      '| `custom-marks.csv` | one row per day / category / label tick |',
    )
    ..writeln('| `methods.csv` | one row per measurement-method snapshot |')
    ..writeln('| `README.md` | this dictionary and the loss notes |')
    ..writeln();

  _writeColumns(buffer, 'entries.csv', entriesColumns);
  _writeColumns(buffer, 'marks.csv', marksColumns);
  _writeColumns(buffer, 'custom-marks.csv', customMarksColumns);
  _writeColumns(buffer, 'methods.csv', methodsColumns);

  buffer
    ..writeln('## Row handling')
    ..writeln()
    ..writeln(
      'Rows are decoded through the app\'s own export reader. Invalid rows '
      'are skipped and counted. For duplicate keys, first occurrence wins: '
      'a duplicate day key for entries and methods, or a duplicate day/type '
      'key for marks.',
    )
    ..writeln()
    ..writeln(
      'Free-text cells that start with a formula character (=, +, -, @, tab, '
      'or carriage return) are prefixed with an apostrophe so spreadsheet '
      'apps keep them as text. The prefix exists only in the CSV; the '
      'underlying app data is unchanged.',
    )
    ..writeln()
    ..writeln(
      '- `entries.csv`: rows written: ${stats.entries}; invalid rows '
      'skipped: ${stats.entriesInvalid}; duplicate rows skipped: '
      '${stats.entriesDuplicate}.',
    )
    ..writeln(
      '- `marks.csv`: rows written: ${stats.marks}; invalid rows skipped: '
      '${stats.marksInvalid}; duplicate rows skipped: ${stats.marksDuplicate}.',
    )
    ..writeln('- `custom-marks.csv`: rows written: ${stats.customMarkRows}.')
    ..writeln(
      '- `methods.csv`: rows written: ${stats.methods}; invalid rows skipped: '
      '${stats.methodsInvalid}; duplicate rows skipped: '
      '${stats.methodsDuplicate}.',
    )
    ..writeln()
    ..writeln('## Loss notes')
    ..writeln();
  for (final note in analysisLossNotes) {
    buffer.writeln('- $note');
  }
  return buffer.toString();
}

void _writeColumns(
  StringBuffer buffer,
  String fileName,
  List<AnalysisColumn> columns,
) {
  buffer
    ..writeln('## `$fileName`')
    ..writeln()
    ..writeln('| Column | Meaning |')
    ..writeln('| --- | --- |');
  for (final column in columns) {
    buffer.writeln('| `${column.name}` | ${column.description} |');
  }
  buffer.writeln();
}
