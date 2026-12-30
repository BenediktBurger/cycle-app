// The scheduled F-Droid upstream-drift monitor contract as static text checks.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _workflowPath = '.github/workflows/fdroid-upstream.yml';

String _workflow() {
  final file = File(_workflowPath);
  expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');
  return file.readAsStringSync();
}

/// A top-level YAML block, up to the next top-level key.
String _block(String yaml, String key) {
  final match = RegExp('^$key:', multiLine: true).firstMatch(yaml);
  expect(match, isNotNull, reason: 'no $key: block');
  final rest = yaml.substring(match!.end);
  final next = RegExp(r'^[a-z]', multiLine: true).firstMatch(rest);
  return next == null ? rest : rest.substring(0, next.start);
}

/// The trimmed, uncommented entries of the top-level `permissions:` mapping.
Map<String, String> _permissions(String yaml) {
  final entries = <String, String>{};
  for (final raw in _block(yaml, 'permissions').split('\n')) {
    final line = raw.split('#').first.trim();
    if (line.isEmpty) {
      continue;
    }
    final parts = line.split(':');
    expect(parts, hasLength(2), reason: 'unparseable permission line: $raw');
    entries[parts[0].trim()] = parts[1].trim();
  }
  return entries;
}

/// One `- name:` step's lines, up to the next sibling step.
String _stepBlock(String yaml, String name) {
  final lines = yaml.split('\n');
  final start = lines.indexWhere((line) => line.trim() == '- name: $name');
  expect(start, isNonNegative, reason: 'missing step "$name"');
  final indent = lines[start].indexOf('-');
  final buffer = <String>[];
  for (var i = start + 1; i < lines.length; i++) {
    final line = lines[i];
    if (line.trimLeft().startsWith('- ') && line.indexOf('-') == indent) {
      break;
    }
    buffer.add(line);
  }
  return buffer.join('\n');
}

void main() {
  group('fdroid-upstream.yml', () {
    test('runs weekly on a Monday and on manual dispatch', () {
      final trigger = _block(_workflow(), 'on');

      expect(trigger, contains('schedule:'));
      expect(
        trigger,
        matches(RegExp("cron:\\s*[\"']?\\d+ \\d+ \\* \\* 1[\"']?")),
        reason: 'the schedule must be a weekly Monday cron',
      );
      expect(trigger, contains('workflow_dispatch:'));
    });

    test('requests only contents read and issues write', () {
      expect(_permissions(_workflow()), {
        'contents': 'read',
        'issues': 'write',
      });
    });

    test('serializes runs so issue updates cannot race', () {
      final yaml = _workflow();

      expect(yaml, contains('concurrency:'));
      expect(yaml, contains('group: fdroid-upstream'));
      expect(yaml, contains('cancel-in-progress: false'));
    });

    test('sets up the pinned toolchain and runs the checker', () {
      final yaml = _workflow();

      expect(yaml, contains('actions/checkout@v7'));
      expect(yaml, contains('tool/flutter-version'));
      expect(yaml, contains(r'${{ steps.flutter-pin.outputs.pinned }}'));
      expect(yaml, contains('subosito/flutter-action@v2'));
      expect(yaml, contains('flutter pub get --enforce-lockfile'));
      expect(yaml, contains('dart run tool/check_fdroid_upstream.dart'));
    });

    test('writes drift to the summary, opens or updates a labelled issue, '
        'and fails the job', () {
      final yaml = _workflow();
      final driftGate = "if: \${{ steps.check.outputs.exit_code == '2' }}";
      final issueStep = _stepBlock(yaml, 'Create or update the drift issue');
      final failStep = _stepBlock(yaml, 'Fail on upstream drift');

      expect(
        issueStep,
        contains(driftGate),
        reason: 'the issue update must run only on drift',
      );
      expect(
        failStep,
        contains(driftGate),
        reason: 'the failing step must run only on drift',
      );
      expect(yaml, contains(r'$GITHUB_STEP_SUMMARY'));
      expect(issueStep, contains('ISSUE_LABEL: fdroid-upstream-drift'));
      expect(issueStep, contains('GH_TOKEN:'));
      expect(issueStep, contains(r'gh issue list --label "$ISSUE_LABEL"'));
      expect(issueStep, contains(r'gh issue create --title'));
      expect(issueStep, contains(r'gh issue edit "$existing"'));
      expect(failStep, contains('exit 1'));
    });

    test('carries the checker report unchanged into summary and issue', () {
      const report = r'$RUNNER_TEMP/fdroid-upstream-report.txt';
      final yaml = _workflow();
      final check = _stepBlock(yaml, 'Check upstream F-Droid drift');
      final issueStep = _stepBlock(yaml, 'Create or update the drift issue');

      expect(
        check,
        contains('dart run tool/check_fdroid_upstream.dart > "$report"'),
      );
      expect(check, contains('cat "$report" >>'));
      expect(check, contains(r'$GITHUB_STEP_SUMMARY'));
      expect(issueStep, contains('cat "$report"'));
      expect(
        issueStep.indexOf('cat "$report"'),
        lessThan(issueStep.indexOf('printf')),
        reason: 'the issue body starts with the report before any footer',
      );
    });

    test('closes an open drift issue once upstream is aligned', () {
      final yaml = _workflow();
      final closeStep = _stepBlock(yaml, 'Close the drift issue when aligned');

      expect(
        closeStep,
        contains("if: \${{ steps.check.outputs.exit_code == '0' }}"),
      );
      expect(closeStep, contains('GH_TOKEN:'));
      expect(closeStep, contains('ISSUE_LABEL: fdroid-upstream-drift'));
      expect(
        closeStep,
        contains(r'gh issue list --label "$ISSUE_LABEL" --state open'),
      );
      expect(closeStep, contains(r'if [ -n "$existing" ]'));
      final listIndex = closeStep.indexOf(r'gh issue list');
      final closeIndex = closeStep.indexOf(r'gh issue close "$existing"');
      expect(closeIndex, greaterThan(listIndex));
    });

    test('fails fetch and parse errors visibly without reporting drift', () {
      final check = _stepBlock(_workflow(), 'Check upstream F-Droid drift');

      expect(check, contains('dart run tool/check_fdroid_upstream.dart'));
      expect(check, contains(r'exit "$rc"'));
      final driftBranch = check.indexOf('-eq 2');
      final summaryWrite = check.indexOf(r'$GITHUB_STEP_SUMMARY');
      expect(driftBranch, isNonNegative, reason: 'no drift exit-code branch');
      expect(
        summaryWrite,
        greaterThan(driftBranch),
        reason: 'the summary is written only inside the drift branch',
      );
    });

    test('carries no work-package identifiers', () {
      expect(_workflow(), isNot(contains(RegExp(r'\bWP\d'))));
    });
  });
}
