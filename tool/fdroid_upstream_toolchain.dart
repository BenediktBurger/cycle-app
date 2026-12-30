// Upstream buildserver toolchain selection extraction for the F-Droid
// upstream-drift checker.

import 'fdroid_repo_facts.dart';
import 'fdroid_upstream_pin.dart';

class ToolchainSelection {
  const ToolchainSelection({
    this.explicitValue,
    this.explicitValues = const [],
    this.explicitSource,
    this.implicitDescription,
    this.implicitSource,
  });

  final String? explicitValue;
  final List<String> explicitValues;
  final SourceRef? explicitSource;
  final String? implicitDescription;
  final SourceRef? implicitSource;

  bool get isExplicit => explicitValue != null || explicitValues.isNotEmpty;
  bool get isImplicit => implicitDescription != null;

  List<String> get explicitEntries =>
      explicitValues.isNotEmpty ? explicitValues : [?explicitValue];
}

class UpstreamToolchainFacts {
  const UpstreamToolchainFacts({
    required this.jdk,
    required this.ndk,
    required this.gradle,
    required this.buildTools,
    required this.clang,
  });

  final ToolchainSelection jdk;
  final ToolchainSelection ndk;
  final ToolchainSelection gradle;
  final ToolchainSelection buildTools;
  final ToolchainSelection clang;
}

({RegExpMatch match, int line})? _firstMatchInLines(
  List<String> lines,
  RegExp pattern, {
  bool skipComments = true,
}) {
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    if (skipComments && line.trimLeft().startsWith('#')) continue;
    final match = pattern.firstMatch(line);
    if (match != null) return (match: match, line: index + 1);
  }
  return null;
}

({int line, String text})? _firstLineContaining(String content, String needle) {
  final lines = content.split(RegExp(r'\r?\n'));
  for (var index = 0; index < lines.length; index++) {
    if (lines[index].contains(needle)) {
      return (line: index + 1, text: lines[index]);
    }
  }
  return null;
}

final _instructionPattern = RegExp(r'^\s*([A-Za-z]+)\b');
final _tokenPattern = RegExp(r'\S+');
const _shellCommandSeparators = {'&&', '||', ';', '|', '&'};

class _DockerfileToken {
  const _DockerfileToken(this.value, this.line);

  final String value;
  final int line;
}

List<List<({String text, int line})>> _logicalDockerfileCommands(
  String dockerfile,
) {
  final lines = dockerfile.split(RegExp(r'\r?\n'));
  final commands = <List<({String text, int line})>>[];
  var current = <({String text, int line})>[];
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    if (line.trimLeft().startsWith('#')) continue;
    final trimmedRight = line.trimRight();
    final continues = trimmedRight.endsWith('\\');
    final text = continues
        ? trimmedRight.substring(0, trimmedRight.length - 1).trim()
        : line.trim();
    current.add((text: text, line: index + 1));
    if (!continues) {
      commands.add(current);
      current = [];
    }
  }
  if (current.isNotEmpty) commands.add(current);
  return commands;
}

List<_DockerfileToken> _tokenizeCommand(
  List<({String text, int line})> command,
) => [
  for (final segment in command)
    for (final match in _tokenPattern.allMatches(segment.text))
      _DockerfileToken(match.group(0)!, segment.line),
];

List<String> _tokensAfterScript(
  List<_DockerfileToken> tokens,
  int scriptIndex,
) {
  final result = <String>[];
  for (final token in tokens.skip(scriptIndex + 1)) {
    final value = token.value;
    if (value.isEmpty || value == '\\') continue;
    if (value.startsWith('#') || _shellCommandSeparators.contains(value)) {
      break;
    }
    result.add(value.replaceAll(RegExp(r'''^["']|["']$'''), ''));
  }
  return result;
}

