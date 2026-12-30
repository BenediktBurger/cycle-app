// Hermetic fixtures for the F-Droid upstream-drift checker: GitLab API
// responses, recipe extraction, pin comparison and CLI exit-code mapping run
// through an injected fetcher; no test touches the network.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_fdroid_upstream.dart';
import '../../tool/fdroid_upstream.dart';
import 'fdroid_upstream_fixtures.dart';

Future<DriftReport> driftReport(FixtureFetcher fetcher) async {
  final pin = UpstreamPin.parse(pinJson());
  final upstream = await fetchUpstream(fetcher);
  return compareToPin(pin, upstream);
}

void main() {
  group('parsing GitLab responses', () {
    test('extracts the latest commit SHA from a commits response', () {
      expect(
        parseLastCommitSha(commitsResponseJson(fixtureFdroiddataCommit)),
        fixtureFdroiddataCommit,
      );
    });

    test('rejects malformed commit responses', () {
      for (final body in [
        'not json',
        '{}',
        '[]',
        '[{"short_id":"abc"}]',
        '[{"id":"not-a-sha"}]',
      ]) {
        expect(
          () => parseLastCommitSha(body),
          throwsFormatException,
          reason: body,
        );
      }
    });

    test('extracts buildserver file paths from a tree response', () {
      expect(
        parseBuildserverFiles(treeResponseJson(fixtureBuildserverFiles)),
        fixtureBuildserverFiles,
      );
    });

    test('rejects malformed tree responses', () {
      for (final body in [
        'not json',
        '{}',
        '[{"name":"Dockerfile"}]',
        '[{"path":1}]',
      ]) {
        expect(
          () => parseBuildserverFiles(body),
          throwsFormatException,
          reason: body,
        );
      }
    });
  });

  group('extracting recipe facts', () {
    test('reads every pinned fact from the metadata YAML', () {
      final facts = extractRecipeFacts(metadataYaml());

      expect(facts.autoUpdateMode, fixtureAutoUpdateMode);
      expect(facts.updateCheckMode, fixtureUpdateCheckMode);
      expect(facts.allowedApkSigningKeys, fixtureSigningKey);
      expect(facts.checkoutPath, fixtureCheckoutPath);
      expect(facts.builds, hasLength(3));
      expect(facts.builds.first.versionName, buildArmeabi.versionName);
      expect(facts.builds.first.versionCode, buildArmeabi.versionCode);
      expect(facts.builds.first.output, buildArmeabi.output);
      expect(facts.builds.first.binary, buildArmeabi.binary);
      expect(facts.builds.last.binary, buildX86.binary);
    });

    test('rejects metadata without any recipe facts', () {
      expect(
        () => extractRecipeFacts('Categories:\n  - Health Manager\n'),
        throwsFormatException,
      );
    });

    test('rejects a malformed build entry', () {
      final yaml = metadataYaml().replaceFirst('    versionCode: 101\n', '');
      expect(() => extractRecipeFacts(yaml), throwsFormatException);
    });
  });

  group('pin document parsing', () {
    test('round-trips the pinned SHAs, files and recipe facts', () {
      final pin = UpstreamPin.parse(pinJson());

      expect(pin.fdroidserverCommit, fixtureFdroidserverCommit);
      expect(pin.fdroidserverFiles, fixtureBuildserverFiles);
      expect(pin.fdroiddataCommit, fixtureFdroiddataCommit);
      expect(pin.recipe.autoUpdateMode, fixtureAutoUpdateMode);
      expect(pin.recipe.updateCheckMode, fixtureUpdateCheckMode);
      expect(pin.recipe.allowedApkSigningKeys, fixtureSigningKey);
      expect(pin.recipe.checkoutPath, fixtureCheckoutPath);
      expect(pin.recipe.builds, hasLength(3));

      final json = pin.toJson();
      expect(UpstreamPin.parse(jsonEncode(json)).toJson(), json);
    });

    test('rejects malformed pin documents', () {
      for (final body in [
        'not json',
        '[]',
        '{}',
        '{"fdroidserver":{}}',
        '{"fdroidserver":{"commit":"x","files":[]},'
            '"fdroiddata":{"commit":"x"},"recipe":{}}',
        '{"fdroidserver":{"commit":"x","files":"not-a-list"},'
            '"fdroiddata":{"commit":"x"},"recipe":{}}',
      ]) {
        expect(
          () => UpstreamPin.parse(body),
          throwsFormatException,
          reason: body,
        );
      }
    });
  });

  group('fetching upstream state', () {
    test('fetches all four GitLab endpoints and combines them', () async {
      final fetcher = FixtureFetcher();
      final snapshot = await fetchUpstream(fetcher);

      expect(snapshot.fdroidserverCommit, fixtureFdroidserverCommit);
      expect(snapshot.fdroidserverFiles, fixtureBuildserverFiles);
      expect(snapshot.fdroiddataCommit, fixtureFdroiddataCommit);
      expect(snapshot.recipe.autoUpdateMode, fixtureAutoUpdateMode);
      expect(fetcher.requested, hasLength(4));
      expect(
        fetcher.requested,
        containsAll([
          fdroidserverCommitsUri(),
          fdroiddataCommitsUri(),
          fdroiddataMetadataUriAt(fixtureFdroiddataCommit),
        ]),
      );
      expect(
        fetcher.requested.any(
          (uri) =>
              uri.path.endsWith('/repository/tree') &&
              uri.queryParameters['ref'] == fixtureFdroidserverCommit,
        ),
        isTrue,
      );
    });

    test('propagates fetch failures', () async {
      final fetcher = FixtureFetcher(
        failing: {fdroiddataMetadataUriAt(fixtureFdroiddataCommit)},
      );
      await expectLater(
        fetchUpstream(fetcher),
        throwsA(isA<UpstreamFetchException>()),
      );
    });

    test('reports malformed upstream metadata as a parse failure', () async {
      final fetcher = FixtureFetcher(
        metadata: 'Categories:\n  - Health Manager\n',
      );
      await expectLater(fetchUpstream(fetcher), throwsFormatException);
    });
  });

  group('drift comparison', () {
    test('aligned upstream produces no findings', () async {
      final report = await driftReport(FixtureFetcher());

      expect(report.hasDrift, isFalse);
      expect(report.findings, isEmpty);
    });

    test('a changed fdroidserver buildserver commit is reported', () async {
      final report = await driftReport(
        FixtureFetcher(fdroidserverCommit: fixtureOtherCommit),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('fdroidserver'),
          contains(fixtureFdroidserverCommit),
          contains(fixtureOtherCommit),
        ),
      );
    });

    test('a changed fdroiddata metadata commit is reported', () async {
      final report = await driftReport(
        FixtureFetcher(fdroiddataCommit: fixtureOtherCommit),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('fdroiddata metadata commit'),
          contains(fixtureFdroiddataCommit),
          contains(fixtureOtherCommit),
        ),
      );
    });

    test('a changed AutoUpdateMode is reported with both values', () async {
      final report = await driftReport(
        FixtureFetcher(metadata: metadataYaml(autoUpdateMode: 'None')),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('AutoUpdateMode'),
          contains('Version'),
          contains('None'),
        ),
      );
    });

    test('a changed UpdateCheckMode is reported with both values', () async {
      final report = await driftReport(
        FixtureFetcher(metadata: metadataYaml(updateCheckMode: 'Tags')),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('UpdateCheckMode'),
          contains(fixtureUpdateCheckMode),
          contains('Tags'),
        ),
      );
    });

    test('changed AllowedAPKSigningKeys are reported', () async {
      const changedKey =
          'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
      final report = await driftReport(
        FixtureFetcher(
          metadata: metadataYaml(allowedApkSigningKeys: changedKey),
        ),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('AllowedAPKSigningKeys'),
          contains(fixtureSigningKey),
          contains(changedKey),
        ),
      );
    });

    test('a changed checkout path is reported', () async {
      const changedPath = '/home/runner/work/other/cycle-app';
      final report = await driftReport(
        FixtureFetcher(metadata: metadataYaml(checkoutPath: changedPath)),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('checkout path'),
          contains(fixtureCheckoutPath),
          contains(changedPath),
        ),
      );
    });

    test('a changed build output path is reported', () async {
      final changed = modifiedBuild(
        buildArmeabi,
        output: 'build/app/outputs/flutter-apk/app-other-release.apk',
      );
      final report = await driftReport(
        FixtureFetcher(
          metadata: metadataYaml(builds: [changed, buildArm64, buildX86]),
        ),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('versionCode 101'),
          contains('output'),
          contains(buildArmeabi.output),
          contains(changed.output),
        ),
      );
    });

    test('a changed build binary URL is reported', () async {
      final changed = modifiedBuild(
        buildArm64,
        binary: 'https://example.invalid/cycle-app-%v-arm64-v8a.apk',
      );
      final report = await driftReport(
        FixtureFetcher(
          metadata: metadataYaml(builds: [buildArmeabi, changed, buildX86]),
        ),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('versionCode 102'),
          contains('binary'),
          contains(buildArm64.binary),
          contains(changed.binary),
        ),
      );
    });

    test('a changed build versionName is reported', () async {
      final changed = modifiedBuild(buildX86, versionName: '0.6.0');
      final report = await driftReport(
        FixtureFetcher(
          metadata: metadataYaml(builds: [buildArmeabi, buildArm64, changed]),
        ),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(
          contains('versionCode 103'),
          contains('versionName'),
          contains('0.5.0'),
          contains('0.6.0'),
        ),
      );
    });

    test('a changed build versionCode is reported as one removed and one '
        'added build', () async {
      final changed = modifiedBuild(buildX86, versionCode: 104);
      final report = await driftReport(
        FixtureFetcher(
          metadata: metadataYaml(builds: [buildArmeabi, buildArm64, changed]),
        ),
      );

      expect(report.findings, hasLength(2));
      expect(
        report.findings[0],
        allOf(contains('versionCode 103'), contains('removed')),
      );
      expect(
        report.findings[1],
        allOf(contains('versionCode 104'), contains('added')),
      );
    });

    test('an added upstream build is reported', () async {
      final added = BuildFixture(
        versionName: '0.6.0',
        versionCode: 111,
        output: 'build/app/outputs/flutter-apk/app-arm64-v8a-release.apk',
        binary:
            'https://github.com/BenediktBurger/cycle-app/releases/download/'
            'v%v/cycle-app-%v-arm64-v8a.apk',
      );
      final report = await driftReport(
        FixtureFetcher(
          metadata: metadataYaml(builds: [...defaultBuilds, added]),
        ),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(contains('versionCode 111'), contains('added')),
      );
    });

    test('a removed upstream build is reported', () async {
      final report = await driftReport(
        FixtureFetcher(
          metadata: metadataYaml(builds: [buildArmeabi, buildArm64]),
        ),
      );

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(contains('versionCode 103'), contains('removed')),
      );
    });

    test('a missing buildserver file is reported', () async {
      final files = fixtureBuildserverFiles
          .where((path) => path != 'buildserver/Dockerfile')
          .toList();
      final report = await driftReport(FixtureFetcher(buildserverFiles: files));

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(contains('removed'), contains('buildserver/Dockerfile')),
      );
    });

    test('a new buildserver file is reported', () async {
      final files = [
        ...fixtureBuildserverFiles,
        'buildserver/provision-new-tool',
      ];
      final report = await driftReport(FixtureFetcher(buildserverFiles: files));

      expect(report.findings, hasLength(1));
      expect(
        report.findings.single,
        allOf(contains('added'), contains('buildserver/provision-new-tool')),
      );
    });

    test('buildserver file order does not count as drift', () async {
      final report = await driftReport(
        FixtureFetcher(
          buildserverFiles: fixtureBuildserverFiles.reversed.toList(),
        ),
      );

      expect(report.findings, isEmpty);
    });

    test(
      'report rendering lists every finding under a drift heading',
      () async {
        final report = await driftReport(
          FixtureFetcher(
            fdroiddataCommit: fixtureOtherCommit,
            metadata: metadataYaml(autoUpdateMode: 'None'),
          ),
        );

        final text = renderDriftReport(report);
        expect(text, contains('drift detected'));
        expect(text, contains('fdroiddata metadata commit'));
        expect(text, contains('AutoUpdateMode'));
      },
    );
  });

  group('checker CLI', () {
    test('aligned upstream exits 0 with an aligned report', () async {
      final out = StringBuffer();
      final err = StringBuffer();

      final code = await runCheck(
        fetcher: FixtureFetcher(),
        pinJson: pinJson(),
        out: out,
        err: err,
      );

      expect(code, 0);
      expect(out.toString(), contains('aligned'));
      expect(out.toString(), contains(fixtureFdroiddataCommit));
      expect(out.toString(), contains(fixtureFdroidserverCommit));
      expect(err.toString(), isEmpty);
    });

    test('drift exits 2 with a factual report', () async {
      final out = StringBuffer();
      final err = StringBuffer();

      final code = await runCheck(
        fetcher: FixtureFetcher(metadata: metadataYaml(autoUpdateMode: 'None')),
        pinJson: pinJson(),
        out: out,
        err: err,
      );

      expect(code, 2);
      expect(out.toString(), contains('drift detected'));
      expect(out.toString(), contains('AutoUpdateMode'));
      expect(out.toString(), contains('Version'));
      expect(out.toString(), contains('None'));
      expect(err.toString(), isEmpty);
    });

    test('a fetch error exits 1 without printing a drift report', () async {
      final out = StringBuffer();
      final err = StringBuffer();

      final code = await runCheck(
        fetcher: FixtureFetcher(
          failing: {fdroiddataMetadataUriAt(fixtureFdroiddataCommit)},
        ),
        pinJson: pinJson(),
        out: out,
        err: err,
      );

      expect(code, 1);
      expect(err.toString(), contains('error'));
      expect(err.toString(), contains('simulated fetch failure'));
      expect(out.toString(), isEmpty);
    });

    test('a malformed upstream response exits 1', () async {
      final out = StringBuffer();
      final err = StringBuffer();

      final code = await runCheck(
        fetcher: FixtureFetcher(
          overrides: {fdroiddataCommitsUri(): 'not json'},
        ),
        pinJson: pinJson(),
        out: out,
        err: err,
      );

      expect(code, 1);
      expect(err.toString(), contains('error'));
      expect(out.toString(), isEmpty);
    });

    test('a malformed pin exits 1 before fetching anything', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final fetcher = FixtureFetcher();

      final code = await runCheck(
        fetcher: fetcher,
        pinJson: '{}',
        out: out,
        err: err,
      );

      expect(code, 1);
      expect(err.toString(), contains('error'));
      expect(out.toString(), isEmpty);
      expect(fetcher.requested, isEmpty);
    });
  });

  group('report links and refresh command', () {
    test('link builders produce expected GitLab URLs', () {
      expect(
        fdroiddataMetadataBlobUrl(ref: 'abc123', line: 7),
        'https://gitlab.com/fdroid/fdroiddata/-/blob/abc123/'
        'metadata/io.github.benediktburger.cycleapp.yml#L7',
      );
      expect(
        fdroidserverBlobUrl('buildserver/Dockerfile', ref: 'abc123', line: 3),
        'https://gitlab.com/fdroid/fdroidserver/-/blob/abc123/'
        'buildserver/Dockerfile#L3',
      );
      expect(
        gitlabCommitUrl(fdroiddataProject, 'abc123'),
        'https://gitlab.com/fdroid/fdroiddata/-/commit/abc123',
      );
      expect(
        gitlabCompareUrl(fdroidserverProject, 'old', 'new'),
        'https://gitlab.com/fdroid/fdroidserver/-/compare/old...new',
      );
      expect(
        fdroidserverRawFileUri('buildserver/Dockerfile', 'abc123').toString(),
        'https://gitlab.com/api/v4/projects/fdroid%2Ffdroidserver/'
        'repository/files/buildserver%2FDockerfile/raw?ref=abc123',
      );
    });

    test(
      'rendered drift reports carry clickable links and local pointers',
      () async {
        const otherKey =
            'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
        final report = await reportWithWatched(
          repo: {'tool/release_fingerprint.txt': '\n$otherKey\n'},
        );
        final text = renderDriftReport(report);

        expect(text, contains('drift detected'));
        expect(text, contains('](https://gitlab.com/'));
        expect(
          text,
          contains(
            'https://gitlab.com/fdroid/fdroiddata/-/blob/'
            '$fixtureFdroiddataCommit/metadata/'
            'io.github.benediktburger.cycleapp.yml#L',
          ),
        );
        expect(text, contains('`tool/release_fingerprint.txt:'));
        expect(text, endsWith('$refreshCommand\n'));
      },
    );

    test(
      'aligned reports include review notes, links and refresh command',
      () async {
        final report = await reportWithWatched();
        final text = renderAlignedReport(
          UpstreamPin.parse(pinJson()),
          report: report,
        );

        expect(text, contains('aligned'));
        expect(
          text,
          contains('https://gitlab.com/fdroid/fdroidserver/-/blob/'),
        );
        expect(text, endsWith('$refreshCommand\n'));
      },
    );
  });

  group('refresh pin CLI', () {
    test('aligned refresh writes the pin and reports no changes', () async {
      final result = await runCli(fetcher: FixtureFetcher(), refreshPin: true);

      expect(result.code, 0);
      expect(result.err, isEmpty);
      expect(result.written, isNotNull);
      expect(
        UpstreamPin.parse(result.written!).toJson(),
        UpstreamPin.parse(pinJson()).toJson(),
      );
      expect(result.out, contains('refreshed'));
      expect(result.out, contains('no changes'));
    });

    test('reviewable upstream drift is written and reported', () async {
      const path = 'buildserver/Dockerfile';
      final result = await runCli(
        fetcher: FixtureFetcher(
          fdroidserverCommit: fixtureOtherCommit,
          fdroiddataCommit: fixtureOtherCommit,
          metadata: metadataYaml(autoUpdateMode: 'None'),
          overrides: {
            fdroidserverRawFileUri(path, fixtureOtherCommit):
                '$fixtureDockerfile# reviewed comment\n',
          },
        ),
        refreshPin: true,
      );

      expect(result.code, 0);
      expect(result.err, isEmpty);
      expect(result.written, isNotNull);
      final refreshed = UpstreamPin.parse(result.written!);
      expect(refreshed.fdroidserverCommit, fixtureOtherCommit);
      expect(refreshed.fdroiddataCommit, fixtureOtherCommit);
      expect(refreshed.recipe.autoUpdateMode, 'None');
      expect(result.out, contains('refreshed'));
      expect(result.out, contains(fixtureOtherCommit));
      expect(result.out, contains('AutoUpdateMode'));
      expect(result.out, contains('None'));
    });

    test(
      'mechanical mismatches refuse the refresh and leave the pin untouched',
      () async {
        const otherKey =
            'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
        final cases = <String, FixtureFetcher>{
          'signing key': FixtureFetcher(
            metadata: metadataYaml(allowedApkSigningKeys: otherKey),
          ),
          'checkout path': FixtureFetcher(
            metadata: metadataYaml(
              checkoutPath: '/home/runner/work/other/cycle-app',
            ),
          ),
          'upstream JDK': FixtureFetcher(
            overrides: {
              fdroidserverRawFileUri(
                'buildserver/provision-apt-get-install',
                fixtureFdroidserverCommit,
              ): fixtureProvisionAptGetInstall.replaceFirst(
                'default-jdk-headless',
                'openjdk-17-jdk-headless',
              ),
            },
          ),
        };

        for (final entry in cases.entries) {
          final result = await runCli(fetcher: entry.value, refreshPin: true);
          expect(result.code, 2, reason: entry.key);
          expect(result.written, isNull, reason: entry.key);
          expect(result.out, contains('drift detected'), reason: entry.key);
          expect(
            result.out,
            contains('Refusing to refresh'),
            reason: entry.key,
          );
        }
      },
    );

    test('missing pinned recipe facts refuse the refresh and leave the pin '
        'untouched', () async {
      final cases = <String, String>{
        'AutoUpdateMode': withoutLine(metadataYaml(), 'AutoUpdateMode:'),
        'UpdateCheckMode': withoutLine(metadataYaml(), 'UpdateCheckMode:'),
      };

      for (final entry in cases.entries) {
        final result = await runCli(
          fetcher: FixtureFetcher(metadata: entry.value),
          refreshPin: true,
        );
        expect(result.code, 2, reason: entry.key);
        expect(result.written, isNull, reason: entry.key);
        expect(result.out, contains('drift detected'), reason: entry.key);
        expect(result.out, contains('Refusing to refresh'), reason: entry.key);
        expect(result.out, contains(entry.key), reason: entry.key);
        expect(result.err, isEmpty, reason: entry.key);
      }
    });

    test(
      'fetch errors refuse the refresh and leave the pin untouched',
      () async {
        final result = await runCli(
          fetcher: FixtureFetcher(
            failing: {fdroiddataMetadataUriAt(fixtureFdroiddataCommit)},
          ),
          refreshPin: true,
        );

        expect(result.code, 1);
        expect(result.written, isNull);
        expect(result.err, contains('simulated fetch failure'));
      },
    );

    test(
      'repo parse errors refuse the refresh and leave the pin untouched',
      () async {
        final brokenRepo = fixtureRepoReader(
          overrides: {
            '.github/workflows/release.yml': fixtureReleaseWorkflow
                .split('\n')
                .where((line) => !line.contains('java-version:'))
                .join('\n'),
          },
        );
        final result = await runCli(
          fetcher: FixtureFetcher(),
          readRepoFile: brokenRepo,
          refreshPin: true,
        );

        expect(result.code, 1);
        expect(result.written, isNull);
        expect(result.err, contains('error'));
      },
    );

    test(
      'mechanical mismatch without refresh still exits 2 with links',
      () async {
        const otherKey =
            'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
        final result = await runCli(
          fetcher: FixtureFetcher(),
          readRepoFile: fixtureRepoReader(
            overrides: {'tool/release_fingerprint.txt': '\n$otherKey\n'},
          ),
        );

        expect(result.code, 2);
        expect(result.err, isEmpty);
        expect(result.out, contains('drift detected'));
        expect(result.out, contains('](https://gitlab.com/'));
      },
    );
  });
}
