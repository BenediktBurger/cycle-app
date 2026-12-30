// Pure repo-source fact extractors for the F-Droid upstream checker; facts
// carry their source `path:line`, and missing or malformed facts throw
// [FormatException] instead of silently disabling a comparison.

import 'fdroid_upstream_recipe.dart';

const String releaseWorkflowPath = '.github/workflows/release.yml';
const String flutterVersionPath = 'tool/flutter-version';
const String releaseFingerprintPath = 'tool/release_fingerprint.txt';
const String androidBuildGradlePath = 'android/app/build.gradle.kts';
const String gradleWrapperPropertiesPath =
    'android/gradle/wrapper/gradle-wrapper.properties';
const String fdroiddataRecipePath =
    'metadata/io.github.benediktburger.cycleapp.yml';

typedef RepoFileReader = String? Function(String path);

class SourceRef {
  const SourceRef(this.path, this.line);

  final String path;
  final int line;

  String get pointer => '$path:$line';
}

class SourceFact<T> {
  const SourceFact(this.value, this.source);

  final T value;
  final SourceRef source;
}

class RepoFacts {
  const RepoFacts({
    required this.jdkMajor,
    required this.ndkVersion,
    required this.ndkHome,
    required this.ndkRelease,
    required this.clangDriftGuardPattern,
    required this.pubCachePath,
    required this.checkoutPath,
    required this.flutterVersion,
    required this.signingFingerprint,
    required this.abiCodes,
    required this.abiVersionCodeMultiplier,
    required this.gradleDistributionVersion,
    required this.buildToolsVersion,
  });

  final SourceFact<int> jdkMajor;
  final SourceFact<String> ndkVersion;
  final SourceFact<String> ndkHome;
  final SourceFact<String>? ndkRelease;
  final SourceFact<String> clangDriftGuardPattern;
  final SourceFact<String> pubCachePath;
  final SourceFact<String> checkoutPath;
  final SourceFact<String> flutterVersion;
  final SourceFact<String> signingFingerprint;
  final SourceFact<Map<String, int>> abiCodes;
  final SourceFact<int> abiVersionCodeMultiplier;
  final SourceFact<String> gradleDistributionVersion;
  final SourceFact<String>? buildToolsVersion;
}

class RecipeHints {
  const RecipeHints({
    this.flutterVersionFileReference,
    this.literalFlutterVersion,
    this.ndk,
    this.flutterVersionFileReferences = const [],
    this.literalFlutterVersions = const [],
    this.ndkHints = const [],
  });

  final SourceFact<String>? flutterVersionFileReference;
  final SourceFact<String>? literalFlutterVersion;
  final SourceFact<String>? ndk;
  final List<SourceFact<String>> flutterVersionFileReferences;
  final List<SourceFact<String>> literalFlutterVersions;
  final List<SourceFact<String>> ndkHints;

  bool get referencesFlutterVersionFile =>
      flutterVersionFileReference != null ||
      flutterVersionFileReferences.isNotEmpty;

  List<SourceFact<String>> get allLiteralFlutterVersions =>
      literalFlutterVersions.isNotEmpty
      ? literalFlutterVersions
      : [?literalFlutterVersion];

  List<SourceFact<String>> get allNdkHints =>
      ndkHints.isNotEmpty ? ndkHints : [?ndk];
}

String _requireFile(RepoFileReader read, String path) {
  final text = read(path);
  if (text == null) {
    throw FormatException('missing repo source file $path');
  }
  return text;
}

List<String> _lines(String text) => text.split(RegExp(r'\r?\n'));

bool _isComment(String line) => line.trimLeft().startsWith('#');

({RegExpMatch match, int line}) _requireMatch(
  List<String> lines,
  RegExp pattern,
  String fact,
  String path,
) {
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    if (_isComment(line)) continue;
    final match = pattern.firstMatch(line);
    if (match != null) return (match: match, line: index + 1);
  }
  throw FormatException('cannot read $fact from $path');
}

