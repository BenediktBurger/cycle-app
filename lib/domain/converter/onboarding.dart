// Onboarding conversion for the hosted converter page: the registry of
// foreign-format mappers (drip today) and the summary the page shows before
// download. Pure domain code; each mapper stays the ONE implementation the
// app's own importer also uses.

import '../drip_import.dart';
import '../export_import.dart';
import '../marks.dart';
import 'schema_contract.dart';

/// Fields the drip mapping cannot carry into the app, shown in the
/// pre-download summary.
const List<String> dripLostFields = [
  'Mucus, cervix and bleeding exclusions are not stored as their own flags: '
      'the mucus/cervix exclusions stay as note tokens, and a bleeding '
      'exclusion is noted or only affects the derived cycle starts.',
  "Mucus texture nuances are lost: drip's combined NFP number becomes the "
      'app sign/quality pair, so for example a slippery feeling becomes S '
      'with egg-white quality.',
];

/// Maps a raw foreign export into the app's export document plus the
/// mapper's row statistics.
typedef ForeignExportMapper = DripCsvImport Function(String raw);

/// One foreign tracker format the converter page can onboard.
final class ForeignConverter {
  const ForeignConverter({
    required this.id,
    required this.label,
    required this.fileExtension,
    required this.lostFields,
    required this.mapper,
  });

  /// Stable format id used by the page (for example a URL or tab value).
  final String id;

  /// Human-readable format name.
  final String label;

  /// The input file extension, without the leading dot.
  final String fileExtension;

  /// What this format's mapping cannot carry; see [dripLostFields].
  final List<String> lostFields;

  /// The shared mapper (the same one the in-app importer uses).
  final ForeignExportMapper mapper;
}

/// The drip CSV converter, backed by [dripCsvToExportJson].
const ForeignConverter dripConverter = ForeignConverter(
  id: 'drip',
  label: 'Drip',
  fileExtension: 'csv',
  lostFields: dripLostFields,
  mapper: dripCsvToExportJson,
);

/// Every foreign format the converter page knows; drip is the only one.
const List<ForeignConverter> foreignConverters = [dripConverter];

/// The result of an onboarding conversion: the ready-to-download document
/// plus the row, mark and loss summary.
final class OnboardingConversion {
  const OnboardingConversion({
    required this.document,
    required this.rowsTotal,
    required this.rowsImported,
    required this.rowsSkippedEmpty,
    required this.rowsInvalid,
    required this.cycleStartMarks,
    required this.ignoreTemperatureMarks,
    required this.lostFields,
  });

  /// The rebuilt current-version app export document.
  final String document;

  /// Data rows under the foreign export's header row.
  final int rowsTotal;

  /// Rows that produced an app entry.
  final int rowsImported;

  /// Blank foreign rows that carried no data.
  final int rowsSkippedEmpty;

  /// Data rows with an unparsable day.
  final int rowsInvalid;

  /// Derived `cycleStart` marks (the drip onset replay).
  final int cycleStartMarks;

  /// Derived `ignoreTemperature` marks (temperature exclusions).
  final int ignoreTemperatureMarks;

  /// Fields this format's mapping cannot carry.
  final List<String> lostFields;
}

/// Converts [raw] with [converter] into a current-version app export
/// document and its summary.
///
/// [maxSchemaHint] is the app-supplied `maxSchema` query value: an old app
/// below the schema floor gets a [SchemaFloorViolation] BEFORE the file is
/// mapped. The mapped document is re-parsed and rebuilt through the shared
/// export codec, then projected onto the sparse row shape the app's v6
/// writer emits. Throws the mapper's own error when [raw] is not a foreign
/// export of [converter]'s format.
OnboardingConversion convertForeignExport(
  ForeignConverter converter,
  String raw, {
  String? maxSchemaHint,
}) {
  // Resolve before touching the file: an old app must see the floor error
  // instead of a parsing error from a file it should never process.
  final emitSchema = resolveEmitSchemaVersion(maxSchemaHint);
  // The writer always emits exportSchemaVersion. With ceiling == writer this
  // cannot fire; if the two ever drift, fail before sending a newer document
  // to an app that declared an older maxSchema.
  if (exportSchemaVersion > emitSchema) {
    throw StateError(
      'converter would emit schema $exportSchemaVersion for an app that '
      'reads at most $emitSchema',
    );
  }

  final mapped = converter.mapper(raw);
  final parsed = parseExportJson(mapped.json);
  final document = buildExportJson(
    ExportBlob(
      entries: [for (final row in parsed.entries) _sparseEntryRow(row)],
      marks: parsed.marks,
      methods: parsed.methods,
      customCategories: parsed.customCategories,
      exportedAt: parsed.exportedAt,
    ),
  );

  return OnboardingConversion(
    document: document,
    rowsTotal: mapped.stats.rowsTotal,
    rowsImported: mapped.stats.rowsImported,
    rowsSkippedEmpty: mapped.stats.rowsSkippedEmpty,
    rowsInvalid: mapped.stats.rowsInvalid,
    cycleStartMarks: _markCount(parsed.marks, CycleMarkTypes.cycleStart),
    ignoreTemperatureMarks: _markCount(
      parsed.marks,
      CycleMarkTypes.ignoreTemperature,
    ),
    lostFields: converter.lostFields,
  );
}

int _markCount(List<Map<String, Object?>> marks, String markType) =>
    marks.where((row) => row['mark_type'] == markType).length;

/// Drops every entry key whose value is that field's neutral value — the
/// sparse v6 shape the app writer emits. Unknown non-neutral keys survive.
Map<String, Object?> _sparseEntryRow(Map<String, Object?> row) => {
  for (final field in row.entries)
    if (!_isNeutralEntryField(field.key, field.value)) field.key: field.value,
};

bool _isNeutralEntryField(String key, Object? value) {
  if (key == 'date') return false;
  if (value == null) return true;
  return switch (key) {
    'bleeding' || 'temp_disturbances' || 'sex_timings' => value == 0,
    'pain_breast' || 'pain_mittelschmerz' => value == false,
    _ => false,
  };
}
