// Line-based metadata extractor for this recipe's specific keys, not a
// general YAML parser: top-level AutoUpdateMode, UpdateCheckMode and
// AllowedAPKSigningKeys, the Builds entries' versionName, versionCode,
// output and binary (also when the URL sits on the indented continuation
// line), the `export repo=` checkout path in the build commands, and the
// newest release's optional Flutter/NDK hints.

class RecipeTextFact {
  const RecipeTextFact(this.value, this.line);

  final String value;
  final int line;
}

class BuildRecipe {
  const BuildRecipe({
    required this.versionName,
    required this.versionCode,
    required this.output,
    required this.binary,
  });

  final String versionName;
  final int versionCode;
  final String output;
  final String binary;

  Map<String, dynamic> toJson() => {
    'versionName': versionName,
    'versionCode': versionCode,
    'output': output,
    'binary': binary,
  };
}

class RecipeFacts {
  const RecipeFacts({
    required this.autoUpdateMode,
    required this.updateCheckMode,
    required this.allowedApkSigningKeys,
    required this.checkoutPath,
    required this.builds,
    this.sourceLines = const {},
    this.flutterVersionFileReferences = const [],
    this.literalFlutterVersions = const [],
    this.ndkHints = const [],
    this.checkoutPaths = const [],
  });

  final String? autoUpdateMode;
  final String? updateCheckMode;
  final String? allowedApkSigningKeys;
  final String? checkoutPath;
  final List<BuildRecipe> builds;
  final Map<String, int> sourceLines;
  final List<RecipeTextFact> flutterVersionFileReferences;
  final List<RecipeTextFact> literalFlutterVersions;
  final List<RecipeTextFact> ndkHints;
  final List<RecipeTextFact> checkoutPaths;

  Map<String, dynamic> toJson() => {
    'autoUpdateMode': autoUpdateMode,
    'updateCheckMode': updateCheckMode,
    'allowedApkSigningKeys': allowedApkSigningKeys,
    'checkoutPath': checkoutPath,
    'builds': [for (final build in builds) build.toJson()],
  };
}

const _buildKeys = {'versionName', 'versionCode', 'output', 'binary'};

final _flutterVersionFilePattern = RegExp(r'\btool/flutter-version\b');
final _literalFlutterPatterns = [
  RegExp(r'''\bflutterVersion\s*=\s*["']?(\d+\.\d+\.\d+)["']?'''),
  RegExp(r'''checkout\s+-f\s+["']?(\d+\.\d+\.\d+)'''),
  RegExp(r'''\bflutter@(\d+\.\d+\.\d+)\b'''),
];
final _ndkPattern = RegExp(r'''^\s*ndk\s*:\s*["']?([^\s"'#]+)["']?''');
final _checkoutPathPattern = RegExp(r'\bexport\s+repo=([^\s]+)');

class _BuildDraft {
  final fields = <String, String>{};
  final fieldLines = <String, int>{};
  final flutterVersionFileReferences = <RecipeTextFact>[];
  final literalFlutterVersions = <RecipeTextFact>[];
  final ndkHints = <RecipeTextFact>[];
  final checkoutPaths = <RecipeTextFact>[];
}

String _stripQuotes(String value) {
  if (value.length < 2) return value;
  final first = value[0];
  final last = value[value.length - 1];
  if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
    return value.substring(1, value.length - 1);
  }
  return value;
}

List<String> _parseFlowList(String value) => [
  for (final part in value.substring(1, value.length - 1).split(','))
    if (part.trim().isNotEmpty) _stripQuotes(part.trim()),
];

String _decodeBuildField(String key, String value) =>
    key == 'versionName' ? _stripQuotes(value) : value;

List<int> _versionParts(String value) => [
  for (final part in value.split('.'))
    int.tryParse(RegExp(r'^\d+').stringMatch(part) ?? '') ?? 0,
];