RepoFacts extractRepoFacts(RepoFileReader read) {
  final releaseWorkflow = _requireFile(read, releaseWorkflowPath);
  final workflowLines = _lines(releaseWorkflow);

  final jdkMatch = _requireMatch(
    workflowLines,
    RegExp(r'''java-version\s*:\s*['"]?(\d+)['"]?'''),
    'JDK major',
    releaseWorkflowPath,
  );
  final jdkMajor = SourceFact(
    int.parse(jdkMatch.match.group(1)!),
    SourceRef(releaseWorkflowPath, jdkMatch.line),
  );

  final ndkMatch = _requireMatch(
    workflowLines,
    RegExp(r'\bndk;([0-9]+(?:\.[0-9]+)+)'),
    'NDK version',
    releaseWorkflowPath,
  );
  final ndkVersion = SourceFact(
    ndkMatch.match.group(1)!,
    SourceRef(releaseWorkflowPath, ndkMatch.line),
  );

  final ndkHomeMatch = _requireMatch(
    workflowLines,
    RegExp(r'''ANDROID_NDK_HOME=([^\s"'\\]+)'''),
    'ANDROID_NDK_HOME',
    releaseWorkflowPath,
  );
  final ndkHome = SourceFact(
    ndkHomeMatch.match.group(1)!,
    SourceRef(releaseWorkflowPath, ndkHomeMatch.line),
  );
  if (!ndkHome.value.endsWith('/ndk/${ndkVersion.value}')) {
    throw FormatException(
      'ANDROID_NDK_HOME in $releaseWorkflowPath (${ndkHome.value}) does not '
      'point at NDK ${ndkVersion.value}',
    );
  }

  final ndkRelease = _optionalMatch(
    workflowLines,
    RegExp(r'\bNDK\s*\((r\d+[a-z]?)\)'),
  );
  final ndkReleaseFact = ndkRelease == null
      ? null
      : SourceFact(
          ndkRelease.match.group(1)!,
          SourceRef(releaseWorkflowPath, ndkRelease.line),
        );

  final clangMatch = _requireMatch(
    workflowLines,
    RegExp(r'''(?:"|')(clang version [^"']+)(?:"|')'''),
    'clang drift-guard pattern',
    releaseWorkflowPath,
  );
  final clangDriftGuardPattern = SourceFact(
    clangMatch.match.group(1)!,
    SourceRef(releaseWorkflowPath, clangMatch.line),
  );

  final pubCacheMatch = _requireMatch(
    workflowLines,
    RegExp(r'^\s*PUB_CACHE:\s*(\S+)'),
    'PUB_CACHE',
    releaseWorkflowPath,
  );
  final pubCacheValue = pubCacheMatch.match.group(1)!;
  if (!pubCacheValue.endsWith('/.pub-cache')) {
    throw FormatException(
      'PUB_CACHE in $releaseWorkflowPath must end with /.pub-cache',
    );
  }
  final pubCacheSource = SourceRef(releaseWorkflowPath, pubCacheMatch.line);
  final pubCachePath = SourceFact(pubCacheValue, pubCacheSource);
  final checkoutPath = SourceFact(
    pubCacheValue.substring(0, pubCacheValue.length - '/.pub-cache'.length),
    pubCacheSource,
  );

  final flutterVersion = _readFlutterVersion(
    _requireFile(read, flutterVersionPath),
  );
  final signingFingerprint = _readSigningFingerprint(
    _requireFile(read, releaseFingerprintPath),
  );

  final buildGradle = _requireFile(read, androidBuildGradlePath);
  final buildLines = _lines(buildGradle);
  final abiMapMatch = _requireMatch(
    buildLines,
    RegExp(r'val\s+abiCodes\s*=\s*mapOf\((.*)\)'),
    'abiCodes map',
    androidBuildGradlePath,
  );
  final abis = <String, int>{};
  final body = abiMapMatch.match.group(1)!.trim();
  if (body.isEmpty) {
    throw FormatException('abiCodes map in $androidBuildGradlePath is empty');
  }
  for (final rawEntry in body.split(',')) {
    final entry = rawEntry.trim();
    final match = RegExp(r'^"([^"]+)"\s+to\s+(\d+)$').firstMatch(entry);
    if (match == null) {
      throw FormatException(
        'malformed abiCodes entry "$entry" in $androidBuildGradlePath',
      );
    }
    abis[match.group(1)!] = int.parse(match.group(2)!);
  }
  final abiCodes = SourceFact(
    abis,
    SourceRef(androidBuildGradlePath, abiMapMatch.line),
  );

  final multiplierMatch = _requireMatch(
    buildLines,
    RegExp(r'versionCodeOverride\s*=.*\*\s*(\d+)\s*\+'),
    'split versionCode override',
    androidBuildGradlePath,
  );
  final abiVersionCodeMultiplier = SourceFact(
    int.parse(multiplierMatch.match.group(1)!),
    SourceRef(androidBuildGradlePath, multiplierMatch.line),
  );
  final maxAbiCode = abis.values.reduce((a, b) => a > b ? a : b);
  if (abiVersionCodeMultiplier.value <= maxAbiCode) {
    throw FormatException(
      'split versionCode multiplier ${abiVersionCodeMultiplier.value} in '
      '$androidBuildGradlePath must exceed the largest abiCodes value '
      '$maxAbiCode',
    );
  }

  final buildToolsMatch = _optionalMatch(
    buildLines,
    RegExp(r'''^\s*buildToolsVersion\s*=\s*["']([^"']+)["']'''),
  );
  final buildToolsVersion = buildToolsMatch == null
      ? null
      : SourceFact(
          buildToolsMatch.match.group(1)!,
          SourceRef(androidBuildGradlePath, buildToolsMatch.line),
        );

  final wrapper = _requireFile(read, gradleWrapperPropertiesPath);
  final wrapperMatch = _requireMatch(
    _lines(wrapper),
    RegExp(r'gradle-([0-9]+(?:\.[0-9]+)+)-(?:all|bin)\.zip'),
    'Gradle distribution version',
    gradleWrapperPropertiesPath,
  );
  final gradleDistributionVersion = SourceFact(
    wrapperMatch.match.group(1)!,
    SourceRef(gradleWrapperPropertiesPath, wrapperMatch.line),
  );

  return RepoFacts(
    jdkMajor: jdkMajor,
    ndkVersion: ndkVersion,
    ndkHome: ndkHome,
    ndkRelease: ndkReleaseFact,
    clangDriftGuardPattern: clangDriftGuardPattern,
    pubCachePath: pubCachePath,
    checkoutPath: checkoutPath,
    flutterVersion: flutterVersion,
    signingFingerprint: signingFingerprint,
    abiCodes: abiCodes,
    abiVersionCodeMultiplier: abiVersionCodeMultiplier,
    gradleDistributionVersion: gradleDistributionVersion,
    buildToolsVersion: buildToolsVersion,
  );
}

