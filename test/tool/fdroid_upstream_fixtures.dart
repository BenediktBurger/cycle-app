// Shared fixtures for the F-Droid upstream-drift checker tests: GitLab API
// responses, metadata YAML, the committed-pin shape and an injected fetcher
// that serves them without touching the network.
import 'dart:convert';

import '../../tool/check_fdroid_upstream.dart';
import '../../tool/fdroid_repo_facts.dart';
import '../../tool/fdroid_upstream.dart';

const fixtureFdroidserverCommit = '6cf75e99529ea162005309c21701233cbc0fa491';
const fixtureFdroiddataCommit = 'd58fb71881d5c1a28f55266b3d4a816d4659ed99';
const fixtureOtherCommit = '0123456789abcdef0123456789abcdef01234567';

const fixtureSigningKey =
    '0aa5749804b8ed9e3c207f851b5902775d762207d60c2485a26b5d75eff5355b';
const fixtureCheckoutPath = '/home/runner/work/cycle-app/cycle-app';
const fixtureAutoUpdateMode = 'Version';
const fixtureUpdateCheckMode = r'Tags v\d+\.\d+(\.\d+)?';

const fixtureBuildserverFiles = [
  'buildserver/.gitignore',
  'buildserver/Dockerfile',
  'buildserver/Vagrantfile',
  'buildserver/provision-android-ndk',
  'buildserver/provision-android-sdk',
  'buildserver/provision-apt-get-install',
  'buildserver/provision-apt-proxy',
  'buildserver/provision-buildserverid',
  'buildserver/provision-disable-analytics',
  'buildserver/provision-gradle',
  'buildserver/setup-env-vars',
];

class BuildFixture {
  const BuildFixture({
    this.versionName = '0.5.0',
    required this.versionCode,
    required this.output,
    required this.binary,
    this.ndk,
    this.literalFlutterVersion,
    this.referencesFlutterVersionFile = true,
    this.checkoutPath,
  });

  final String versionName;
  final int versionCode;
  final String output;
  final String binary;
  final String? ndk;
  final String? literalFlutterVersion;
  final bool referencesFlutterVersionFile;
  final String? checkoutPath;
}

BuildFixture modifiedBuild(
  BuildFixture base, {
  String? versionName,
  int? versionCode,
  String? output,
  String? binary,
  String? ndk,
  String? literalFlutterVersion,
  bool? referencesFlutterVersionFile,
  String? checkoutPath,
}) => BuildFixture(
  versionName: versionName ?? base.versionName,
  versionCode: versionCode ?? base.versionCode,
  output: output ?? base.output,
  binary: binary ?? base.binary,
  ndk: ndk ?? base.ndk,
  literalFlutterVersion: literalFlutterVersion ?? base.literalFlutterVersion,
  referencesFlutterVersionFile:
      referencesFlutterVersionFile ?? base.referencesFlutterVersionFile,
  checkoutPath: checkoutPath ?? base.checkoutPath,
);

const buildArmeabi = BuildFixture(
  versionCode: 101,
  output: 'build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk',
  binary:
      'https://github.com/BenediktBurger/cycle-app/releases/download/v%v/'
      'cycle-app-%v-armeabi-v7a.apk',
);

const buildArm64 = BuildFixture(
  versionCode: 102,
  output: 'build/app/outputs/flutter-apk/app-arm64-v8a-release.apk',
  binary:
      'https://github.com/BenediktBurger/cycle-app/releases/download/v%v/'
      'cycle-app-%v-arm64-v8a.apk',
);

const buildX86 = BuildFixture(
  versionCode: 103,
  output: 'build/app/outputs/flutter-apk/app-x86_64-release.apk',
  binary:
      'https://github.com/BenediktBurger/cycle-app/releases/download/v%v/'
      'cycle-app-%v-x86_64.apk',
);

const defaultBuilds = [buildArmeabi, buildArm64, buildX86];

List<BuildFixture> buildsForRelease({
  String versionName = '0.5.0',
  required int baseVersionCode,
  String? ndk,
  String? literalFlutterVersion,
  bool referencesFlutterVersionFile = true,
  String? checkoutPath,
}) => [
  for (final entry in [(buildArmeabi, 1), (buildArm64, 2), (buildX86, 3)])
    BuildFixture(
      versionName: versionName,
      versionCode: baseVersionCode * 10 + entry.$2,
      output: entry.$1.output,
      binary: entry.$1.binary,
      ndk: ndk,
      literalFlutterVersion: literalFlutterVersion,
      referencesFlutterVersionFile: referencesFlutterVersionFile,
      checkoutPath: checkoutPath,
    ),
];

