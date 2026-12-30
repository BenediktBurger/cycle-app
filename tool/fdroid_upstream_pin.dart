// Upstream GitLab endpoints, response parsing and pin/snapshot models for the
// F-Droid upstream-drift checker.

import 'dart:convert';

import 'fdroid_repo_facts.dart';
import 'fdroid_upstream_recipe.dart';

const String fdroidserverProject = 'fdroid/fdroidserver';
const String fdroidserverPath = 'buildserver';
const String fdroiddataProject = 'fdroid/fdroiddata';
const String fdroiddataMetadataPath =
    'metadata/io.github.benediktburger.cycleapp.yml';
const String fdroidUpstreamPinPath = 'tool/fdroid_upstream_pin.json';
const String refreshPinCommand =
    'dart run tool/check_fdroid_upstream.dart --refresh-pin';

const List<String> fdroidserverWatchedFiles = [
  '$fdroidserverPath/Dockerfile',
  '$fdroidserverPath/provision-apt-get-install',
  '$fdroidserverPath/provision-android-sdk',
  '$fdroidserverPath/provision-android-ndk',
  '$fdroidserverPath/provision-gradle',
];

Uri _gitlabApi(String path, Map<String, String> query) =>
    Uri.parse('https://gitlab.com/api/v4/$path')
        .replace(queryParameters: query);

Uri fdroidserverCommitsUri() => _gitlabApi(
  'projects/${Uri.encodeComponent(fdroidserverProject)}/repository/commits',
  {'path': fdroidserverPath, 'ref_name': 'master', 'per_page': '1'},
);

Uri fdroidserverTreeUri([String ref = 'master']) => _gitlabApi(
  'projects/${Uri.encodeComponent(fdroidserverProject)}/repository/tree',
  {'path': fdroidserverPath, 'ref': ref, 'per_page': '100'},
);

Uri fdroidserverRawFileUri(String path, String ref) => _gitlabApi(
  'projects/${Uri.encodeComponent(fdroidserverProject)}/repository/files/'
  '${Uri.encodeComponent(path)}/raw',
  {'ref': ref},
);

Uri fdroiddataCommitsUri() => _gitlabApi(
  'projects/${Uri.encodeComponent(fdroiddataProject)}/repository/commits',
  {'path': fdroiddataMetadataPath, 'ref_name': 'master', 'per_page': '1'},
);

Uri fdroiddataMetadataUri() => fdroiddataMetadataUriAt('master');

Uri fdroiddataMetadataUriAt(String ref) => _gitlabApi(
  'projects/${Uri.encodeComponent(fdroiddataProject)}/repository/files/'
  '${Uri.encodeComponent(fdroiddataMetadataPath)}/raw',
  {'ref': ref},
);

String fdroidserverBlobUrl(String path, {required String ref, int? line}) {
  final fragment = line == null ? '' : '#L$line';
  return 'https://gitlab.com/$fdroidserverProject/-/blob/$ref/$path$fragment';
}

String fdroiddataMetadataBlobUrl({required String ref, int? line}) {
  final fragment = line == null ? '' : '#L$line';
  return 'https://gitlab.com/$fdroiddataProject/-/blob/$ref/'
      '$fdroiddataMetadataPath$fragment';
}

String gitlabCommitUrl(String project, String ref) =>
    'https://gitlab.com/$project/-/commit/$ref';

String gitlabCompareUrl(String project, String from, String to) =>
    'https://gitlab.com/$project/-/compare/$from...$to';

/// The I/O boundary: production code fetches GitLab over HTTP, tests inject
/// fixtures.
abstract class UpstreamFetcher {
  Future<String> fetchText(Uri uri);
}

class UpstreamFetchException implements Exception {
  UpstreamFetchException(this.uri, this.message);

  final Uri uri;
  final String message;

  @override
  String toString() => 'fetch failed for $uri: $message';
}

class UpstreamPin {
  const UpstreamPin({
    required this.fdroidserverCommit,
    required this.fdroidserverFiles,
    required this.fdroiddataCommit,
    required this.recipe,
  });

