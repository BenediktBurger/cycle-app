// The GitHub Pages deployment contract as static text checks: the workflows
// are shell scripts GitHub runs, so their invariants (shared concurrency,
// prefix-scoped writes, pin parsing, explicit auth) are pinned here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _workflowDirectory = '.github/workflows';

const _converterSourcePaths = [
  'lib/domain/**',
  'tool/converters/**',
  'tool/build_converters.dart',
  'pages/converters/**',
  'pubspec.yaml',
  'pubspec.lock',
  '.github/workflows/pages-converters.yml',
];

String _workflow(String name) {
  final file = File('$_workflowDirectory/$name');
  expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');
  return file.readAsStringSync();
}

/// The trimmed `git add` commands of a workflow, in file order.
List<String> _gitAdds(String yaml) => [
  for (final line in yaml.split('\n'))
    if (line.trimLeft().startsWith('git add ')) line.trim(),
];

/// The `on:` trigger block, up to the next top-level key.
String _triggerBlock(String yaml) {
  final start = yaml.indexOf(RegExp(r'^on:', multiLine: true));
  expect(start, isNonNegative, reason: 'no on: trigger block');
  final rest = yaml.substring(start + 3);
  final next = RegExp(r'^[a-z]', multiLine: true).firstMatch(rest);
  return next == null ? rest : rest.substring(0, next.start);
}

void _expectBefore(String yaml, String earlier, String later) {
  final earlierIndex = yaml.indexOf(earlier);
  final laterIndex = yaml.indexOf(later);
  expect(earlierIndex, isNonNegative, reason: 'missing "$earlier"');
  expect(laterIndex, isNonNegative, reason: 'missing "$later"');
  expect(
    earlierIndex,
    lessThan(laterIndex),
    reason: '"$earlier" must precede "$later"',
  );
}

/// The whole-tree wipe is allowed only in the absent-gh-pages bootstrap, so a
/// normal deploy cannot remove subtrees it does not own.
void _expectWipeOnlyInBootstrap(String yaml) {
  final orphan = yaml.indexOf('git checkout -q --orphan');
  final wipe = yaml.indexOf('git rm -rqf .');
  expect(orphan, isNonNegative, reason: 'no orphan bootstrap arm');
  expect(
    wipe,
    greaterThan(orphan),
    reason: 'the fetched tree must only be wiped in the orphan bootstrap',
  );
  expect(
    yaml.indexOf('git rm -rqf .', wipe + 1),
    -1,
    reason: 'the workflow has more than one whole-tree wipe',
  );
}

void main() {
  group('pages-converters.yml', () {
    test('deploys main converter-source changes on dispatch under the shared '
        'pages-deploy group', () {
      final yaml = _workflow('pages-converters.yml');
      final trigger = _triggerBlock(yaml);

      expect(trigger, contains('workflow_dispatch:'));
      expect(trigger, contains('branches: [main]'));
      for (final path in _converterSourcePaths) {
        expect(trigger, contains('- $path'), reason: 'unwatched source $path');
      }

      expect(yaml, contains('group: pages-deploy'));
      expect(
        yaml,
        contains('cancel-in-progress: false'),
        reason: 'a deploy must never cancel a gh-pages write mid-run',
      );
    });

    test(
      'builds with the pinned Flutter version and the converter entry point',
      () {
        final yaml = _workflow('pages-converters.yml');

        expect(yaml, contains('tool/flutter-version'));
        expect(yaml, contains(r'${{ steps.flutter-pin.outputs.pinned }}'));
        expect(yaml, contains('flutter pub get'));
        expect(yaml, contains('dart run tool/build_converters.dart'));
        expect(
          yaml,
          contains(r"hashFiles('pubspec.lock')"),
          reason: 'a lockfile change must invalidate the restored pub cache',
        );
      },
    );

    test('publishes only converters/, bootstrapping the root only when '
        'gh-pages is absent', () {
      final yaml = _workflow('pages-converters.yml');

      expect(_gitAdds(yaml), [
        'git add -A -- converters',
        'git add -A -- index.html .nojekyll',
      ], reason: 'the deploy must never stage app/, branches/, or other roots');
      expect(yaml, contains('rm -rf converters'));
      for (final asset in ['index.html', 'styles.css', 'converter.js']) {
        expect(
          yaml,
          contains('cp build/converters/$asset converters/'),
          reason: 'the deploy must stage the page asset $asset',
        );
      }
      expect(
        yaml,
        isNot(contains('cp -a build/converters/. converters/')),
        reason: 'staging the whole build directory publishes converter.js.deps',
      );
      expect(
        yaml,
        isNot(contains('cp build/converters/converter.js.deps')),
        reason: 'the compile dependency manifest is not a page asset',
      );
      _expectWipeOnlyInBootstrap(yaml);
      final landing = yaml.indexOf(r'cp "$RUNNER_TEMP/landing/index.html"');
      expect(
        landing,
        greaterThan(yaml.indexOf(r'if [ -n "${bootstrap:-}" ]')),
        reason: 'the landing page belongs to the bootstrap arm only',
      );
    });

    test(
      'fetches and pushes gh-pages with explicit auth and no stored token',
      () {
        final yaml = _workflow('pages-converters.yml');

        expect(yaml, contains('persist-credentials: false'));
        expect(yaml, contains('http.https://github.com/.extraheader'));
        expect(
          yaml,
          contains('git ls-remote --exit-code origin refs/heads/gh-pages'),
        );
        expect(yaml, contains('git checkout -q -f --detach FETCH_HEAD'));
        expect(
          yaml,
          contains(r'auth_git push -q origin HEAD:refs/heads/gh-pages'),
          reason: 'a normal deploy fast-forwards instead of force-pushing',
        );
      },
    );
  });

  group('pages.yml', () {
    test('carries converters/ through a release deploy like branches/', () {
      final yaml = _workflow('pages.yml');

      _expectBefore(
        yaml,
        r'cp -a converters "$RUNNER_TEMP/converters"',
        'git rm -rqf .',
      );
      _expectBefore(
        yaml,
        r'cp -a build/web/. app/',
        r'cp -a "$RUNNER_TEMP/converters" converters',
      );
      _expectBefore(
        yaml,
        r'cp -a "$RUNNER_TEMP/converters" converters',
        r'paths="$paths converters"',
      );
      expect(
        yaml,
        contains(r'if [ -d "$RUNNER_TEMP/converters" ]; then'),
        reason: 'the restore stages the subtree only when it was carried out',
      );
      expect(
        yaml,
        contains(r'cp -a branches "$RUNNER_TEMP/branches"'),
        reason: 'the existing branch subtree still survives the release wipe',
      );
    });
  });

  group('ci.yml', () {
    test('compiles the converter entry point after analysis', () {
      final yaml = _workflow('ci.yml');

      _expectBefore(
        yaml,
        'name: Analyze',
        'dart run tool/build_converters.dart',
      );
      expect(
        yaml.indexOf('dart run tool/build_converters.dart'),
        lessThan(yaml.indexOf('name: Build web')),
        reason: 'the web entry point must compile before the app build',
      );
    });
  });

  group('pages-branches.yml', () {
    test('a normal branch deploy stages only its slug, leaving converters/ on '
        'the fetched tree', () {
      final yaml = _workflow('pages-branches.yml');

      expect(yaml, contains(r'git add -A -- "branches/$SLUG"'));
      _expectWipeOnlyInBootstrap(yaml);
    });
  });
}