({RegExpMatch match, int line})? _optionalMatch(
  List<String> lines,
  RegExp pattern,
) {
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    if (_isComment(line)) continue;
    final match = pattern.firstMatch(line);
    if (match != null) return (match: match, line: index + 1);
  }
  return null;
}

SourceFact<String> _readFlutterVersion(String content) {
  final lines = content.split('\n');
  if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
  String? pinned;
  var pinnedLine = 0;
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    if (line.startsWith('#')) continue;
    pinned = line;
    pinnedLine = index + 1;
  }
  if (pinned == null || pinned.isEmpty) {
    throw const FormatException(
      'tool/flutter-version has no non-comment version line',
    );
  }
  if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(pinned)) {
    throw FormatException(
      'tool/flutter-version pins "$pinned", expected a bare X.Y.Z version',
    );
  }
  return SourceFact(pinned, SourceRef(flutterVersionPath, pinnedLine));
}

SourceFact<String> _readSigningFingerprint(String content) {
  final lines = _lines(content);
  for (var index = lines.length - 1; index >= 0; index--) {
    final line = lines[index];
    if (line.trim().isEmpty || _isComment(line)) continue;
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(line)) {
      throw FormatException(
        'tool/release_fingerprint.txt line ${index + 1} is not a '
        '64-character lowercase hex SHA-256 fingerprint',
      );
    }
    return SourceFact(line, SourceRef(releaseFingerprintPath, index + 1));
  }
  throw const FormatException(
    'tool/release_fingerprint.txt has no non-comment fingerprint line',
  );
}

RecipeHints extractRecipeHints(
  String metadataYaml, {
  String path = fdroiddataRecipePath,
  RecipeFacts? recipeFacts,
}) {
  final facts = recipeFacts ?? extractRecipeFacts(metadataYaml);
  SourceFact<String> fact(RecipeTextFact occurrence) =>
      SourceFact(occurrence.value, SourceRef(path, occurrence.line));
  final versionFileReferences = [
    for (final occurrence in facts.flutterVersionFileReferences)
      fact(occurrence),
  ];
  final literalFlutterVersions = [
    for (final occurrence in facts.literalFlutterVersions) fact(occurrence),
  ];
  final ndkHints = [for (final occurrence in facts.ndkHints) fact(occurrence)];

  return RecipeHints(
    flutterVersionFileReference: versionFileReferences.isEmpty
        ? null
        : versionFileReferences.first,
    literalFlutterVersion: literalFlutterVersions.isEmpty
        ? null
        : literalFlutterVersions.first,
    ndk: ndkHints.isEmpty ? null : ndkHints.first,
    flutterVersionFileReferences: versionFileReferences,
    literalFlutterVersions: literalFlutterVersions,
    ndkHints: ndkHints,
  );
}