  final String fdroidserverCommit;
  final List<String> fdroidserverFiles;
  final String fdroiddataCommit;
  final RecipeFacts recipe;

  factory UpstreamPin.parse(String jsonText) {
    final decoded = _decodeJson(jsonText, 'pin file');
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('pin file must be a JSON object');
    }
    final server = _requireMap(decoded, 'fdroidserver', 'pin file');
    final data = _requireMap(decoded, 'fdroiddata', 'pin file');
    final recipe = _requireMap(decoded, 'recipe', 'pin file');
    final serverCommit = _requireString(server, 'commit', 'fdroidserver');
    return UpstreamPin(
      fdroidserverCommit: _requireCommitSha(
        serverCommit,
        'fdroidserver.commit',
      ),
      fdroidserverFiles: _requireStringList(server, 'files', 'fdroidserver'),
      fdroiddataCommit: _requireCommitSha(
        _requireString(data, 'commit', 'fdroiddata'),
        'fdroiddata.commit',
      ),
      recipe: _recipeFactsFromJson(recipe),
    );
  }

  Map<String, dynamic> toJson() => {
    'fdroidserver': {'commit': fdroidserverCommit, 'files': fdroidserverFiles},
    'fdroiddata': {'commit': fdroiddataCommit},
    'recipe': recipe.toJson(),
  };
}

class UpstreamSnapshot {
  const UpstreamSnapshot({
    required this.fdroidserverCommit,
    required this.fdroidserverFiles,
    required this.fdroiddataCommit,
    required this.recipe,
    this.recipeHints = const RecipeHints(
      flutterVersionFileReference: null,
      literalFlutterVersion: null,
      ndk: null,
    ),
  });

  final String fdroidserverCommit;
  final List<String> fdroidserverFiles;
  final String fdroiddataCommit;
  final RecipeFacts recipe;
  final RecipeHints recipeHints;
}

class WatchedFileState {
  const WatchedFileState({
    required this.path,
    this.pinnedContent,
    this.currentContent,
  });

  final String path;
  final String? pinnedContent;
  final String? currentContent;
}

final _commitSha = RegExp(r'^[0-9a-f]{40}$');

Object? _decodeJson(String body, String what) {
  try {
    return jsonDecode(body);
  } on FormatException catch (error) {
    throw FormatException('$what is not valid JSON: ${error.message}');
  }
}

Map<String, dynamic> _requireMap(
  Map<String, dynamic> parent,
  String key,
  String context,
) {
  final value = parent[key];
  if (value is! Map<String, dynamic>) {
    throw FormatException('$context.$key must be a JSON object');
  }
  return value;
}

String _requireString(Map<String, dynamic> parent, String key, String context) {
  final value = parent[key];
  if (value is! String) {
    throw FormatException('$context.$key must be a string');
  }
  return value;
}

String _requireCommitSha(String value, String label) {
  if (!_commitSha.hasMatch(value)) {
    throw FormatException('$label must be a 40-character lowercase hex SHA');
  }
  return value;
}

List<String> _requireStringList(
  Map<String, dynamic> parent,
  String key,
  String context,
) {
  final value = parent[key];
  if (value is! List) {
    throw FormatException('$context.$key must be a list of strings');
  }
  final strings = <String>[];
  for (final item in value) {
    if (item is! String) {
      throw FormatException('$context.$key must contain only strings');
    }
    strings.add(item);
  }
  return strings;
}