int compareReleaseVersionNames(String a, String b) {
  final left = _versionParts(a);
  final right = _versionParts(b);
  final length = left.length > right.length ? left.length : right.length;
  for (var index = 0; index < length; index++) {
    final leftPart = index < left.length ? left[index] : 0;
    final rightPart = index < right.length ? right[index] : 0;
    if (leftPart != rightPart) return leftPart.compareTo(rightPart);
  }
  return a.compareTo(b);
}

void _collectBuildHints(_BuildDraft draft, String line, int lineNumber) {
  if (_flutterVersionFilePattern.hasMatch(line)) {
    draft.flutterVersionFileReferences.add(
      RecipeTextFact('tool/flutter-version', lineNumber),
    );
  }
  for (final pattern in _literalFlutterPatterns) {
    final match = pattern.firstMatch(line);
    if (match != null) {
      draft.literalFlutterVersions.add(
        RecipeTextFact(match.group(1)!, lineNumber),
      );
      break;
    }
  }
  final ndkMatch = _ndkPattern.firstMatch(line);
  if (ndkMatch != null) {
    draft.ndkHints.add(RecipeTextFact(ndkMatch.group(1)!, lineNumber));
  }
  for (final match in _checkoutPathPattern.allMatches(line)) {
    draft.checkoutPaths.add(
      RecipeTextFact(_stripQuotes(match.group(1)!), lineNumber),
    );
  }
}

