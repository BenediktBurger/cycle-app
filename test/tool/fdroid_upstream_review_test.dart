// Review-driven checker cases: newest-release scope, per-variant recipe hints
// and checkout paths, NDK release matching, signing-key list forms, commit
// pinned fetches and Dockerfile command parsing.
import 'package:flutter_test/flutter_test.dart';

import '../../tool/fdroid_upstream.dart';
import 'fdroid_upstream_fixtures.dart';

void main() {
  group('recipe facts and commit-pinned fetches', () {
    test('normalizes scalar and single-item list AllowedAPKSigningKeys', () {
      final scalar = extractRecipeFacts(metadataYaml());
      final list = extractRecipeFacts(
        metadataYaml().replaceFirst(
          'AllowedAPKSigningKeys: $fixtureSigningKey',
          'AllowedAPKSigningKeys:\n  - $fixtureSigningKey',
        ),
      );
      final flowList = extractRecipeFacts(
        metadataYaml().replaceFirst(
          'AllowedAPKSigningKeys: $fixtureSigningKey',
          'AllowedAPKSigningKeys: ["$fixtureSigningKey"]',
        ),
      );

      expect(list.allowedApkSigningKeys, scalar.allowedApkSigningKeys);
      expect(list.allowedApkSigningKeys, fixtureSigningKey);
      expect(flowList.allowedApkSigningKeys, fixtureSigningKey);
    });

    test('preserves multiple AllowedAPKSigningKeys list entries', () {
      const otherKey =
          'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
      final yaml = metadataYaml().replaceFirst(
        'AllowedAPKSigningKeys: $fixtureSigningKey',
        'AllowedAPKSigningKeys:\n  - $fixtureSigningKey\n  - $otherKey',
      );
      final facts = extractRecipeFacts(yaml);

      expect(facts.allowedApkSigningKeys, isNotNull);
      expect(facts.allowedApkSigningKeys, contains(fixtureSigningKey));
      expect(facts.allowedApkSigningKeys, contains(otherKey));
    });

    test(
      'fetches tree and metadata at the recorded upstream commits',
      () async {
        final fetcher = FixtureFetcher(
          fdroidserverCommit: fixtureOtherCommit,
          fdroiddataCommit: fixtureOtherCommit,
        );
        await fetchUpstream(fetcher);

        expect(
          fetcher.requested.any(
            (uri) =>
                uri.path.endsWith('/repository/tree') &&
                uri.queryParameters['ref'] == fixtureOtherCommit,
          ),
          isTrue,
        );
        expect(
          fetcher.requested,
          contains(fdroiddataMetadataUriAt(fixtureOtherCommit)),
        );
      },
    );

    test(
      'quoted versionName scalars decode before grouping and pin comparison',
      () async {
        final yaml = metadataYaml().replaceFirst(
          'versionName: 0.5.0',
          'versionName: "0.5.0"',
        );
        final facts = extractRecipeFacts(yaml);
        expect(
          facts.builds.map((build) => build.versionName),
          everyElement('0.5.0'),
        );

        final report = await reportWithWatched(metadata: yaml);
        expect(report.hasDrift, isFalse, reason: report.findings.join('\n'));
        expect(
          report.hasMechanicalMismatch,
          isFalse,
          reason: report.mechanicalMismatches
              .map((finding) => finding.message)
              .join('\n'),
        );
      },
    );

    test(
      'a quoted newest versionName still selects the newest release',
      () async {
        final older = buildsForRelease(
          versionName: '0.9.0',
          baseVersionCode: 9,
          literalFlutterVersion: '3.49.0',
          referencesFlutterVersionFile: false,
          ndk: 'r27d',
        );
        final newest = buildsForRelease(
          versionName: '"1.0.0"',
          baseVersionCode: 11,
        );
        final report = await reportWithWatched(
          metadata: metadataYaml(builds: [...older, ...newest]),
        );

        expect(
          report.hasMechanicalMismatch,
          isFalse,
          reason: report.mechanicalMismatches
              .map((finding) => finding.message)
              .join('\n'),
        );
      },
    );
  });

  group('upstream toolchain review cases', () {
    test('any installed NDK release matching the repo pin aligns', () async {
      final aligned = await reportWithWatched(
        watched: {
          'buildserver/Dockerfile': fixtureDockerfile.replaceFirst(
            'provision-android-ndk /opt/android-sdk/ndk ',
            'provision-android-ndk /opt/android-sdk/ndk r27d r28c ',
          ),
        },
      );
      expect(
        aligned.hasMechanicalMismatch,
        isFalse,
        reason: aligned.mechanicalMismatches
            .map((finding) => finding.message)
            .join('\n'),
      );

      final mismatching = await reportWithWatched(
        watched: {
          'buildserver/Dockerfile': fixtureDockerfile.replaceFirst(
            'provision-android-ndk /opt/android-sdk/ndk ',
            'provision-android-ndk /opt/android-sdk/ndk r27d r26c ',
          ),
        },
      );
      expect(mismatching.hasMechanicalMismatch, isTrue);
      final finding = mismatching.mechanicalMismatches.singleWhere(
        (finding) => finding.message.contains('upstream NDK'),
      );
      expect(finding.message, contains('r27d'));
      expect(finding.message, contains('r26c'));
    });

    test(
      'single-line COPY of a provision script is not treated as its call',
      () async {
        const dockerfile = '''
FROM debian:trixie
COPY provision-android-ndk /opt/buildserver/
COPY provision-android-sdk /opt/buildserver/
COPY provision-gradle /opt/buildserver/
COPY provision-apt-get-install /opt/buildserver/
RUN bash /opt/buildserver/provision-apt-get-install https://deb.debian.org/debian \\
 && bash /opt/buildserver/provision-android-sdk "tools;25.2.5" \\
 && bash /opt/buildserver/provision-android-ndk /opt/android-sdk/ndk r28c \\
 && bash /opt/buildserver/provision-gradle
''';
        final facts = extractUpstreamToolchainFacts({
          ...fixtureWatchedFileContents,
          'buildserver/Dockerfile': dockerfile,
        });
        expect(facts.ndk.isExplicit, isTrue);
        expect(facts.ndk.explicitValue, 'r28c');

        final report = await reportWithWatched(
          watched: {'buildserver/Dockerfile': dockerfile},
        );
        expect(
          report.hasMechanicalMismatch,
          isFalse,
          reason: report.mechanicalMismatches
              .map((finding) => finding.message)
              .join('\n'),
        );
      },
    );

    test('continued and single-line RUN NDK arguments use the same command boundary', () {
      final dockerfiles = {
        'continued': '''
FROM debian:trixie
COPY provision-android-ndk /opt/buildserver/
RUN bash /opt/buildserver/provision-android-sdk "tools;25.2.5" \\
 && bash /opt/buildserver/provision-android-ndk \\
      /opt/android-sdk/ndk r28c \\
 && bash /opt/buildserver/provision-gradle
''',
        'single-line': '''
FROM debian:trixie
COPY provision-android-ndk /opt/buildserver/
RUN bash /opt/buildserver/provision-android-sdk "tools;25.2.5" && bash /opt/buildserver/provision-android-ndk /opt/android-sdk/ndk r28c && bash /opt/buildserver/provision-gradle
''',
      };
      for (final entry in dockerfiles.entries) {
        final facts = extractUpstreamToolchainFacts({
          ...fixtureWatchedFileContents,
          'buildserver/Dockerfile': entry.value,
        });
        expect(facts.ndk.isExplicit, isTrue, reason: entry.key);
        expect(facts.ndk.explicitValue, 'r28c', reason: entry.key);
      }
    });
  });

  group('newest-release recipe checks', () {
    test(
      'ABI, build-count and versionCode checks only inspect the newest release',
      () async {
        final older = BuildFixture(
          versionName: '0.9.0',
          versionCode: 91,
          output: buildArmeabi.output,
          binary: buildArmeabi.binary,
        );
        final newest = buildsForRelease(
          versionName: '0.10.0',
          baseVersionCode: 11,
        );
        final report = await reportWithWatched(
          metadata: metadataYaml(builds: [...newest, older]),
        );

        expect(
          report.hasMechanicalMismatch,
          isFalse,
          reason: report.mechanicalMismatches
              .map((finding) => finding.message)
              .join('\n'),
        );
      },
    );

    test('historical Flutter and NDK hints do not block alignment', () async {
      final older = buildsForRelease(
        versionName: '0.4.0',
        baseVersionCode: 8,
        literalFlutterVersion: '3.49.0',
        referencesFlutterVersionFile: false,
        ndk: 'r27d',
      );
      final report = await reportWithWatched(
        metadata: metadataYaml(builds: [...older, ...defaultBuilds]),
      );

      expect(
        report.hasMechanicalMismatch,
        isFalse,
        reason: report.mechanicalMismatches
            .map((finding) => finding.message)
            .join('\n'),
      );
    });

    test(
      'conflicting hint variants in the newest release are all reported',
      () async {
        final base = buildsForRelease(
          baseVersionCode: 10,
          literalFlutterVersion: '3.50.3',
          referencesFlutterVersionFile: false,
        );
        final builds = [
          modifiedBuild(base[0], ndk: 'r28c'),
          modifiedBuild(base[1], literalFlutterVersion: '3.49.0', ndk: 'r27d'),
          modifiedBuild(base[2], ndk: 'r28c'),
        ];
        final yaml = metadataYaml(builds: builds);
        final report = await reportWithWatched(metadata: yaml);

        final literalFinding = report.mechanicalMismatches.singleWhere(
          (finding) =>
              finding.message.contains('Flutter') &&
              finding.message.contains('3.49.0'),
        );
        expect(
          literalFinding.links.any(
            (link) =>
                link.url.endsWith('#L${lineOf(yaml, 'flutterVersion=3.49.0')}'),
          ),
          isTrue,
        );
        final ndkFinding = report.mechanicalMismatches.singleWhere(
          (finding) =>
              finding.message.contains('NDK') &&
              finding.message.contains('r27d'),
        );
        expect(
          ndkFinding.links.any(
            (link) => link.url.endsWith('#L${lineOf(yaml, 'ndk: r27d')}'),
          ),
          isTrue,
        );

        final result = await runCli(
          fetcher: FixtureFetcher(metadata: yaml),
          refreshPin: true,
        );
        expect(result.code, 2);
        expect(result.written, isNull);
        expect(result.out, contains('Refusing to refresh'));
      },
    );

    test('historical checkout paths do not block alignment', () async {
      final older = buildsForRelease(
        versionName: '0.4.0',
        baseVersionCode: 8,
        checkoutPath: '/home/runner/work/old/cycle-app',
      );
      final report = await reportWithWatched(
        metadata: metadataYaml(builds: [...older, ...defaultBuilds]),
      );

      expect(
        report.hasMechanicalMismatch,
        isFalse,
        reason: report.mechanicalMismatches
            .map((finding) => finding.message)
            .join('\n'),
      );
    });

    test(
      'current build variants with differing checkout paths are reported',
      () async {
        final base = buildsForRelease(baseVersionCode: 10);
        const otherPath = '/home/runner/work/other/cycle-app';
        final builds = [
          base[0],
          base[1],
          modifiedBuild(base[2], checkoutPath: otherPath),
        ];
        final yaml = metadataYaml(builds: builds);
        final report = await reportWithWatched(metadata: yaml);

        expect(report.hasMechanicalMismatch, isTrue);
        final finding = report.mechanicalMismatches.singleWhere(
          (finding) =>
              finding.message.contains('checkout path') &&
              finding.message.contains(otherPath),
        );
        expect(finding.message, contains(fixtureCheckoutPath));
        expect(
          finding.links.any(
            (link) => link.url.endsWith(
              '#L${lineOf(yaml, 'export repo=$otherPath')}',
            ),
          ),
          isTrue,
        );
      },
    );

    test(
      'a checkout path differing in one build command is reported',
      () async {
        const otherPath = '/home/runner/work/other/cycle-app';
        final yaml = metadataYaml().replaceFirst(
          '    build:\n      - export repo=$fixtureCheckoutPath',
          '    build:\n      - export repo=$otherPath',
        );
        final report = await reportWithWatched(metadata: yaml);

        expect(report.hasMechanicalMismatch, isTrue);
        final finding = report.mechanicalMismatches.singleWhere(
          (finding) =>
              finding.message.contains('checkout path') &&
              finding.message.contains(otherPath),
        );
        expect(
          finding.links.any(
            (link) => link.url.endsWith(
              '#L${lineOf(yaml, 'export repo=$otherPath')}',
            ),
          ),
          isTrue,
        );
      },
    );

    test(
      'multiple AllowedAPKSigningKeys list entries are a mechanical mismatch',
      () async {
        const otherKey =
            'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
        final yaml = metadataYaml().replaceFirst(
          'AllowedAPKSigningKeys: $fixtureSigningKey',
          'AllowedAPKSigningKeys:\n  - $fixtureSigningKey\n  - $otherKey',
        );
        final report = await reportWithWatched(metadata: yaml);

        expect(report.hasMechanicalMismatch, isTrue);
        final finding = report.mechanicalMismatches.singleWhere(
          (finding) => finding.message.contains('AllowedAPKSigningKeys'),
        );
        expect(finding.message, contains(fixtureSigningKey));
        expect(finding.message, contains(otherKey));
      },
    );
  });
}