String metadataYaml({
  String autoUpdateMode = fixtureAutoUpdateMode,
  String updateCheckMode = fixtureUpdateCheckMode,
  String allowedApkSigningKeys = fixtureSigningKey,
  String checkoutPath = fixtureCheckoutPath,
  List<BuildFixture> builds = defaultBuilds,
}) {
  final buffer = StringBuffer()
    ..writeln('Categories:')
    ..writeln('  - Health Manager')
    ..writeln('License: Apache-2.0')
    ..writeln()
    ..writeln('Builds:');
  for (final build in builds) {
    final buildPath = build.checkoutPath ?? checkoutPath;
    buffer
      ..writeln('  - versionName: ${build.versionName}')
      ..writeln('    versionCode: ${build.versionCode}')
      ..writeln('    commit: e8f8086c191224e665b1d98c91ba17aaa3cf44a9');
    if (build.ndk != null) {
      buffer.writeln('    ndk: ${build.ndk}');
    }
    buffer
      ..writeln('    output: ${build.output}')
      ..writeln('    binary: ')
      ..writeln('      ${build.binary}')
      ..writeln('    prebuild:');
    if (build.literalFlutterVersion != null) {
      buffer.writeln('      - flutterVersion=${build.literalFlutterVersion}');
    } else if (build.referencesFlutterVersionFile) {
      buffer.writeln(
        '      - flutterVersion=\$(grep -v \'^#\' tool/flutter-version | '
        'tail -n 1)',
      );
    }
    buffer
      ..writeln('      - \'[[ \$flutterVersion ]]\'')
      ..writeln('      - git -C \$\$flutter\$\$ checkout -f \$flutterVersion')
      ..writeln('      - export repo=$buildPath')
      ..writeln('      - export rootdir=\$PWD')
      ..writeln('    build:')
      ..writeln('      - export repo=$buildPath')
      ..writeln('      - export PUB_CACHE=\$(pwd)/.pub-cache')
      ..writeln();
  }
  buffer
    ..writeln('AllowedAPKSigningKeys: $allowedApkSigningKeys')
    ..writeln()
    ..writeln('AutoUpdateMode: $autoUpdateMode')
    ..writeln('UpdateCheckMode: $updateCheckMode')
    ..writeln('CurrentVersion: 0.5.0')
    ..writeln('CurrentVersionCode: 103');
  return buffer.toString();
}

String commitsResponseJson(String commit) => jsonEncode([
  {
    'id': commit,
    'short_id': commit.substring(0, 8),
    'title': 'fixture upstream commit',
  },
]);

String treeResponseJson(List<String> paths) => jsonEncode([
  for (final path in paths)
    {
      'id': '0000000000000000000000000000000000000000',
      'name': path.split('/').last,
      'type': 'blob',
      'path': path,
      'mode': '100644',
    },
]);

Map<String, dynamic> buildRecipeJson() => {
  'autoUpdateMode': fixtureAutoUpdateMode,
  'updateCheckMode': fixtureUpdateCheckMode,
  'allowedApkSigningKeys': fixtureSigningKey,
  'checkoutPath': fixtureCheckoutPath,
  'builds': [
    for (final build in defaultBuilds)
      {
        'versionName': build.versionName,
        'versionCode': build.versionCode,
        'output': build.output,
        'binary': build.binary,
      },
  ],
};

String pinJson() => jsonEncode({
  'fdroidserver': {
    'commit': fixtureFdroidserverCommit,
    'files': fixtureBuildserverFiles,
  },
  'fdroiddata': {'commit': fixtureFdroiddataCommit},
  'recipe': buildRecipeJson(),
});

const fixturePubCachePath = '/home/runner/work/cycle-app/cycle-app/.pub-cache';
const fixtureJdkMajor = 21;
const fixtureNdkVersion = '28.2.13676358';
const fixtureNdkHome = r'$ANDROID_HOME/ndk/28.2.13676358';
const fixtureNdkRelease = 'r28c';
const fixtureClangDriftGuardPattern = 'clang version 19.0.1';
const fixtureFlutterVersion = '3.50.3';
const fixtureGradleDistributionVersion = '9.9.4';

