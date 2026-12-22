import 'dart:math' as math;

import 'package:cycle_app/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';

const _inerBlueHex = Color(0xFF2F529F);
const _inerRedHex = Color(0xFFBF0D0D);

double _contrast(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final brighter = math.max(firstLuminance, secondLuminance);
  final darker = math.min(firstLuminance, secondLuminance);
  return (brighter + 0.05) / (darker + 0.05);
}

void main() {
  test('brand tokens name the exact INER logo hexes', () {
    expect(inerBrandBlue, _inerBlueHex);
    expect(inerBrandRed, _inerRedHex);
  });

  group('light theme', () {
    final theme = buildAppTheme(Brightness.light);
    final scheme = theme.colorScheme;

    test('exposes the exact INER brand colors as primary and secondary', () {
      expect(scheme.primary, _inerBlueHex);
      expect(scheme.secondary, _inerRedHex);
    });

    test('pairs onPrimary and onSecondary with AA contrast', () {
      expect(
        _contrast(scheme.onPrimary, scheme.primary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(scheme.onSecondary, scheme.secondary),
        greaterThanOrEqualTo(4.5),
      );
    });

    test(
      'exposes the INER red as error with white onError and AA contrast',
      () {
        expect(scheme.error, _inerRedHex);
        expect(scheme.onError, Colors.white);
        expect(
          _contrast(scheme.onError, scheme.error),
          greaterThanOrEqualTo(4.5),
        );
      },
    );

    test('keeps the slim app bar and above-preferred tooltips', () {
      expect(theme.appBarTheme.toolbarHeight, 48);
      expect(theme.tooltipTheme.preferBelow, isFalse);
    });
  });

  group('dark theme', () {
    final scheme = buildAppTheme(Brightness.dark).colorScheme;

    test('derives lighter primary and secondary from the brand colors', () {
      expect(
        scheme.primary.computeLuminance(),
        greaterThan(inerBrandBlue.computeLuminance()),
      );
      expect(
        scheme.secondary.computeLuminance(),
        greaterThan(inerBrandRed.computeLuminance()),
      );
    });

    test(
      'reuses the lighter secondary tone for error with matching onError',
      () {
        expect(scheme.error, scheme.secondary);
        expect(scheme.onError, scheme.onSecondary);
      },
    );

    test('keeps primary, secondary and error legible on dark surfaces and '
        'with their on colors', () {
      for (final role in [
        ('primary', scheme.primary, scheme.onPrimary),
        ('secondary', scheme.secondary, scheme.onSecondary),
        ('error', scheme.error, scheme.onError),
      ]) {
        final (name, color, onColor) = role;
        for (final surface in [scheme.surface, scheme.surfaceContainer]) {
          expect(
            _contrast(color, surface),
            greaterThanOrEqualTo(3),
            reason: '$name must stand out against dark surfaces',
          );
        }
        expect(
          _contrast(onColor, color),
          greaterThanOrEqualTo(4.5),
          reason: 'on-$name must meet AA contrast against $name',
        );
      }
    });
  });

  testWidgets('CycleApp builds MaterialApp themes through the shared builder', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(appScope());
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme, buildAppTheme(Brightness.light));
    expect(app.darkTheme, buildAppTheme(Brightness.dark));
  });
}
