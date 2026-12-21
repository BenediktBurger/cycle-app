// The guard-rail tools are pure decision logic, so their tests are plain
// fixtures: file text in, edge or status out.
import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_file_sizes.dart' as sizes;
import '../../tool/check_layering.dart' as layers;

void main() {
  group('layering resolution', () {
    test('relative imports resolve against the file', () {
      expect(
        layers.resolveTarget('lib/ui/diary.dart', '../db/mappers.dart'),
        'db',
      );
      expect(
        layers.resolveTarget('lib/domain/models.dart', 'models.dart'),
        'domain',
      );
    });

    test('package imports resolve into their layer', () {
      expect(
        layers.resolveTarget(
          'lib/domain/models.dart',
          'package:cycle_app/db/tables.dart',
        ),
        'db',
      );
      expect(
        layers.resolveTarget(
          'lib/domain/models.dart',
          'package:flutter/widgets.dart',
        ),
        'flutter',
      );
      expect(
        layers.resolveTarget('lib/domain/models.dart', 'dart:ui'),
        'dart:ui',
      );
    });

    test('a top-level lib file is the composition root', () {
      expect(
        layers.resolveTarget('lib/providers.dart', 'domain/models.dart'),
        'domain',
      );
      expect(
        layers.resolveTarget('lib/domain/models.dart', '../providers.dart'),
        'root',
      );
    });

    test('a library under providers/ is the composition root', () {
      expect(
        layers.resolveTarget('lib/domain/x.dart', '../providers/database.dart'),
        'root',
      );
      expect(
        layers.resolveTarget(
          'lib/domain/x.dart',
          'package:cycle_app/providers/settings.dart',
        ),
        'root',
      );
      expect(
        layers.resolveTarget('lib/domain/x.dart', '../providersX/y.dart'),
        'providersX',
      );
    });

    test('external packages are not app edges', () {
      expect(layers.resolveTarget('lib/domain/x.dart', 'dart:async'), isNull);
      expect(
        layers.resolveTarget('lib/domain/x.dart', 'package:drift/drift.dart'),
        isNull,
      );
    });

    test('a package URI normalized past the package root produces no edge', () {
      for (final uri in [
        'package:cycle_app/../db/y.dart',
        'package:cycle_app/',
      ]) {
        expect(
          layers.resolveTarget('lib/domain/x.dart', uri),
          isNull,
          reason: uri,
        );
      }
    });

    test('a package URI with malformed escapes is ignored, not thrown', () {
      for (final uri in [
        'package:%E0%A4%A/x.dart',
        'package:%C3/x.dart',
        'package:%FF/x.dart',
      ]) {
        expect(
          layers.resolveTarget('lib/domain/x.dart', uri),
          isNull,
          reason: uri,
        );
      }
    });

    test('Flutter SDK packages classify as the flutter layer', () {
      for (final uri in [
        'package:flutter/widgets.dart',
        'package:flutter_localizations/flutter_localizations.dart',
        'package:flutter_web_plugins/flutter_web_plugins.dart',
        'package:flutter_test/flutter_test.dart',
        'package:material_ui/material_ui.dart',
        'package:cupertino_ui/cupertino_ui.dart',
      ]) {
        expect(
          layers.resolveTarget('lib/ui/x.dart', uri),
          'flutter',
          reason: uri,
        );
      }
      expect(
        layers.resolveTarget('lib/ui/x.dart', 'package:drift/drift.dart'),
        isNull,
      );
      expect(
        layers.resolveTarget('lib/ui/x.dart', 'package:flutter_bloc/bloc.dart'),
        isNull,
      );
    });
  });

  group('layering edges', () {
    test('every directive form is read with its line', () {
      final edges = layers.edgesIn('lib/ui/x.dart', [
        "import '../domain/a.dart';",
        'export "../db/b.dart";',
        "part 'cycle_chart.dart';",
        "// import '../pdf/ignored.dart';",
      ]);

      expect(edges.map((e) => e.to), ['domain', 'db', 'ui']);
      expect(edges.map((e) => e.line), [1, 2, 3]);
    });

    test('Flutter SDK imports are upward from the pure domain layer', () {
      for (final uri in [
        'package:flutter_localizations/flutter_localizations.dart',
        'package:material_ui/material_ui.dart',
        'package:cupertino_ui/cupertino_ui.dart',
      ]) {
        final edges = layers.edgesIn('lib/domain/x.dart', ["import '$uri';"]);

        expect(
          layers.violationsIn(edges, allowed: {}),
          hasLength(1),
          reason: uri,
        );
      }
    });

    test('conditional import and export URIs are read too', () {
      final edges = layers.edgesIn('lib/ui/x.dart', [
        "import 'local.dart' if (dart.library.io) '../db/io.dart' "
            "if (dart.library.html) '../db/web.dart';",
        "export 'local.dart' if (dart.library.io) '../db/export_io.dart';",
      ]);

      expect(edges.map((e) => e.to), ['ui', 'db', 'db', 'ui', 'db']);
      expect(edges.map((e) => e.line), [1, 1, 1, 2, 2]);
    });

    test('a semicolon inside a URI does not end the directive', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import '../db/a;b.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db']);
      expect(edges.map((e) => e.line), [1]);
    });

    test('an apostrophe inside a double-quoted URI is read', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        'import "../db/user\'s.dart";',
      ]);

      expect(edges.map((e) => e.to), ['db']);
      expect(edges.map((e) => e.line), [1]);
    });

    test('a conditional list over several lines keeps the directive line', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import 'local.dart'",
        "    if (dart.library.io) '../db/io.dart'",
        "    if (dart.library.html) '../db/web.dart';",
      ]);

      expect(edges.map((e) => e.to), ['domain', 'db', 'db']);
      expect(edges.map((e) => e.line), [1, 1, 1]);
    });

    test('percent-encoded relative segments resolve like the compiler', () {
      for (final uri in [
        '../d%62/y.dart',
        '%2E%2E/db/y.dart',
        '..%2Fdb/y.dart',
        '../db%2Fy.dart',
      ]) {
        final edges = layers.edgesIn('lib/domain/x.dart', ["import '$uri';"]);

        expect(edges.map((e) => e.to), ['db'], reason: uri);
        expect(edges.map((e) => e.line), [1], reason: uri);
      }
      final decodedSeparator = layers.edgesIn('lib/domain/x.dart', [
        "import '..%5Cdb%5Cy.dart';",
      ]);
      expect(decodedSeparator.map((e) => e.to), isNot(contains('db')));
      expect(layers.violationsIn(decodedSeparator, allowed: {}), isEmpty);
    });

    test(
      'a triple-quoted URI drops a whitespace-only first line like Dart',
      () {
        for (final source in [
          "import '''\n../db/y.dart''';",
          "import '''\r\n../db/y.dart''';",
          "import r'''\n../db/y.dart''';",
          "import '''../db/y.dart''';",
          "import '''  \n../db/y.dart''';",
          "import '''\t\n../db/y.dart''';",
          "import '''  \r\n../db/y.dart''';",
          "import '''  \r../db/y.dart''';",
          "import '''\r../db/y.dart''';",
          "import r'''   \n../db/y.dart''';",
        ]) {
          final edges = layers.edgesIn('lib/domain/x.dart', [source]);

          expect(edges.map((e) => e.to), ['db'], reason: source);
          expect(edges.map((e) => e.line), [1], reason: source);
        }
      },
    );

    test('a whitespace-only triple-quoted line in a conditional target', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import 'a.dart' if (dart.library.io) '''  \n../db/io.dart''';",
      ]);

      expect(edges.map((e) => e.to), ['domain', 'db']);
      expect(edges.map((e) => e.line), [1, 1]);
    });

    test('a whitespace-only triple-quoted line in an adjacent target', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import '''  \n../db/''' 'y.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db']);
      expect(edges.map((e) => e.line), [1]);
    });

    test('a meaningful first line in a triple-quoted URI is kept', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import '''  ../db/y.dart\n''';",
      ]);

      expect(edges.map((e) => e.to), isNot(contains('db')));
    });

    test('a newline after the directive keyword is allowed', () {
      for (final (source, target) in [
        ("import\n'../db/y.dart';", 'db'),
        ("import\r\n'../db/y.dart';", 'db'),
        ("export\n'../db/y.dart';", 'db'),
        ("part\n'cycle_chart.dart';", 'ui'),
        ("part\nof\n'cycle.dart';", 'ui'),
      ]) {
        final edges = layers.edgesIn('lib/ui/x.dart', [source]);

        expect(edges.map((e) => e.to), [target], reason: source);
        expect(edges.map((e) => e.line), [1], reason: source);
      }
    });

    test('a conditional comparison value is not a URI', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import 'a.dart' if (dart.library.io == 'true') '../db/io.dart' "
            "if (dart.library.html == 'false') '../db/web.dart';",
        "import 'a.dart' if (dart.library.io == '(x)') '../db/paren.dart';",
      ]);

      expect(edges.map((e) => e.to), ['domain', 'db', 'db', 'domain', 'db']);
      expect(edges.map((e) => e.line), [1, 1, 1, 2, 2]);
    });

    test('adjacent URI literals concatenate into one target', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import '../db/' 'y.dart';",
        "import '../db/' r'y.dart';",
        "import '../' 'db/' 'y.dart';",
        "import 'a.dart' if (dart.library.io) '../db/' 'io.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db', 'db', 'db', 'domain', 'db']);
      expect(edges.map((e) => e.line), [1, 2, 3, 4, 4]);
    });

    test('directive text in raw and triple-quoted strings is ignored', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "final a = r'''",
        "import '../db/raw.dart';",
        "part '../db/raw_part.dart';",
        "''';",
        'final b = """',
        "export '../db/triple.dart';",
        '""";',
      ]);

      expect(edges, isEmpty);
    });

    test('a raw string directive URI resolves like a plain one', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import r'../db/raw.dart';",
        "part r'cycle_chart.dart';",
        "part of r'cycle.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db', 'domain', 'domain']);
      expect(edges.map((e) => e.line), [1, 2, 3]);
    });

    test('escapes in a directive URI are decoded', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        r"import '..\u002Fdb\u002Funicode.dart';",
        r"export '..\x2Fdb\x2Fhex.dart';",
        r"import '..\u{2F}db\u{2F}braced.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db', 'db', 'db']);
      expect(edges.map((e) => e.line), [1, 2, 3]);
    });

    test('a raw directive URI keeps escape text literal', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        r"import r'..\u002Fdb\u002Freal.dart';",
      ]);

      expect(edges.map((e) => e.to), ['u002Fdb']);
    });

    test('escaped slashes and dots resolve like the compiler', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        r"import '..\/db\/y.dart';",
        r"import '\../db/y.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db', 'db']);
      expect(edges.map((e) => e.line), [1, 2]);
    });

    test('an unknown escape decodes to the escaped character', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        r"import '..\u002Fdb\q\u002Freal.dart';",
      ]);

      expect(edges.map((e) => e.to), ['dbq']);
    });

    test('a zero escape decodes to the digit zero', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        r"import '..\u002Fdb\0dir\u002Fy.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db0dir']);
    });

    test('a braced escape longer than six hex digits is not decoded', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        r"import '..\u{0000002F}db/y.dart';",
      ]);

      expect(edges.map((e) => e.to), ['u{0000002F}db']);
    });

    test('backslashes separate path segments like the compiler', () {
      final edges = layers.edgesIn('lib/ui/x.dart', [
        r"import r'..\db\y.dart';",
        r"import '..\\db\\y.dart';",
        r"import '..\u005Cdb\u005Cy.dart';",
        r"import r'package:cycle_app\db\y.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db', 'db', 'db', 'db']);
      expect(edges.map((e) => e.line), [1, 2, 3, 4]);
      expect(layers.violationsIn(edges, allowed: {}).map((e) => e.to), [
        'db',
        'db',
        'db',
        'db',
      ]);
    });

    test(
      'a raw string in a conditional configuration keeps the directive line',
      () {
        final edges = layers.edgesIn('lib/domain/x.dart', [
          "import r'local.dart' if (dart.library.io) '../db/io.dart';",
        ]);

        expect(edges.map((e) => e.to), ['domain', 'db']);
        expect(edges.map((e) => e.line), [1, 1]);
      },
    );

    test('a package URI scheme is case-insensitive', () {
      for (final uri in [
        'PACKAGE:cycle_app/db/y.dart',
        'Package:cycle_app/db/y.dart',
      ]) {
        final edges = layers.edgesIn('lib/domain/x.dart', ["import '$uri';"]);

        expect(edges.map((e) => e.to), ['db'], reason: uri);
        expect(edges.map((e) => e.line), [1], reason: uri);
      }
    });

    test('dot segments in a package URI normalize like the compiler', () {
      for (final uri in [
        'package:cycle_app/./db/y.dart',
        'package:cycle_app/sub/../db/y.dart',
        'package:cycle_app/./sub/../db/y.dart',
      ]) {
        final edges = layers.edgesIn('lib/domain/x.dart', ["import '$uri';"]);

        expect(edges.map((e) => e.to), ['db'], reason: uri);
        expect(edges.map((e) => e.line), [1], reason: uri);
      }
    });

    test(
      'a package URI with leading dot segments still resolves inside the app',
      () {
        for (final uri in [
          'package:../cycle_app/db/y.dart',
          'package:./cycle_app/db/y.dart',
          'package:../../cycle_app/db/y.dart',
          'package:cycle_app/../../cycle_app/db/y.dart',
          'package:sub/../../cycle_app/db/y.dart',
        ]) {
          final edges = layers.edgesIn('lib/domain/x.dart', ["import '$uri';"]);

          expect(edges.map((e) => e.to), ['db'], reason: uri);
          expect(edges.map((e) => e.line), [1], reason: uri);
        }
      },
    );

    test('the Flutter package is read from the normalized path', () {
      for (final uri in [
        'package:../flutter/widgets.dart',
        'package:./flutter/widgets.dart',
        'package:cycle_app/../flutter/widgets.dart',
        'package:sub/../../flutter/widgets.dart',
        'package:%66lutter/widgets.dart',
      ]) {
        final edges = layers.edgesIn('lib/domain/x.dart', ["import '$uri';"]);

        expect(edges.map((e) => e.to), ['flutter'], reason: uri);
        expect(edges.map((e) => e.line), [1], reason: uri);
        expect(
          layers.violationsIn(edges, allowed: {}),
          hasLength(1),
          reason: uri,
        );
      }
    });

    test('a package URI that normalizes away from Flutter has no edge', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import 'package:flutter/../other/x.dart';",
      ]);

      expect(edges, isEmpty);
      expect(layers.violationsIn(edges, allowed: {}), isEmpty);
    });

    test('plain Flutter SDK packages still resolve as the flutter layer', () {
      for (final uri in [
        'package:flutter/widgets.dart',
        'package:flutter_localizations/flutter_localizations.dart',
        'package:material_ui/material_ui.dart',
        'package:cupertino_ui/cupertino_ui.dart',
      ]) {
        final edges = layers.edgesIn('lib/domain/x.dart', ["import '$uri';"]);

        expect(edges.map((e) => e.to), ['flutter'], reason: uri);
        expect(
          layers.violationsIn(edges, allowed: {}),
          hasLength(1),
          reason: uri,
        );
      }
    });

    test('a non-app package stays an external import', () {
      for (final uri in [
        'package:drift/drift.dart',
        'package:cycle_app/../drift/drift.dart',
      ]) {
        final edges = layers.edgesIn('lib/domain/x.dart', ["import '$uri';"]);

        expect(edges, isEmpty, reason: uri);
      }
    });

    test(
      'part and part of resolve their URI; a library name makes no edge',
      () {
        final edges = layers.edgesIn('lib/ui/x.dart', [
          "part 'cycle_chart.dart';",
          "part of 'cycle.dart';",
          'part of cycle;',
        ]);

        expect(edges.map((e) => e.to), ['ui', 'ui']);
        expect(edges.map((e) => e.line), [1, 2]);
        expect(layers.violationsIn(edges, allowed: {}), isEmpty);
      },
    );

    test('a field or local named part is not a directive', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        'class C {',
        "  String part = '';",
        '  void f() {',
        "    part = '../db/real.dart';",
        '  }',
        '}',
      ]);

      expect(edges, isEmpty);
      expect(layers.violationsIn(edges, allowed: {}), isEmpty);
    });

    test('locals named import and export are not directives', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        'void f(String import, String export) {',
        "  import = '../db/real.dart';",
        "  export = '../db/real.dart';",
        '}',
      ]);

      expect(edges, isEmpty);
      expect(layers.violationsIn(edges, allowed: {}), isEmpty);
    });

    test('directive-shaped text in comments is ignored', () {
      final edges = layers.edgesIn('lib/ui/x.dart', [
        '/*',
        "import '../db/outer.dart';",
        '/* nested',
        "export '../db/nested.dart';",
        '*/',
        '*/',
        "import '../domain/real.dart';",
      ]);

      expect(edges.map((e) => e.to), ['domain']);
      expect(edges.map((e) => e.line), [7]);
    });

    test('a directive after a closed block comment is read', () {
      final edges = layers.edgesIn('lib/ui/x.dart', [
        "/* note */ import '../db/after.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db']);
      expect(edges.map((e) => e.line), [1]);
    });

    test('a quote inside string interpolation cannot hide a directive', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "@Deprecated('\${'/*'}')",
        "import '../db/real.dart';",
      ]);

      expect(edges.map((e) => e.to), ['db']);
      expect(edges.map((e) => e.line), [2]);
      expect(layers.violationsIn(edges, allowed: {}).map((e) => e.to), ['db']);
    });

    test('an upward edge fails unless allowlisted', () {
      final edges = [
        const layers.Edge('lib/domain/x.dart', 'db', 1),
        const layers.Edge('lib/ui/x.dart', 'db', 2),
        const layers.Edge('lib/ui/x.dart', 'domain', 3),
      ];

      expect(layers.violationsIn(edges, allowed: {}).map((e) => e.line), [
        1,
        2,
      ]);
      expect(
        layers
            .violationsIn(edges, allowed: {'lib/domain/x.dart|db'})
            .map((e) => e.line),
        [2],
      );
    });

    test('the composition root may import any layer', () {
      final edges = [const layers.Edge('lib/providers.dart', 'ui', 1)];
      expect(layers.violationsIn(edges, allowed: {}), isEmpty);
    });

    test('pdf may not import the providers facade or its libraries', () {
      for (final uri in ['../providers.dart', '../providers/database.dart']) {
        final edges = layers.edgesIn('lib/pdf/x.dart', ["import '$uri';"]);

        expect(edges.map((e) => e.to), ['root'], reason: uri);
        expect(
          layers.violationsIn(edges, allowed: {}),
          hasLength(1),
          reason: uri,
        );
      }
    });

    test('ui may import the providers facade and its libraries', () {
      for (final uri in ['../providers.dart', '../providers/database.dart']) {
        final edges = layers.edgesIn('lib/ui/x.dart', ["import '$uri';"]);

        expect(edges.map((e) => e.to), ['root'], reason: uri);
        expect(layers.violationsIn(edges, allowed: {}), isEmpty, reason: uri);
      }
    });

    test('the domain may not import a providers library', () {
      final edges = layers.edgesIn('lib/domain/x.dart', [
        "import '../providers/database.dart';",
      ]);

      expect(edges.map((e) => e.to), ['root']);
      expect(layers.violationsIn(edges, allowed: {}), hasLength(1));
    });

    test('a providers library may import any layer', () {
      final edges = layers.edgesIn('lib/providers/settings.dart', [
        "import '../ui/settings.dart';",
      ]);

      expect(layers.violationsIn(edges, allowed: {}), isEmpty);
    });

    test('an allowlisted edge that disappeared is stale', () {
      final edges = [const layers.Edge('lib/domain/x.dart', 'db', 1)];
      expect(
        layers.staleAllowancesIn(
          edges,
          allowed: {'lib/domain/x.dart|db', 'lib/ui/gone.dart|db'},
        ),
        {'lib/ui/gone.dart|db'},
      );
    });
  });

  group('file size budget', () {
    test('below the warn line is clean', () {
      expect(
        sizes.classifySize('lib/x.dart', 700, allowance: {}),
        sizes.SizeStatus.ok,
      );
    });

    test('between warn and error warns only', () {
      expect(
        sizes.classifySize('lib/x.dart', 900, allowance: {}),
        sizes.SizeStatus.warning,
      );
    });

    test('past the error line fails', () {
      expect(
        sizes.classifySize('lib/x.dart', 1300, allowance: {}),
        sizes.SizeStatus.error,
      );
    });

    test('a grandfathered file may not grow past its allowance', () {
      expect(
        sizes.classifySize(
          'lib/big.dart',
          1500,
          allowance: {'lib/big.dart': 1500},
        ),
        sizes.SizeStatus.ok,
      );
      expect(
        sizes.classifySize(
          'lib/big.dart',
          1501,
          allowance: {'lib/big.dart': 1500},
        ),
        sizes.SizeStatus.error,
      );
    });

    test('an allowance under the warn line is stale', () {
      expect(
        sizes.classifySize(
          'lib/small.dart',
          700,
          allowance: {'lib/small.dart': 1500},
        ),
        sizes.SizeStatus.warning,
      );
    });

    test('an allowance far above the current size is stale', () {
      expect(
        sizes.classifySize(
          'lib/big.dart',
          1300,
          allowance: {'lib/big.dart': 1500},
        ),
        sizes.SizeStatus.warning,
      );
    });
  });
}
