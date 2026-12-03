// The converter's schema contract: which app export document version the
// hosted onboarding emits for a given app-supplied `maxSchema` hint.

import 'package:cycle_app/domain/converter/schema_contract.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('schema contract', () {
    test('the floor is 6 and the ceiling tracks the app writer version', () {
      expect(converterSchemaFloor, 6);
      expect(
        converterSchemaCeiling,
        exportSchemaVersion,
        reason:
            'a writer schema bump must revisit the converter ceiling '
            'instead of silently emitting a shape the contract never tested',
      );
    });

    test('missing or invalid maxSchema hints fall back to the floor', () {
      for (final hint in <String?>[null, '', '   ', 'abc', '6.5', 'v6']) {
        expect(
          resolveEmitSchemaVersion(hint),
          converterSchemaFloor,
          reason: 'hint "$hint" names no usable schema version',
        );
      }
    });

    test('maxSchema below the floor is a typed rejection', () {
      for (final hint in ['5', '0', '-1']) {
        expect(
          () => resolveEmitSchemaVersion(hint),
          throwsA(
            isA<SchemaFloorViolation>()
                .having(
                  (error) => error.maxSchema,
                  'maxSchema',
                  int.parse(hint),
                )
                .having(
                  (error) => error.message,
                  'message',
                  contains('update the app'),
                ),
          ),
          reason: 'hint "$hint" is below the schema floor',
        );
      }
    });

    test('at or above the floor resolves to min(maxSchema, ceiling)', () {
      expect(resolveEmitSchemaVersion('6'), converterSchemaFloor);
      expect(resolveEmitSchemaVersion('7'), converterSchemaCeiling);
      expect(resolveEmitSchemaVersion('999'), converterSchemaCeiling);
      expect(resolveEmitSchemaVersion(' 6 '), converterSchemaFloor);
    });
  });
}