const fixtureReleaseWorkflow = r'''name: Release
on:
  workflow_dispatch:
jobs:
  release-build:
    runs-on: ubuntu-latest
    env:
      PUB_CACHE: /home/runner/work/cycle-app/cycle-app/.pub-cache
    steps:
      - uses: actions/checkout@v7
      - name: Set up JDK
        uses: actions/setup-java@v6
        with:
          distribution: temurin
          java-version: '21'
      - name: Pin NDK (r28c)
        run: |
          yes | "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "ndk;28.2.13676358"
          echo "ANDROID_NDK_HOME=$ANDROID_HOME/ndk/28.2.13676358" >> "$GITHUB_ENV"
      - name: Drift guard
        run: |
          for pattern in "clang version 19.0.1" "13676358"; do
            echo "$pattern"
          done
''';

const fixtureFlutterVersionFile = '''# pinned Flutter version
3.50.3
''';

const fixtureReleaseFingerprintFile =
    '''
# pinned release signing certificate fingerprint
$fixtureSigningKey
''';

const fixtureBuildGradle = '''
plugins {}
android {
    defaultConfig {
        versionCode = flutter.versionCode
    }
}
val abiCodes = mapOf("armeabi-v7a" to 1, "arm64-v8a" to 2, "x86_64" to 3)
android.applicationVariants.configureEach {
    variant.outputs.forEach { output ->
        (output as ApkVariantOutputImpl).versionCodeOverride = variant.versionCode * 10 + abiVersionCode
    }
}
''';

const fixtureGradleWrapper = r'''distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
distributionUrl=https\://services.gradle.org/distributions/gradle-9.9.4-all.zip
''';

const fixtureDockerfile = r'''FROM debian:trixie
COPY provision-android-ndk \
     provision-android-sdk \
     provision-gradle \
     /opt/buildserver/
RUN bash /opt/buildserver/provision-android-sdk "tools;25.2.5" \
 && bash /opt/buildserver/provision-android-ndk /opt/android-sdk/ndk \
 && bash /opt/buildserver/provision-gradle
''';

const fixtureProvisionAptGetInstall = r'''#!/bin/bash
packages="
 default-jdk-headless
 default-jre-headless
"
apt-get install $packages
''';

const fixtureProvisionAndroidSdk = r'''#!/bin/bash
# allow gradle to install newer build-tools and platforms
packages="
  tools;25.2.5
  build-tools;33.0.0
"
''';

const fixtureProvisionAndroidNdk = r'''#!/bin/bash
# $1 is the root dir to install the NDKs into
# $2 and after are the NDK releases to install
chmod g+w $NDK_BASE
''';

const fixtureProvisionGradle = r'''#!/bin/bash
git clone --depth 1 https://gitlab.com/fdroid/gradlew-fdroid.git /home/vagrant/gradlew-fdroid/
ln -fs /home/vagrant/gradlew-fdroid/gradlew-fdroid /usr/local/bin/gradle
''';

const fixtureWatchedFileContents = {
  'buildserver/Dockerfile': fixtureDockerfile,
  'buildserver/provision-apt-get-install': fixtureProvisionAptGetInstall,
  'buildserver/provision-android-sdk': fixtureProvisionAndroidSdk,
  'buildserver/provision-android-ndk': fixtureProvisionAndroidNdk,
  'buildserver/provision-gradle': fixtureProvisionGradle,
};

const fixtureRepoFiles = {
  '.github/workflows/release.yml': fixtureReleaseWorkflow,
  'tool/flutter-version': fixtureFlutterVersionFile,
  'tool/release_fingerprint.txt': fixtureReleaseFingerprintFile,
  'android/app/build.gradle.kts': fixtureBuildGradle,
  'android/gradle/wrapper/gradle-wrapper.properties': fixtureGradleWrapper,
};

RepoFileReader fixtureRepoReader({Map<String, String> overrides = const {}}) =>
    (path) => overrides[path] ?? fixtureRepoFiles[path];

int lineOf(String text, String needle) {
  final lines = text.split('\n');
  for (var index = 0; index < lines.length; index++) {
    if (lines[index].contains(needle)) return index + 1;
  }
  throw StateError('fixture does not contain "$needle"');
}