({int line, List<String> tokens})? _findScriptCall(
  String dockerfile,
  String script,
) {
  ({int line, List<String> tokens})? fallback;
  for (final command in _logicalDockerfileCommands(dockerfile)) {
    final tokens = _tokenizeCommand(command);
    if (tokens.isEmpty) continue;
    final instruction = _instructionPattern
        .firstMatch(command.first.text)
        ?.group(1)
        ?.toUpperCase();
    if (instruction == 'COPY') continue;
    final scriptIndex = tokens.indexWhere(
      (token) => token.value.endsWith(script),
    );
    if (scriptIndex < 0) continue;
    final call = (
      line: tokens[scriptIndex].line,
      tokens: _tokensAfterScript(tokens, scriptIndex),
    );
    if (call.tokens.isNotEmpty) return call;
    fallback ??= call;
  }
  return fallback;
}

ToolchainSelection _extractJdk(
  String? provisionAptGetInstall, {
  required String path,
}) {
  if (provisionAptGetInstall == null) return const ToolchainSelection();
  final lines = provisionAptGetInstall.split(RegExp(r'\r?\n'));
  final explicit = _firstMatchInLines(
    lines,
    RegExp(r'\bopenjdk-(\d+)-(?:jdk|jre)(?:-headless)?\b'),
  );
  if (explicit != null) {
    return ToolchainSelection(
      explicitValue: explicit.match.group(1)!,
      explicitSource: SourceRef(path, explicit.line),
    );
  }
  final implicit = _firstMatchInLines(
    lines,
    RegExp(r'\b(default-jdk(?:-headless)?)\b'),
  );
  if (implicit != null) {
    return ToolchainSelection(
      implicitDescription:
          '`${implicit.match.group(1)!}` selects Debian trixie\'s default '
          'Java (no literal version)',
      implicitSource: SourceRef(path, implicit.line),
    );
  }
  throw FormatException('no JDK package selection in $path');
}

ToolchainSelection _extractNdk({
  required String? dockerfile,
  required String? provisionAndroidNdk,
}) {
  if (dockerfile == null) return const ToolchainSelection();
  const path = '$fdroidserverPath/Dockerfile';
  final call = _findScriptCall(dockerfile, 'provision-android-ndk');
  if (call == null) {
    throw const FormatException(
      'no provision-android-ndk call in buildserver/Dockerfile',
    );
  }
  final versions = call.tokens.length > 1
      ? call.tokens.sublist(1)
      : const <String>[];
  if (versions.isNotEmpty) {
    return ToolchainSelection(
      explicitValue: versions.join(' '),
      explicitValues: versions,
      explicitSource: SourceRef(path, call.line),
    );
  }
  return ToolchainSelection(
    implicitDescription:
        'provision-android-ndk is called without a version; the NDK is '
        'installed on demand by Flutter/Gradle',
    implicitSource: SourceRef(path, call.line),
  );
}

ToolchainSelection _extractGradle(String? provisionGradle) {
  if (provisionGradle == null) return const ToolchainSelection();
  const path = '$fdroidserverPath/provision-gradle';
  final lines = provisionGradle.split(RegExp(r'\r?\n'));
  final explicit = _firstMatchInLines(
    lines,
    RegExp(
      r'''GRADLE_VERSION\s*=\s*["']?([0-9]+(?:\.[0-9]+)+)'''
      r'''|gradle-([0-9]+(?:\.[0-9]+)+)-(?:all|bin)\.zip''',
    ),
  );
  if (explicit != null) {
    return ToolchainSelection(
      explicitValue: explicit.match.group(1) ?? explicit.match.group(2)!,
      explicitSource: SourceRef(path, explicit.line),
    );
  }
  final implicit = _firstMatchInLines(lines, RegExp(r'gradlew-fdroid'));
  if (implicit != null) {
    return ToolchainSelection(
      implicitDescription:
          'provision-gradle installs gradlew-fdroid and defers the Gradle '
          'distribution to the project wrapper',
      implicitSource: SourceRef(path, implicit.line),
    );
  }
  throw const FormatException(
    'no Gradle distribution selection in buildserver/provision-gradle',
  );
}

