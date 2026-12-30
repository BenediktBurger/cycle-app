// Fixture-driven and actual-repo-source tests for the pure repo fact
// extractors used by the F-Droid upstream checker.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/fdroid_repo_facts.dart';
import 'fdroid_upstream_fixtures.dart';

void main() {
  group('release workflow facts', () {
    test('extracts the pinned toolchain, publish cache and checkout facts', () {
      final facts = extractRepoFacts(fixtureRepoReader());

      expect(facts.jdkMajor.value, fixtureJdkMajor);
      expect(facts.jdkMajor.source.path, '.github/workflows/release.yml');
      expect(
        facts.jdkMajor.source.line,
        lineOf(fixtureReleaseWorkflow, 'java-version:'),
      );

      expect(facts.ndkVersion.value, fixtureNdkVersion);
      expect(
        facts.ndkVersion.source.line,
        lineOf(fixtureReleaseWorkflow, 'ndk;'),
      );
      expect(facts.ndkHome.value, fixtureNdkHome);
      expect(
        facts.ndkHome.source.line,
        lineOf(fixtureReleaseWorkflow, 'ANDROID_NDK_HOME='),
      );
      expect(facts.ndkRelease?.value, fixtureNdkRelease);
      expect(
        facts.ndkRelease?.source.line,
        lineOf(fixtureReleaseWorkflow, 'r28c'),
      );

      expect(facts.clangDriftGuardPattern.value, fixtureClangDriftGuardPattern);
      expect(
        facts.clangDriftGuardPattern.source.line,
        lineOf(fixtureReleaseWorkflow, 'clang version'),
      );

      expect(facts.pubCachePath.value, fixturePubCachePath);
      expect(
        facts.pubCachePath.source.line,
        lineOf(fixtureReleaseWorkflow, 'PUB_CACHE:'),
      );
      expect(facts.checkoutPath.value, fixtureCheckoutPath);
      expect(facts.checkoutPath.source.line, facts.pubCachePath.source.line);
    });

    test(
      'fails loudly when release workflow facts are missing or malformed',
      () {
        final brokenWorkflows = {
          'missing file': {...fixtureRepoFiles}
            ..remove('.github/workflows/release.yml'),
          'missing JDK': {
            ...fixtureRepoFiles,
            '.github/workflows/release.yml': withoutLine(
              fixtureReleaseWorkflow,
              'java-version:',
            ),
          },
          'malformed JDK': {
            ...fixtureRepoFiles,
            '.github/workflows/release.yml': fixtureReleaseWorkflow
                .replaceFirst("java-version: '21'", "java-version: 'latest'"),
          },
          'missing NDK version': {
            ...fixtureRepoFiles,
            '.github/workflows/release.yml': withoutLine(
              fixtureReleaseWorkflow,
              'ndk;',
            ),
          },
          'missing NDK home': {
            ...fixtureRepoFiles,
            '.github/workflows/release.yml': withoutLine(
              fixtureReleaseWorkflow,
              'ANDROID_NDK_HOME=',
            ),
          },
          'mismatched NDK home': {
            ...fixtureRepoFiles,
            '.github/workflows/release.yml': fixtureReleaseWorkflow
                .replaceFirst('ndk/28.2.13676358', 'ndk/27.3.13750724'),
          },
          'missing clang guard': {
            ...fixtureRepoFiles,
            '.github/workflows/release.yml': withoutLine(
              fixtureReleaseWorkflow,
              'clang version',
            ),
          },
          'missing PUB_CACHE': {
            ...fixtureRepoFiles,
            '.github/workflows/release.yml': withoutLine(
              fixtureReleaseWorkflow,
              'PUB_CACHE:',
            ),
          },
        };

        for (final entry in brokenWorkflows.entries) {
          expect(
            () => extractRepoFacts((path) => entry.value[path]),
            throwsFormatException,
            reason: entry.key,
          );
        }
      },
    );
  });

  group('Flutter and signing facts', () {
    test('reads the bare Flutter pin after comments', () {
      final facts = extractRepoFacts(fixtureRepoReader());

      expect(facts.flutterVersion.value, fixtureFlutterVersion);
      expect(facts.flutterVersion.source.path, 'tool/flutter-version');
      expect(
        facts.flutterVersion.source.line,
        lineOf(fixtureFlutterVersionFile, fixtureFlutterVersion),
      );
      expect(facts.signingFingerprint.value, fixtureSigningKey);
      expect(
        facts.signingFingerprint.source.path,
        'tool/release_fingerprint.txt',
      );
      expect(
        facts.signingFingerprint.source.line,
        lineOf(fixtureReleaseFingerprintFile, fixtureSigningKey),
      );
    });

    test('skips indented comment lines in the fingerprint file', () {
      final facts = extractRepoFacts(
        fixtureRepoReader(
          overrides: {
            'tool/release_fingerprint.txt':
                '  # leading indented comment\n$fixtureSigningKey\n'
                '  # trailing indented comment\n',
          },
        ),
      );

      expect(facts.signingFingerprint.value, fixtureSigningKey);
    });

    test('Flutter pin matches the release workflow parse', () {
      final accepted = {
        '# leading comment\n$fixtureFlutterVersion\n# trailing comment\n':
            fixtureFlutterVersion,
        '  # earlier indented line\n$fixtureFlutterVersion\n':
            fixtureFlutterVersion,
      };
      for (final entry in accepted.entries) {
        final facts = extractRepoFacts(
          fixtureRepoReader(overrides: {'tool/flutter-version': entry.key}),
        );
        expect(facts.flutterVersion.value, entry.value, reason: entry.key);
      }

      final rejected = {
        '$fixtureFlutterVersion\n\n': 'trailing blank line',
        '$fixtureFlutterVersion\n  # trailing indented comment\n':
            'trailing indented comment',
        '$fixtureFlutterVersion\r\n': 'CRLF line ending',
        '  # indented comment only\n': 'indented comment only',
      };
      for (final entry in rejected.entries) {
        expect(
          () => extractRepoFacts(
            fixtureRepoReader(overrides: {'tool/flutter-version': entry.key}),
          ),
          throwsFormatException,
          reason: entry.value,
        );
      }
    });

    test('rejects missing or malformed Flutter and fingerprint files', () {
      final cases = {
        'missing Flutter file': {...fixtureRepoFiles}
          ..remove('tool/flutter-version'),
        'comment-only Flutter file': {
          ...fixtureRepoFiles,
          'tool/flutter-version': '# only a comment\n',
        },
        'non-semver Flutter pin': {
          ...fixtureRepoFiles,
          'tool/flutter-version': '3.50\n',
        },
        'inline comment on Flutter pin': {
          ...fixtureRepoFiles,
          'tool/flutter-version': '3.50.3 # pinned\n',
        },
        'missing fingerprint file': {...fixtureRepoFiles}
          ..remove('tool/release_fingerprint.txt'),
        'short fingerprint': {
          ...fixtureRepoFiles,
          'tool/release_fingerprint.txt': '${fixtureSigningKey.substring(1)}\n',
        },
        'non-hex fingerprint': {
          ...fixtureRepoFiles,
          'tool/release_fingerprint.txt':
              'g${fixtureSigningKey.substring(1)}\n',
        },
      };

      for (final entry in cases.entries) {
        expect(
          () => extractRepoFacts((path) => entry.value[path]),
          throwsFormatException,
          reason: entry.key,
        );
      }
    });
  });

  group('Android build configuration facts', () {
    test(
      'extracts the ABI map, split versionCode mapping and Gradle version',
      () {
        final facts = extractRepoFacts(fixtureRepoReader());

        expect(facts.abiCodes.value, {
          'armeabi-v7a': 1,
          'arm64-v8a': 2,
          'x86_64': 3,
        });
        expect(facts.abiCodes.source.path, 'android/app/build.gradle.kts');
        expect(
          facts.abiCodes.source.line,
          lineOf(fixtureBuildGradle, 'val abiCodes'),
        );
        expect(facts.abiVersionCodeMultiplier.value, 10);
        expect(
          facts.abiVersionCodeMultiplier.source.line,
          lineOf(fixtureBuildGradle, 'versionCodeOverride'),
        );
        expect(facts.buildToolsVersion, isNull);

        expect(
          facts.gradleDistributionVersion.value,
          fixtureGradleDistributionVersion,
        );
        expect(
          facts.gradleDistributionVersion.source.path,
          'android/gradle/wrapper/gradle-wrapper.properties',
        );
        expect(
          facts.gradleDistributionVersion.source.line,
          lineOf(fixtureGradleWrapper, 'distributionUrl'),
        );
      },
    );

    test(
      'reads an explicit build-tools literal when the Gradle config has one',
      () {
        final withBuildTools = fixtureBuildGradle.replaceFirst(
          '    defaultConfig {',
          '    defaultConfig {\n        buildToolsVersion = "35.0.0"',
        );
        final facts = extractRepoFacts(
          fixtureRepoReader(
            overrides: {'android/app/build.gradle.kts': withBuildTools},
          ),
        );

        expect(facts.buildToolsVersion?.value, '35.0.0');
        expect(
          facts.buildToolsVersion?.source.line,
          lineOf(withBuildTools, 'buildToolsVersion'),
        );
      },
    );

    test('rejects missing or malformed Gradle config facts', () {
      final cases = {
        'missing ABI map': {
          ...fixtureRepoFiles,
          'android/app/build.gradle.kts': withoutLine(
            fixtureBuildGradle,
            'val abiCodes',
          ),
        },
        'malformed ABI code': {
          ...fixtureRepoFiles,
          'android/app/build.gradle.kts': fixtureBuildGradle.replaceFirst(
            '"armeabi-v7a" to 1',
            '"armeabi-v7a" to one',
          ),
        },
        'missing versionCode override': {
          ...fixtureRepoFiles,
          'android/app/build.gradle.kts': withoutLine(
            fixtureBuildGradle,
            'versionCodeOverride',
          ),
        },
        'versionCode multiplier too small': {
          ...fixtureRepoFiles,
          'android/app/build.gradle.kts': fixtureBuildGradle.replaceFirst(
            '* 10 +',
            '* 2 +',
          ),
        },
        'missing Gradle wrapper file': {...fixtureRepoFiles}
          ..remove('android/gradle/wrapper/gradle-wrapper.properties'),
        'malformed Gradle distribution URL': {
          ...fixtureRepoFiles,
          'android/gradle/wrapper/gradle-wrapper.properties':
              fixtureGradleWrapper.replaceFirst(
                'gradle-9.9.4-all.zip',
                'gradle-latest-all.zip',
              ),
        },
      };

      for (final entry in cases.entries) {
        expect(
          () => extractRepoFacts((path) => entry.value[path]),
          throwsFormatException,
          reason: entry.key,
        );
      }
    });
  });

  group('recipe hints', () {
    test('detects the tool/flutter-version parse reference', () {
      final yaml = metadataYaml();
      final hints = extractRecipeHints(yaml);

      expect(hints.referencesFlutterVersionFile, isTrue);
      expect(hints.flutterVersionFileReference?.value, 'tool/flutter-version');
      expect(
        hints.flutterVersionFileReference?.source.line,
        lineOf(yaml, 'tool/flutter-version'),
      );
      expect(hints.literalFlutterVersion, isNull);
      expect(hints.ndk, isNull);
    });

    test('extracts a literal Flutter pin only when present', () {
      final yaml = metadataYaml().replaceAll(
        r"flutterVersion=$(grep -v '^#' tool/flutter-version | tail -n 1)",
        'flutterVersion=3.50.3',
      );
      final hints = extractRecipeHints(yaml);

      expect(hints.referencesFlutterVersionFile, isFalse);
      expect(hints.literalFlutterVersion?.value, '3.50.3');
      expect(
        hints.literalFlutterVersion?.source.line,
        lineOf(yaml, 'flutterVersion=3.50.3'),
      );
    });

    test('extracts an explicit ndk hint only when present', () {
      final yaml = metadataYaml().replaceFirst(
        '    versionCode: 101',
        '    versionCode: 101\n    ndk: r28c',
      );
      final hints = extractRecipeHints(yaml);

      expect(hints.ndk?.value, 'r28c');
      expect(hints.ndk?.source.line, lineOf(yaml, 'ndk: r28c'));
    });

    test('reports no reference or literal when the recipe has neither', () {
      final yaml = metadataYaml().replaceAll(
        RegExp(r'^.*flutterVersion.*$', multiLine: true),
        '',
      )..replaceAll(RegExp(r'^.*tool/flutter-version.*$', multiLine: true), '');
      final hints = extractRecipeHints(yaml);

      expect(hints.referencesFlutterVersionFile, isFalse);
      expect(hints.literalFlutterVersion, isNull);
    });
  });

  test('actual repo source files still yield every required fact', () {
    String? readActualFile(String path) {
      final file = File(path);
      return file.existsSync() ? file.readAsStringSync() : null;
    }

    final facts = extractRepoFacts(readActualFile);
    List<String> linesOf(String path) => File(path).readAsLinesSync();
    void expectPointer(SourceRef ref, String path, String needle) {
      expect(ref.path, path);
      final lines = linesOf(path);
      expect(ref.line, inInclusiveRange(1, lines.length));
      expect(lines[ref.line - 1], contains(needle));
    }

    expect(facts.jdkMajor.value, greaterThan(0));
    expectPointer(
      facts.jdkMajor.source,
      '.github/workflows/release.yml',
      'java-version:',
    );

    expect(facts.ndkVersion.value, matches(RegExp(r'^\d+(\.\d+)+$')));
    expectPointer(
      facts.ndkVersion.source,
      '.github/workflows/release.yml',
      'ndk;${facts.ndkVersion.value}',
    );
    expect(facts.ndkHome.value, contains(facts.ndkVersion.value));
    expectPointer(
      facts.ndkHome.source,
      '.github/workflows/release.yml',
      'ANDROID_NDK_HOME=',
    );
    expect(facts.ndkRelease, isNotNull);
    expect(facts.ndkRelease?.value, matches(RegExp(r'^r\d+[a-z]?$')));
    expectPointer(
      facts.ndkRelease!.source,
      '.github/workflows/release.yml',
      facts.ndkRelease!.value,
    );

    expect(facts.clangDriftGuardPattern.value, startsWith('clang version '));
    expectPointer(
      facts.clangDriftGuardPattern.source,
      '.github/workflows/release.yml',
      'clang version',
    );

    expect(facts.pubCachePath.value, endsWith('/.pub-cache'));
    expectPointer(
      facts.pubCachePath.source,
      '.github/workflows/release.yml',
      'PUB_CACHE:',
    );
    expect(
      facts.checkoutPath.value,
      facts.pubCachePath.value.substring(
        0,
        facts.pubCachePath.value.length - '/.pub-cache'.length,
      ),
    );
    expect(facts.checkoutPath.source.line, facts.pubCachePath.source.line);

    expect(facts.flutterVersion.value, matches(RegExp(r'^\d+\.\d+\.\d+$')));
    expectPointer(facts.flutterVersion.source, 'tool/flutter-version', '.');
    expect(facts.signingFingerprint.value, matches(RegExp(r'^[0-9a-f]{64}$')));
    expectPointer(
      facts.signingFingerprint.source,
      'tool/release_fingerprint.txt',
      facts.signingFingerprint.value,
    );

    expect(facts.abiCodes.value, isNotEmpty);
    expect(facts.abiCodes.value.values, everyElement(greaterThan(0)));
    expectPointer(
      facts.abiCodes.source,
      'android/app/build.gradle.kts',
      'val abiCodes',
    );
    expect(facts.abiVersionCodeMultiplier.value, greaterThan(0));
    expectPointer(
      facts.abiVersionCodeMultiplier.source,
      'android/app/build.gradle.kts',
      'versionCodeOverride',
    );
    expect(
      facts.gradleDistributionVersion.value,
      matches(RegExp(r'^\d+(\.\d+)+$')),
    );
    expectPointer(
      facts.gradleDistributionVersion.source,
      'android/gradle/wrapper/gradle-wrapper.properties',
      'distributionUrl',
    );
  });
}
