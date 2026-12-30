// Fixture tests for F-Droid repo-definition comparison, upstream
// toolchain literals and raw watched buildserver files.
import 'package:flutter_test/flutter_test.dart';

import '../../tool/fdroid_repo_facts.dart';
import '../../tool/fdroid_upstream.dart';
import 'fdroid_upstream_fixtures.dart';

void main() {
  group('upstream toolchain literals', () {
    test('matching explicit upstream literals align with repo pins', () async {
      final cases = <String, Future<DriftReport> Function()>{
        'JDK': () => reportWithWatched(
          watched: {
            'buildserver/provision-apt-get-install':
                fixtureProvisionAptGetInstall.replaceFirst(
                  'default-jdk-headless',
                  'openjdk-21-jdk-headless',
                ),
          },
        ),
        'NDK release': () => reportWithWatched(
          watched: {
            'buildserver/Dockerfile': fixtureDockerfile.replaceFirst(
              'provision-android-ndk /opt/android-sdk/ndk ',
              'provision-android-ndk /opt/android-sdk/ndk r28c ',
            ),
          },
        ),
        'NDK numeric': () => reportWithWatched(
          watched: {
            'buildserver/Dockerfile': fixtureDockerfile.replaceFirst(
              'provision-android-ndk /opt/android-sdk/ndk ',
              'provision-android-ndk /opt/android-sdk/ndk 28.2.13676358 ',
            ),
          },
        ),
        'Gradle': () => reportWithWatched(
          watched: {
            'buildserver/provision-gradle':
                '$fixtureProvisionGradle\nGRADLE_VERSION=9.9.4\n',
          },
        ),
        'build-tools': () => reportWithWatched(
          watched: {
            'buildserver/Dockerfile': fixtureDockerfile.replaceFirst(
              '"tools;25.2.5"',
              '"build-tools;35.0.0"',
            ),
          },
          repo: {
            'android/app/build.gradle.kts': fixtureBuildGradle.replaceFirst(
              '    defaultConfig {',
              '    defaultConfig {\n        buildToolsVersion = "35.0.0"',
            ),
          },
        ),
      };

      for (final entry in cases.entries) {
        final report = await entry.value();
        expect(
          report.hasMechanicalMismatch,
          isFalse,
          reason: '${entry.key}: ${report.findings}',
        );
        expect(report.findings, isEmpty, reason: entry.key);
      }
    });

    test('differing explicit upstream literals are mechanical mismatches', () async {
      final cases = <String, Future<DriftReport> Function()>{
        'JDK': () => reportWithWatched(
          watched: {
            'buildserver/provision-apt-get-install':
                fixtureProvisionAptGetInstall.replaceFirst(
                  'default-jdk-headless',
                  'openjdk-17-jdk-headless',
                ),
          },
        ),
        'NDK': () => reportWithWatched(
          watched: {
            'buildserver/Dockerfile': fixtureDockerfile.replaceFirst(
              'provision-android-ndk /opt/android-sdk/ndk ',
              'provision-android-ndk /opt/android-sdk/ndk 27.3.13750724 ',
            ),
          },
        ),
        'Gradle': () => reportWithWatched(
          watched: {
            'buildserver/provision-gradle':
                '$fixtureProvisionGradle\nGRADLE_VERSION=8.14\n',
          },
        ),
        'build-tools': () => reportWithWatched(
          watched: {
            'buildserver/Dockerfile': fixtureDockerfile.replaceFirst(
              '"tools;25.2.5"',
              '"build-tools;34.0.0"',
            ),
          },
          repo: {
            'android/app/build.gradle.kts': fixtureBuildGradle.replaceFirst(
              '    defaultConfig {',
              '    defaultConfig {\n        buildToolsVersion = "35.0.0"',
            ),
          },
        ),
      };

      for (final entry in cases.entries) {
        final report = await entry.value();
        expect(report.hasMechanicalMismatch, isTrue, reason: entry.key);
        expect(
          report.mechanicalMismatches.any(
            (finding) => finding.message.contains(entry.key),
          ),
          isTrue,
          reason:
              '${entry.key}: ${report.mechanicalMismatches.map((f) => f.message)}',
        );
        expect(
          report.mechanicalMismatches
              .expand((finding) => finding.localPointers)
              .isNotEmpty,
          isTrue,
          reason: entry.key,
        );
      }
    });

    test(
      'implicit upstream toolchain selections are review notes only',
      () async {
        final report = await reportWithWatched();

        expect(report.hasDrift, isFalse);
        expect(report.hasMechanicalMismatch, isFalse);
        expect(report.reviewNotes, isNotEmpty);
        final notes = report.reviewNotes.map((note) => note.message).join('\n');
        expect(notes, contains('default-jdk-headless'));
        expect(notes, contains('NDK'));
        expect(notes, contains('build-tools'));
        expect(notes, contains('clang'));
        expect(
          report.reviewNotes.every(
            (note) => note.category == FindingCategory.upstreamReview,
          ),
          isTrue,
        );
        expect(
          report.reviewNotes
              .expand((note) => note.links)
              .any(
                (link) => link.url.contains(
                  'https://gitlab.com/fdroid/fdroidserver/-/blob/'
                  '$fixtureFdroidserverCommit/buildserver/',
                ),
              ),
          isTrue,
        );
        expect(
          report.reviewNotes
              .expand((note) => note.localPointers)
              .any(
                (pointer) =>
                    pointer.startsWith('.github/workflows/release.yml:'),
              ),
          isTrue,
        );
      },
    );
  });

  group('recipe versus repo comparisons', () {
    test('a differing signing key is a mechanical mismatch', () async {
      const otherKey =
          'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
      final report = await reportWithWatched(
        repo: {'tool/release_fingerprint.txt': '\n$otherKey\n'},
      );

      expect(report.hasMechanicalMismatch, isTrue);
      final finding = report.mechanicalMismatches.singleWhere(
        (finding) => finding.message.contains('AllowedAPKSigningKeys'),
      );
      expect(finding.message, contains(fixtureSigningKey));
      expect(finding.message, contains(otherKey));
      expect(
        finding.localPointers,
        contains(
          'tool/release_fingerprint.txt:'
          '${lineOf(fixtureReleaseFingerprintFile, fixtureSigningKey)}',
        ),
      );
      expect(
        finding.links.any(
          (link) => link.url.contains(
            'https://gitlab.com/fdroid/fdroiddata/-/blob/'
            '$fixtureFdroiddataCommit/metadata/io.github.benediktburger.cycleapp.yml#L'
            '${lineOf(metadataYaml(), 'AllowedAPKSigningKeys:')}',
          ),
        ),
        isTrue,
      );
    });

    test('a differing checkout path is a mechanical mismatch', () async {
      final workflow = fixtureReleaseWorkflow.replaceFirst(
        '/home/runner/work/cycle-app/cycle-app/.pub-cache',
        '/home/runner/work/other/other/.pub-cache',
      );
      final report = await reportWithWatched(
        repo: {'.github/workflows/release.yml': workflow},
      );

      expect(report.hasMechanicalMismatch, isTrue);
      final finding = report.mechanicalMismatches.singleWhere(
        (finding) => finding.message.contains('checkout path'),
      );
      expect(finding.message, contains(fixtureCheckoutPath));
      expect(finding.message, contains('/home/runner/work/other/other'));
      expect(
        finding.localPointers,
        contains(
          '.github/workflows/release.yml:${lineOf(workflow, 'PUB_CACHE:')}',
        ),
      );
    });

    test('recipe ABI outputs must match the Android ABI map', () async {
      final report = await reportWithWatched(
        repo: {
          'android/app/build.gradle.kts': fixtureBuildGradle.replaceFirst(
            '"x86_64" to 3',
            '"x86" to 3',
          ),
        },
      );

      expect(report.hasMechanicalMismatch, isTrue);
      final finding = report.mechanicalMismatches.singleWhere(
        (finding) => finding.message.contains('ABI'),
      );
      expect(finding.message, contains('x86_64'));
      expect(finding.message, contains('x86'));
      expect(
        finding.localPointers,
        contains(
          'android/app/build.gradle.kts:'
          '${lineOf(fixtureBuildGradle, 'val abiCodes')}',
        ),
      );
    });

    test(
      'recipe build count per version must match the Android ABI map',
      () async {
        final report = await reportWithWatched(
          metadata: metadataYaml(builds: [buildArmeabi, buildArm64]),
        );

        expect(report.hasMechanicalMismatch, isTrue);
        expect(
          report.mechanicalMismatches.any(
            (finding) =>
                finding.message.contains('build count') &&
                finding.message.contains('2') &&
                finding.message.contains('3'),
          ),
          isTrue,
        );
      },
    );

    test('recipe build versionCodes must follow the Android split versionCode '
        'mapping', () async {
      final wrongAbi = await reportWithWatched(
        metadata: metadataYaml(
          builds: [
            modifiedBuild(buildArmeabi, versionCode: 104),
            buildArm64,
            buildX86,
          ],
        ),
      );

      expect(wrongAbi.hasMechanicalMismatch, isTrue);
      expect(
        wrongAbi.mechanicalMismatches.any(
          (finding) =>
              finding.message.contains('versionCode 104') &&
              finding.message.contains('armeabi-v7a') &&
              finding.message.contains('1') &&
              finding.message.contains('10'),
        ),
        isTrue,
        reason: wrongAbi.mechanicalMismatches
            .map((finding) => finding.message)
            .join('\n'),
      );
      expect(
        wrongAbi.mechanicalMismatches
            .expand((finding) => finding.localPointers)
            .contains(
              'android/app/build.gradle.kts:'
              '${lineOf(fixtureBuildGradle, 'versionCodeOverride')}',
            ),
        isTrue,
      );

      final inconsistentBase = await reportWithWatched(
        metadata: metadataYaml(
          builds: [
            buildArmeabi,
            modifiedBuild(buildArm64, versionCode: 112),
            buildX86,
          ],
        ),
      );

      expect(inconsistentBase.hasMechanicalMismatch, isTrue);
      expect(
        inconsistentBase.mechanicalMismatches.any(
          (finding) =>
              finding.message.contains('versionName') &&
              finding.message.contains('base'),
        ),
        isTrue,
        reason: inconsistentBase.mechanicalMismatches
            .map((finding) => finding.message)
            .join('\n'),
      );
    });

    test('the recipe Flutter version-file reference aligns', () async {
      final report = await reportWithWatched();

      expect(report.hasMechanicalMismatch, isFalse);
      expect(
        report.reviewNotes.any(
          (note) => note.message.contains('tool/flutter-version'),
        ),
        isFalse,
      );
    });

    test('a matching literal Flutter pin aligns', () async {
      final report = await reportWithWatched(
        metadata: withLiteralFlutterVersion(metadataYaml(), '3.50.3'),
      );

      expect(report.hasMechanicalMismatch, isFalse);
    });

    test('a differing literal Flutter pin is a mechanical mismatch', () async {
      final report = await reportWithWatched(
        metadata: withLiteralFlutterVersion(metadataYaml(), '3.49.0'),
      );

      expect(report.hasMechanicalMismatch, isTrue);
      final finding = report.mechanicalMismatches.singleWhere(
        (finding) => finding.message.contains('Flutter'),
      );
      expect(finding.message, contains('3.49.0'));
      expect(finding.message, contains('3.50.3'));
      expect(
        finding.localPointers,
        contains(
          'tool/flutter-version:'
          '${lineOf(fixtureFlutterVersionFile, fixtureFlutterVersion)}',
        ),
      );
    });

    test('a recipe with neither Flutter reference is a review note', () async {
      final yaml = metadataYaml().replaceAll(
        RegExp(r'^.*flutterVersion.*$', multiLine: true),
        '',
      );
      final report = await reportWithWatched(metadata: yaml);

      expect(report.hasMechanicalMismatch, isFalse);
      expect(
        report.reviewNotes.any(
          (note) => note.message.contains('tool/flutter-version'),
        ),
        isTrue,
      );
    });

    test('an optional recipe ndk hint compares only when present', () async {
      final matching = await reportWithWatched(
        metadata: metadataYaml().replaceFirst(
          '    versionCode: 101',
          '    versionCode: 101\n    ndk: r28c',
        ),
      );
      expect(matching.hasMechanicalMismatch, isFalse);

      final numericMatch = await reportWithWatched(
        metadata: metadataYaml().replaceFirst(
          '    versionCode: 101',
          '    versionCode: 101\n    ndk: 28.2.13676358',
        ),
      );
      expect(numericMatch.hasMechanicalMismatch, isFalse);

      final mismatching = await reportWithWatched(
        metadata: metadataYaml().replaceFirst(
          '    versionCode: 101',
          '    versionCode: 101\n    ndk: r27d',
        ),
      );
      expect(mismatching.hasMechanicalMismatch, isTrue);
      final finding = mismatching.mechanicalMismatches.singleWhere(
        (finding) => finding.message.contains('NDK'),
      );
      expect(finding.message, contains('r27d'));
      expect(finding.message, contains('r28c'));
    });

    test('non-derivable recipe repository slugs stay review facts', () async {
      final changed = modifiedBuild(
        buildArmeabi,
        binary:
            'https://github.com/someone/other/releases/download/v%v/'
            'cycle-app-%v-armeabi-v7a.apk',
      );
      final report = await reportWithWatched(
        metadata: metadataYaml(builds: [changed, buildArm64, buildX86]),
      );

      expect(report.hasDrift, isTrue);
      expect(report.hasMechanicalMismatch, isFalse);
      expect(
        report.findings.any(
          (finding) => finding.contains('github.com/someone/other'),
        ),
        isTrue,
      );
    });
  });

  group('watched buildserver files', () {
    test(
      'fetches raw watched files at the pinned and current commits',
      () async {
        final pin = UpstreamPin.parse(pinJson());
        final fetcher = FixtureFetcher(fdroidserverCommit: fixtureOtherCommit);
        final upstream = await fetchUpstream(fetcher);
        final states = await fetchWatchedFiles(
          fetcher: fetcher,
          pin: pin,
          upstream: upstream,
        );

        expect(states.map((state) => state.path), fdroidserverWatchedFiles);
        for (final state in states) {
          expect(state.pinnedContent, fixtureWatchedFileContents[state.path]);
          expect(state.currentContent, fixtureWatchedFileContents[state.path]);
        }
        expect(
          fetcher.requested,
          containsAll([
            for (final path in fdroidserverWatchedFiles) ...[
              fdroidserverRawFileUri(path, fixtureFdroidserverCommit),
              fdroidserverRawFileUri(path, fixtureOtherCommit),
            ],
          ]),
        );
      },
    );

    test(
      'changed watched content links blobs at both commits and compare',
      () async {
        const path = 'buildserver/Dockerfile';
        final report = await repoDriftReport(
          fetcher: FixtureFetcher(
            fdroidserverCommit: fixtureOtherCommit,
            overrides: {
              fdroidserverRawFileUri(path, fixtureOtherCommit):
                  '$fixtureDockerfile# changed\n',
            },
          ),
        );

        final finding = report.detailedFindings.singleWhere(
          (finding) =>
              finding.message.contains('content changed') &&
              finding.message.contains(path),
        );
        expect(finding.category, FindingCategory.drift);
        final urls = finding.links.map((link) => link.url);
        expect(
          urls,
          contains(fdroidserverBlobUrl(path, ref: fixtureFdroidserverCommit)),
        );
        expect(
          urls,
          contains(fdroidserverBlobUrl(path, ref: fixtureOtherCommit)),
        );
        expect(
          urls,
          contains(
            gitlabCompareUrl(
              fdroidserverProject,
              fixtureFdroidserverCommit,
              fixtureOtherCommit,
            ),
          ),
        );
        expect(
          report.reviewNotes.any(
            (note) => note.message.contains('file content changed'),
          ),
          isFalse,
        );
        final rendered = renderDriftReport(report);
        final contentFinding =
            'buildserver file content changed upstream: $path';
        expect(rendered, contains(contentFinding));
        expect(
          rendered.indexOf(contentFinding),
          lessThan(
            rendered.indexOf(
              'Upstream review notes (informational, not drift):',
            ),
          ),
        );
      },
    );

    test('aligned watched content produces no change finding', () async {
      final report = await reportWithWatched();

      expect(
        report.findings.any((finding) => finding.contains('content changed')),
        isFalse,
      );
      expect(report.hasDrift, isFalse);
    });

    test('a removed watched file links its pinned blob and compare', () async {
      const path = 'buildserver/Dockerfile';
      final files = fixtureBuildserverFiles
          .where((file) => file != path)
          .toList();
      final report = await reportWithWatched(
        buildserverFiles: files,
        fdroidserverCommit: fixtureOtherCommit,
      );

      final finding = report.detailedFindings.singleWhere(
        (finding) =>
            finding.message.contains('removed') &&
            finding.message.contains(path),
      );
      expect(
        finding.links.map((link) => link.url),
        contains(fdroidserverBlobUrl(path, ref: fixtureFdroidserverCommit)),
      );
      expect(
        finding.links.map((link) => link.url),
        contains(
          gitlabCompareUrl(
            fdroidserverProject,
            fixtureFdroidserverCommit,
            fixtureOtherCommit,
          ),
        ),
      );
    });

    test('an added watched file links its current blob and compare', () async {
      const path = 'buildserver/provision-android-ndk';
      final basePin = UpstreamPin.parse(pinJson());
      final pin = UpstreamPin(
        fdroidserverCommit: basePin.fdroidserverCommit,
        fdroidserverFiles: basePin.fdroidserverFiles
            .where((file) => file != path)
            .toList(),
        fdroiddataCommit: basePin.fdroiddataCommit,
        recipe: basePin.recipe,
      );
      final fetcher = FixtureFetcher(fdroidserverCommit: fixtureOtherCommit);
      final upstream = await fetchUpstream(fetcher);
      final watched = await fetchWatchedFiles(
        fetcher: fetcher,
        pin: pin,
        upstream: upstream,
      );
      final report = compareToPin(
        pin,
        upstream,
        repoFacts: extractRepoFacts(fixtureRepoReader()),
        watchedFiles: watched,
      );

      final finding = report.detailedFindings.singleWhere(
        (finding) =>
            finding.message.contains('added') && finding.message.contains(path),
      );
      expect(
        finding.links.map((link) => link.url),
        contains(fdroidserverBlobUrl(path, ref: fixtureOtherCommit)),
      );
      expect(
        finding.links.map((link) => link.url),
        contains(
          gitlabCompareUrl(
            fdroidserverProject,
            fixtureFdroidserverCommit,
            fixtureOtherCommit,
          ),
        ),
      );
    });
  });
}