ToolchainSelection _extractBuildTools({
  required String? dockerfile,
  required String? provisionAndroidSdk,
}) {
  if (dockerfile == null) return const ToolchainSelection();
  const path = '$fdroidserverPath/Dockerfile';
  final call = _findScriptCall(dockerfile, 'provision-android-sdk');
  if (call == null) {
    throw const FormatException(
      'no provision-android-sdk call in buildserver/Dockerfile',
    );
  }
  final versions = <String>[];
  for (final token in call.tokens) {
    final match = RegExp(r'^build-tools;([0-9]+(?:\.[0-9]+)+)$')
        .firstMatch(token);
    if (match != null) versions.add(match.group(1)!);
  }
  if (versions.isNotEmpty) {
    return ToolchainSelection(
      explicitValue: versions.join(', '),
      explicitSource: SourceRef(path, call.line),
    );
  }
  if (call.tokens.isNotEmpty) {
    return ToolchainSelection(
      implicitDescription:
          'build-tools are auto-installed by Gradle (the Dockerfile sdkmanager '
          'arguments override the preinstall list)',
      implicitSource: SourceRef(path, call.line),
    );
  }
  if (provisionAndroidSdk != null) {
    const sdkPath = '$fdroidserverPath/provision-android-sdk';
    final marker = _firstLineContaining(
      provisionAndroidSdk,
      'newer build-tools',
    );
    if (marker != null) {
      return ToolchainSelection(
        implicitDescription:
            'build-tools are auto-installed by Gradle (provision-android-sdk '
            'only preinstalls old build-tools)',
        implicitSource: SourceRef(sdkPath, marker.line),
      );
    }
  }
  return ToolchainSelection(
    implicitDescription: 'build-tools are auto-installed by Gradle',
    implicitSource: SourceRef(path, call.line),
  );
}

ToolchainSelection _extractClang({
  required String? dockerfile,
  required String? provisionAndroidNdk,
}) {
  const path = '$fdroidserverPath/provision-android-ndk';
  if (provisionAndroidNdk != null) {
    final marker =
        _firstLineContaining(provisionAndroidNdk, 'NDK releases') ??
        _firstLineContaining(provisionAndroidNdk, 'missing NDK versions');
    return ToolchainSelection(
      implicitDescription: 'clang ships inside the NDK',
      implicitSource: SourceRef(path, marker?.line ?? 1),
    );
  }
  if (dockerfile != null) {
    return ToolchainSelection(
      implicitDescription: 'clang ships inside the NDK',
      implicitSource: const SourceRef('$fdroidserverPath/Dockerfile', 1),
    );
  }
  return const ToolchainSelection();
}

UpstreamToolchainFacts extractUpstreamToolchainFacts(
  Map<String, String> watchedFiles,
) {
  const dockerfilePath = '$fdroidserverPath/Dockerfile';
  const aptPath = '$fdroidserverPath/provision-apt-get-install';
  const sdkPath = '$fdroidserverPath/provision-android-sdk';
  const ndkPath = '$fdroidserverPath/provision-android-ndk';
  const gradlePath = '$fdroidserverPath/provision-gradle';
  final dockerfile = watchedFiles[dockerfilePath];
  return UpstreamToolchainFacts(
    jdk: _extractJdk(watchedFiles[aptPath], path: aptPath),
    ndk: _extractNdk(
      dockerfile: dockerfile,
      provisionAndroidNdk: watchedFiles[ndkPath],
    ),
    gradle: _extractGradle(watchedFiles[gradlePath]),
    buildTools: _extractBuildTools(
      dockerfile: dockerfile,
      provisionAndroidSdk: watchedFiles[sdkPath],
    ),
    clang: _extractClang(
      dockerfile: dockerfile,
      provisionAndroidNdk: watchedFiles[ndkPath],
    ),
  );
}