RecipeFacts extractRecipeFacts(String yaml) {
  final lines = yaml.split(RegExp(r'\r?\n'));
  String? autoUpdateMode;
  String? updateCheckMode;
  String? allowedApkSigningKeys;
  final builds = <BuildRecipe>[];
  final drafts = <_BuildDraft>[];
  final sourceLines = <String, int>{};
  var inBuilds = false;
  _BuildDraft? currentDraft;
  var collectingSigningKeys = false;
  final signingKeyEntries = <String>[];

  void finishSigningKeys() {
    if (!collectingSigningKeys) return;
    if (signingKeyEntries.isNotEmpty) {
      allowedApkSigningKeys = signingKeyEntries.join(', ');
    }
    collectingSigningKeys = false;
    signingKeyEntries.clear();
  }

  void flushBuild() {
    final draft = currentDraft;
    if (draft == null) return;
    final current = draft.fields;
    final versionName = current['versionName'];
    final versionCode = int.tryParse(current['versionCode'] ?? '');
    final output = current['output'];
    if (versionName == null ||
        versionName.isEmpty ||
        versionCode == null ||
        output == null ||
        output.isEmpty) {
      throw FormatException(
        'Builds entry is missing versionName, versionCode or output '
        '(has: ${current.keys.join(', ')})',
      );
    }
    for (final entry in draft.fieldLines.entries) {
      sourceLines['build:$versionCode:${entry.key}'] = entry.value;
    }
    builds.add(
      BuildRecipe(
        versionName: versionName,
        versionCode: versionCode,
        output: output,
        binary: current['binary'] ?? '',
      ),
    );
    drafts.add(draft);
    currentDraft = null;
  }

  for (var index = 0; index < lines.length; index++) {
    final line = lines[index].trimRight();
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final indent = line.length - line.trimLeft().length;

    if (indent == 0) {
      flushBuild();
      finishSigningKeys();
      inBuilds = false;
      final colon = trimmed.indexOf(':');
      if (colon <= 0) continue;
      final key = trimmed.substring(0, colon);
      final value = trimmed.substring(colon + 1).trim();
      switch (key) {
        case 'Builds':
          inBuilds = true;
          sourceLines['builds'] = index + 1;
        case 'AutoUpdateMode':
          autoUpdateMode = value;
          sourceLines['autoUpdateMode'] = index + 1;
        case 'UpdateCheckMode':
          updateCheckMode = value;
          sourceLines['updateCheckMode'] = index + 1;
        case 'AllowedAPKSigningKeys':
          sourceLines['allowedApkSigningKeys'] = index + 1;
          if (value.isEmpty) {
            collectingSigningKeys = true;
          } else if (value.startsWith('[') && value.endsWith(']')) {
            final keys = _parseFlowList(value);
            if (keys.isNotEmpty) allowedApkSigningKeys = keys.join(', ');
          } else {
            allowedApkSigningKeys = _stripQuotes(value);
          }
      }
      continue;
    }

    if (collectingSigningKeys && trimmed.startsWith('- ')) {
      signingKeyEntries.add(_stripQuotes(trimmed.substring(2).trim()));
      continue;
    }

    if (inBuilds && indent == 2 && trimmed.startsWith('- ')) {
      flushBuild();
      final draft = _BuildDraft();
      currentDraft = draft;
      final remainder = trimmed.substring(2).trim();
      final colon = remainder.indexOf(':');
      if (colon <= 0) continue;
      final key = remainder.substring(0, colon).trim();
      if (_buildKeys.contains(key)) {
        final value = remainder.substring(colon + 1).trim();
        draft.fields[key] = _decodeBuildField(key, value);
        draft.fieldLines[key] = index + 1;
      }
      continue;
    }

    if (!inBuilds) continue;

    final draft = currentDraft;
    if (draft == null) continue;
    _collectBuildHints(draft, trimmed, index + 1);

    if (indent != 4) continue;
    final colon = trimmed.indexOf(':');
    if (colon <= 0) continue;
    final key = trimmed.substring(0, colon).trim();
    if (!_buildKeys.contains(key)) continue;
    var value = trimmed.substring(colon + 1).trim();
    if (value.isEmpty && key == 'binary') {
      for (var next = index + 1; next < lines.length; next++) {
        final candidate = lines[next];
        final candidateTrimmed = candidate.trim();
        if (candidateTrimmed.isEmpty) continue;
        final candidateIndent = candidate.length - candidate.trimLeft().length;
        if (candidateIndent <= indent) break;
        value = candidateTrimmed;
        break;
      }
    }
    draft.fields[key] = _decodeBuildField(key, value);
    draft.fieldLines[key] = index + 1;
  }
  flushBuild();
  finishSigningKeys();

  String? newestVersionName;
  for (final draft in drafts) {
    final versionName = draft.fields['versionName'];
    if (versionName == null) continue;
    if (newestVersionName == null ||
        compareReleaseVersionNames(versionName, newestVersionName) > 0) {
      newestVersionName = versionName;
    }
  }

  final flutterVersionFileReferences = <RecipeTextFact>[];
  final literalFlutterVersions = <RecipeTextFact>[];
  final ndkHints = <RecipeTextFact>[];
  final checkoutPaths = <RecipeTextFact>[];
  for (final draft in drafts) {
    if (draft.fields['versionName'] != newestVersionName) continue;
    flutterVersionFileReferences.addAll(draft.flutterVersionFileReferences);
    literalFlutterVersions.addAll(draft.literalFlutterVersions);
    ndkHints.addAll(draft.ndkHints);
    checkoutPaths.addAll(draft.checkoutPaths);
  }

  String? checkoutPath;
  if (checkoutPaths.isNotEmpty) {
    checkoutPath = checkoutPaths.first.value;
    sourceLines['checkoutPath'] = checkoutPaths.first.line;
  }

  if (builds.isEmpty &&
      autoUpdateMode == null &&
      updateCheckMode == null &&
      allowedApkSigningKeys == null) {
    throw const FormatException('metadata response contains no recipe facts');
  }
  return RecipeFacts(
    autoUpdateMode: autoUpdateMode,
    updateCheckMode: updateCheckMode,
    allowedApkSigningKeys: allowedApkSigningKeys,
    checkoutPath: checkoutPath,
    builds: builds,
    sourceLines: sourceLines,
    flutterVersionFileReferences: flutterVersionFileReferences,
    literalFlutterVersions: literalFlutterVersions,
    ndkHints: ndkHints,
    checkoutPaths: checkoutPaths,
  );
}