class FixtureFetcher implements UpstreamFetcher {
  FixtureFetcher({
    String fdroidserverCommit = fixtureFdroidserverCommit,
    String fdroiddataCommit = fixtureFdroiddataCommit,
    List<String> buildserverFiles = fixtureBuildserverFiles,
    String? metadata,
    Map<Uri, String> overrides = const {},
    this.failing = const {},
  }) : _responses = {
         fdroidserverCommitsUri(): commitsResponseJson(fdroidserverCommit),
         fdroidserverTreeUri(fdroidserverCommit): treeResponseJson(
           buildserverFiles,
         ),
         fdroiddataCommitsUri(): commitsResponseJson(fdroiddataCommit),
         fdroiddataMetadataUriAt(fdroiddataCommit): metadata ?? metadataYaml(),
         ...overrides,
       };

  final Map<Uri, String> _responses;
  final Set<Uri> failing;
  final List<Uri> requested = [];

  String? _watchedResponse(Uri uri) {
    const prefix =
        'https://gitlab.com/api/v4/projects/fdroid%2Ffdroidserver/'
        'repository/files/';
    final text = uri.toString();
    if (!text.startsWith(prefix)) return null;
    final rest = text.substring(prefix.length);
    final rawIndex = rest.indexOf('/raw?');
    if (rawIndex < 0) return null;
    final encodedPath = rest.substring(0, rawIndex);
    return fixtureWatchedFileContents[Uri.decodeComponent(encodedPath)];
  }

  @override
  Future<String> fetchText(Uri uri) async {
    requested.add(uri);
    if (failing.contains(uri)) {
      throw UpstreamFetchException(uri, 'simulated fetch failure');
    }
    final response = _responses[uri] ?? _watchedResponse(uri);
    if (response == null) {
      throw UpstreamFetchException(uri, 'no fixture response');
    }
    return response;
  }
}

const refreshCommand = 'dart run tool/check_fdroid_upstream.dart --refresh-pin';

Future<DriftReport> repoDriftReport({
  FixtureFetcher? fetcher,
  RepoFileReader? readRepoFile,
}) async {
  final pin = UpstreamPin.parse(pinJson());
  final resolvedFetcher = fetcher ?? FixtureFetcher();
  final upstream = await fetchUpstream(resolvedFetcher);
  final watchedFiles = await fetchWatchedFiles(
    fetcher: resolvedFetcher,
    pin: pin,
    upstream: upstream,
  );
  final repoFacts = extractRepoFacts(readRepoFile ?? fixtureRepoReader());
  return compareToPin(
    pin,
    upstream,
    repoFacts: repoFacts,
    watchedFiles: watchedFiles,
  );
}

Future<DriftReport> reportWithWatched({
  Map<String, String> watched = const {},
  Map<String, String> repo = const {},
  String? metadata,
  String fdroidserverCommit = fixtureFdroidserverCommit,
  String fdroiddataCommit = fixtureFdroiddataCommit,
  List<String> buildserverFiles = fixtureBuildserverFiles,
}) {
  final overrides = <Uri, String>{
    for (final entry in watched.entries)
      fdroidserverRawFileUri(entry.key, fdroidserverCommit): entry.value,
  };
  return repoDriftReport(
    fetcher: FixtureFetcher(
      fdroidserverCommit: fdroidserverCommit,
      fdroiddataCommit: fdroiddataCommit,
      metadata: metadata,
      buildserverFiles: buildserverFiles,
      overrides: overrides,
    ),
    readRepoFile: fixtureRepoReader(overrides: repo),
  );
}

class CliResult {
  const CliResult(this.code, this.out, this.err, this.written);

  final int code;
  final String out;
  final String err;
  final String? written;
}

Future<CliResult> runCli({
  required FixtureFetcher fetcher,
  String? pinJsonText,
  RepoFileReader? readRepoFile,
  bool refreshPin = false,
}) async {
  final out = StringBuffer();
  final err = StringBuffer();
  String? written;
  final code = await runCheck(
    fetcher: fetcher,
    pinJson: pinJsonText ?? pinJson(),
    readRepoFile: readRepoFile ?? fixtureRepoReader(),
    refreshPin: refreshPin,
    writePin: refreshPin
        ? (json) {
            written = json;
          }
        : null,
    out: out,
    err: err,
  );
  return CliResult(code, out.toString(), err.toString(), written);
}

String withLiteralFlutterVersion(String yaml, String version) =>
    yaml.replaceAll(
      r"flutterVersion=$(grep -v '^#' tool/flutter-version | tail -n 1)",
      'flutterVersion=$version',
    );

String withoutLine(String text, String needle) =>
    text.split('\n').where((line) => !line.contains(needle)).join('\n');
