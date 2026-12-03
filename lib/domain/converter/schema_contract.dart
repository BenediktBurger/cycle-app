// The hosted converter's schema contract: which app export document version
// it may emit. Pure domain code shared by the web entrypoint and its tests.

/// The oldest app export document version the converter emits.
const int converterSchemaFloor = 6;

/// The newest app export document version the converter can emit.
///
/// Pinned rather than derived from the app writer's `exportSchemaVersion`:
/// the schema test fails when that constant moves, so a new document shape
/// is reviewed against the converter before the page emits it.
const int converterSchemaCeiling = 6;

/// Thrown when the app-supplied `maxSchema` hint is below
/// [converterSchemaFloor]: the app is too old to read the converter's output.
final class SchemaFloorViolation implements Exception {
  const SchemaFloorViolation(this.maxSchema);

  /// The schema version the app reported it can read.
  final int maxSchema;

  String get message =>
      'The app can read up to app export schema $maxSchema; '
      'update the app to import this document '
      '(schema floor $converterSchemaFloor).';

  @override
  String toString() => 'SchemaFloorViolation: $message';
}

/// Resolves the app export document version to emit from the app-supplied
/// `maxSchema` query hint.
///
/// A missing or unparsable hint falls back to [converterSchemaFloor]; a
/// parseable value below the floor is a [SchemaFloorViolation]; any other
/// parseable value emits `min(hint, ceiling)`.
int resolveEmitSchemaVersion(String? maxSchemaHint) {
  final parsed = int.tryParse(maxSchemaHint?.trim() ?? '');
  if (parsed == null) return converterSchemaFloor;
  if (parsed < converterSchemaFloor) throw SchemaFloorViolation(parsed);
  return parsed < converterSchemaCeiling ? parsed : converterSchemaCeiling;
}