RecipeFacts _recipeFactsFromJson(Map<String, dynamic> json) {
  final buildsValue = json['builds'];
  if (buildsValue is! List) {
    throw const FormatException('recipe.builds must be a list');
  }
  final builds = <BuildRecipe>[];
  for (var index = 0; index < buildsValue.length; index++) {
    final entry = buildsValue[index];
    if (entry is! Map<String, dynamic>) {
      throw FormatException('recipe.builds[$index] must be a JSON object');
    }
    final versionCode = entry['versionCode'];
    if (versionCode is! int) {
      throw FormatException('recipe.builds[$index].versionCode must be an int');
    }
    final context = 'recipe.builds[$index]';
    builds.add(
      BuildRecipe(
        versionName: _requireString(entry, 'versionName', context),
        versionCode: versionCode,
        output: _requireString(entry, 'output', context),
        binary: _requireString(entry, 'binary', context),
      ),
    );
  }
  return RecipeFacts(
    autoUpdateMode: _requireString(json, 'autoUpdateMode', 'recipe'),
    updateCheckMode: _requireString(json, 'updateCheckMode', 'recipe'),
    allowedApkSigningKeys: _requireString(
      json,
      'allowedApkSigningKeys',
      'recipe',
    ),
    checkoutPath: _requireString(json, 'checkoutPath', 'recipe'),
    builds: builds,
  );
}

String parseLastCommitSha(String body) {
  final decoded = _decodeJson(body, 'GitLab commits response');
  if (decoded is! List) {
    throw const FormatException('GitLab commits response must be a JSON list');
  }
  if (decoded.isEmpty) {
    throw const FormatException(
      'GitLab commits response is empty; the watched path has no commits',
    );
  }
  final first = decoded.first;
  if (first is! Map<String, dynamic>) {
    throw const FormatException(
      'GitLab commits response entry is not an object',
    );
  }
  final id = first['id'];
  if (id is! String) {
    throw const FormatException('GitLab commits response has no string id');
  }
  return _requireCommitSha(id, 'GitLab commit id');
}

List<String> parseBuildserverFiles(String body) {
  final decoded = _decodeJson(body, 'GitLab tree response');
  if (decoded is! List) {
    throw const FormatException('GitLab tree response must be a JSON list');
  }
  final files = <String>[];
  for (final entry in decoded) {
    if (entry is! Map<String, dynamic> || entry['path'] is! String) {
      throw const FormatException(
        'GitLab tree response entry has no string path',
      );
    }
    files.add(entry['path'] as String);
  }
  return files;
}

Future<UpstreamSnapshot> fetchUpstream(UpstreamFetcher fetcher) async {
  final fdroidserverCommit = parseLastCommitSha(
    await fetcher.fetchText(fdroidserverCommitsUri()),
  );
  final fdroiddataCommit = parseLastCommitSha(
    await fetcher.fetchText(fdroiddataCommitsUri()),
  );
  final fdroidserverFiles = parseBuildserverFiles(
    await fetcher.fetchText(fdroidserverTreeUri(fdroidserverCommit)),
  );
  final metadata = await fetcher.fetchText(
    fdroiddataMetadataUriAt(fdroiddataCommit),
  );
  final recipe = extractRecipeFacts(metadata);
  return UpstreamSnapshot(
    fdroidserverCommit: fdroidserverCommit,
    fdroidserverFiles: fdroidserverFiles,
    fdroiddataCommit: fdroiddataCommit,
    recipe: recipe,
    recipeHints: extractRecipeHints(metadata, recipeFacts: recipe),
  );
}

Future<List<WatchedFileState>> fetchWatchedFiles({
  required UpstreamFetcher fetcher,
  required UpstreamPin pin,
  required UpstreamSnapshot upstream,
}) async {
  final pinnedFiles = pin.fdroidserverFiles.toSet();
  final currentFiles = upstream.fdroidserverFiles.toSet();
  final states = <WatchedFileState>[];
  for (final path in fdroidserverWatchedFiles) {
    final inPinned = pinnedFiles.contains(path);
    final inCurrent = currentFiles.contains(path);
    if (!inPinned && !inCurrent) continue;
    final pinnedContent = inPinned
        ? await fetcher.fetchText(
            fdroidserverRawFileUri(path, pin.fdroidserverCommit),
          )
        : null;
    final currentContent = inCurrent
        ? await fetcher.fetchText(
            fdroidserverRawFileUri(path, upstream.fdroidserverCommit),
          )
        : null;
    states.add(
      WatchedFileState(
        path: path,
        pinnedContent: pinnedContent,
        currentContent: currentContent,
      ),
    );
  }
  return states;
}
