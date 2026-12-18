// Shared validation and import/legacy safety for the infertile-start bounds.
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/infertile_start_glyph.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the shared days validator accepts the inclusive 0..400 bound', () {
    expect(isValidInfertileStartDays(0), isTrue);
    expect(isValidInfertileStartDays(maxInfertileStartDays), isTrue);
    expect(isValidInfertileStartDays(-1), isFalse);
    expect(isValidInfertileStartDays(maxInfertileStartDays + 1), isFalse);
  });

  test('legacy stored rows with huge days stay readable and their limit '
      'geometry saturates safely', () {
    final entry = InfertileStartEntry(
      effectiveFrom: DateTime.utc(2026, 3, 1),
      days: 9223372036854775807,
    );
    final geometry = resolveInfertileStartLimitGeometry(
      cycleStart: DateTime.utc(2026, 3, 1),
      cycleEnd: DateTime.utc(2026, 3, 10),
      days: entry.days,
      isTrailing: false,
      today: DateTime.utc(2026, 4, 1),
    );
    expect(
      DateOnly.sameDay(geometry.lineEndDay, DateTime.utc(2026, 3, 10)),
      isTrue,
    );
    expect(geometry.clampedToCycleEnd, isTrue);
    expect(geometry.hasVerticalTick, isTrue);
  });

  test('import rejects days above the realistic maximum and accepts the '
      'boundary', () {
    final boundary = tryInfertileStartEntryFromExport({
      'effective_from': '2026-03-01',
      'days': 400,
    });
    expect(boundary, isNotNull);
    expect(boundary!.days, 400);

    for (final days in [401, 1 << 40, 9223372036854775807]) {
      expect(
        tryInfertileStartEntryFromExport({
          'effective_from': '2026-03-01',
          'days': days,
        }),
        isNull,
        reason: 'days $days must be rejected before date arithmetic',
      );
    }
  });
}
