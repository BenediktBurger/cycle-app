// The converter page's privacy contract as static checks: the browser suite
// cannot run the page, so the absence of network, storage, and third-party
// resources is pinned in the source instead (ADR-0014).
import 'dart:io';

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
      final prefixes = RegExp(
        r"_Panel\('([^']+)'\)",
      ).allMatches(entrypoint).map((match) => match.group(1)!).toSet();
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
