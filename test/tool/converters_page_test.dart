// The converter page's privacy and page contract as static checks (ADR-0014).
import 'dart:io';
import 'dart:math' show pow;

import 'package:flutter_test/flutter_test.dart';

const _pagePath = 'pages/converters/index.html';
const _stylePath = 'pages/converters/styles.css';
const _csp =
    "default-src 'none'; script-src 'self'; style-src 'self'; "
    "img-src 'self'; connect-src 'none'; object-src 'none'; "
    "base-uri 'none'; form-action 'none'";

const _networkAndStoragePatterns = <String, String>{
  'fetch': r'\bfetch\s*\(',
  'XMLHttpRequest': r'\bXMLHttpRequest\b',
  'WebSocket': r'\bWebSocket\b',
  'localStorage': r'\blocalStorage\b',
  'sessionStorage': r'\bsessionStorage\b',
  'indexedDB': r'\bindexedDB\b',
  'navigator.storage': r'\bnavigator\s*\.\s*storage\b',
  'sendBeacon': r'\bsendBeacon\b',
};

void main() {
  late String html;
  late String css;

  setUpAll(() {
    final page = File(_pagePath);
    final style = File(_stylePath);
    expect(page.existsSync(), isTrue, reason: 'missing $_pagePath');
    expect(style.existsSync(), isTrue, reason: 'missing $_stylePath');
    html = page.readAsStringSync();
    css = style.readAsStringSync();
  });

  group('content security policy', () {
    test('the page declares the strict policy before any script', () {
      final meta = RegExp(
        r'<meta\s+http-equiv="Content-Security-Policy"\s+content="([^"]*)"',
        caseSensitive: false,
      ).firstMatch(html);

      expect(meta, isNotNull, reason: 'no CSP meta tag');
      expect(meta!.group(1), _csp);

      final script = html.indexOf(RegExp(r'<script\b', caseSensitive: false));
      expect(
        meta.start < script,
        isTrue,
        reason: 'the CSP meta tag must precede every script tag',
      );
    });

    test('the page has no inline script or style', () {
      expect(
        RegExp(
          r'<script\b(?![^>]*\bsrc=)[^>]*>',
          caseSensitive: false,
        ).hasMatch(html),
        isFalse,
        reason: 'scripts must load from converter.js',
      );
      expect(RegExp(r'<style\b', caseSensitive: false).hasMatch(html), isFalse);
      expect(
        RegExp(r'\sstyle\s*=', caseSensitive: false).hasMatch(html),
        isFalse,
        reason: 'the CSP style-src does not allow inline style attributes',
      );
      expect(
        RegExp(r'\son[a-z]+\s*=', caseSensitive: false).hasMatch(html),
        isFalse,
        reason: 'event handlers belong in converter.js',
      );
    });

    test('the page loads only local converter.js and styles.css', () {
      final scriptSources = RegExp(
        r'<script\b[^>]*\bsrc="([^"]+)"',
        caseSensitive: false,
      ).allMatches(html).map((match) => match.group(1));
      expect(scriptSources, ['converter.js']);

      final stylesheets = RegExp(
        r'<link\b[^>]*\brel="stylesheet"[^>]*\bhref="([^"]+)"',
        caseSensitive: false,
      ).allMatches(html).map((match) => match.group(1));
      expect(stylesheets, ['styles.css']);
      expect(
        RegExp(r'<link\b', caseSensitive: false).allMatches(html).length,
        1,
        reason: 'the only link is the local stylesheet',
      );

      for (final resource in [
        ...scriptSources,
        ...stylesheets,
        ...RegExp(
          r'<img\b[^>]*\bsrc="([^"]+)"',
          caseSensitive: false,
        ).allMatches(html).map((match) => match.group(1)!),
      ]) {
        expect(resource, isNot(startsWith('//')));
        expect(resource, isNot(startsWith('http:')));
        expect(resource, isNot(startsWith('https:')));
        expect(resource, isNot(contains(':')));
      }

      final anchors = RegExp(
        r'<a\b[^>]*\bhref="([^"]+)"',
        caseSensitive: false,
      ).allMatches(html).map((match) => match.group(1)!);
      for (final href in anchors) {
        final local = !href.contains(':') && !href.startsWith('//');
        final repository = href.startsWith(
          'https://github.com/BenediktBurger/cycle-app',
        );
        expect(local || repository, isTrue, reason: 'unexpected link $href');
      }
    });

    test(
      'the technical disclosure scopes connect-src to script connections',
      () {
        expect(html, contains('connect-src'));
        expect(html, contains('skriptgesteuerte Netzwerkverbindungen'));
        expect(
          html,
          isNot(contains('verbietet jeden Netzwerkzugriff')),
          reason: 'anchor navigation is not a connect-src network request',
        );
      },
    );

    test('the stylesheet has no external imports or resources', () {
      expect(RegExp(r'@import', caseSensitive: false).hasMatch(css), isFalse);
      expect(RegExp(r'url\s*\(', caseSensitive: false).hasMatch(css), isFalse);
      expect(RegExp(r'https?://', caseSensitive: false).hasMatch(css), isFalse);
    });

    test('download text meets WCAG AA contrast in light and dark modes', () {
      final downloadRule = RegExp(r'\.download\s*\{([^}]*)\}')
          .firstMatch(css)
          ?.group(1);
      expect(downloadRule, isNotNull, reason: 'no .download rule');
      expect(
        downloadRule,
        contains('color: var(--on-accent)'),
        reason: 'download text must use the accent-aware foreground',
      );

      final roots = _styleRoots(css);
      expect(roots, hasLength(2), reason: 'light and dark :root blocks');
      for (final root in roots) {
        final accent = root['--accent'];
        final onAccent = root['--on-accent'];
        expect(accent, isNotNull, reason: 'missing --accent');
        expect(onAccent, isNotNull, reason: 'missing --on-accent');
        expect(
          _contrast(accent!, onAccent!),
          greaterThanOrEqualTo(4.5),
          reason: '--on-accent on --accent must meet WCAG AA',
        );
      }
    });
  });

  group('plain-language disclosure', () {
    test('the page names every privacy guarantee', () {
      for (final phrase in [
        'nicht hochgeladen',
        'GitHub Pages',
        'IP-Adresse',
        'selben Website',
        'Browserspeicher',
        'nicht liest',
        'JSON-Export',
        'einzige Sicherung',
      ]) {
        expect(html, contains(phrase));
      }
    });

    test('the page offers both directions, their regions and downloads', () {
      final entrypoint = File('tool/converters/main.dart').readAsStringSync();
      final prefixes = RegExp(r"_Panel\('([^']+)'\)")
          .allMatches(entrypoint)
          .map((match) => match.group(1)!)
          .toSet();
      expect(prefixes, isNotEmpty, reason: 'no panel prefixes found');

      final ids = <String>{
        for (final match in RegExp(
          r"_(?:typedElement<[^>]+>|element)\(\s*'([^']+)'",
        ).allMatches(entrypoint))
          if (!match.group(1)!.contains(r'$')) match.group(1)!,
        for (final prefix in prefixes)
          for (final suffix in RegExp(
            r'\$(?:\{idPrefix\}|idPrefix)-([a-z0-9-]+)',
          ).allMatches(entrypoint).map((match) => match.group(1)!))
            '$prefix-$suffix',
        // The summary regions' accessible names are part of the page contract.
        'onboarding-summary-heading',
        'offboarding-summary-heading',
      };

      expect(ids, isNotEmpty, reason: 'the lookup scan must not be vacuous');
      for (final id in ids) {
        expect(html, contains('id="$id"'), reason: 'missing #$id');
      }
      expect(html, contains('Mehr erfahren'));
    });
  });

  group('converter sources', () {
    test('use no network or browser-storage APIs', () {
      final files = [
        ..._dartFiles('tool/converters'),
        ..._dartFiles('lib/domain/converter'),
      ];
      expect(files, isNotEmpty, reason: 'the scan must not be vacuous');

      final findings = <String>[];
      for (final file in files) {
        final lines = file.readAsLinesSync();
        for (var index = 0; index < lines.length; index++) {
          for (final entry in _networkAndStoragePatterns.entries) {
            if (RegExp(entry.value).hasMatch(lines[index])) {
              findings.add('${file.path}:${index + 1} uses ${entry.key}');
            }
          }
        }
      }
      expect(findings, isEmpty, reason: findings.join('\n'));
    });
  });
}

List<File> _dartFiles(String directory) {
  final dir = Directory(directory);
  if (!dir.existsSync()) return const [];
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();
}

List<Map<String, String>> _styleRoots(String css) {
  return [
    for (final match in RegExp(r':root\s*\{([^}]*)\}').allMatches(css))
      {
        for (final declaration in match.group(1)!.split(';'))
          if (declaration.contains(':'))
            declaration.substring(0, declaration.indexOf(':')).trim():
                declaration.substring(declaration.indexOf(':') + 1).trim(),
      },
  ];
}

double _relativeLuminance(String hex) {
  final value = int.parse(hex.substring(1), radix: 16);
  final channels = [(value >> 16) & 0xff, (value >> 8) & 0xff, value & 0xff];

  double linear(int channel) {
    final scaled = channel / 255;
    return scaled <= 0.04045
        ? scaled / 12.92
        : pow((scaled + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * linear(channels[0]) +
      0.7152 * linear(channels[1]) +
      0.0722 * linear(channels[2]);
}

double _contrast(String first, String second) {
  final firstLuminance = _relativeLuminance(first);
  final secondLuminance = _relativeLuminance(second);
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance > secondLuminance
      ? secondLuminance
      : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
