// Pin comparison and repo-consistency checks for the F-Droid upstream-drift
// checker.

import 'fdroid_repo_facts.dart';
import 'fdroid_upstream_pin.dart';
import 'fdroid_upstream_recipe.dart';
import 'fdroid_upstream_report.dart';
import 'fdroid_upstream_toolchain.dart';

String? _abiFromOutput(String output) {
  final match = RegExp(r'app-([a-z0-9_-]+)-release\.apk$').firstMatch(output);
  return match?.group(1);
}

bool _ndkHintMatches(String hint, RepoFacts repoFacts) {
  if (hint.startsWith('r')) {
    return repoFacts.ndkRelease?.value == hint;
  }
  return repoFacts.ndkVersion.value == hint;
}

DriftReport compareToPin(
  UpstreamPin pin,
  UpstreamSnapshot upstream, {
  RepoFacts? repoFacts,
  List<WatchedFileState>? watchedFiles,
  UpstreamToolchainFacts? toolchainFacts,
}) {
  final findings = <Finding>[];
  final reviewNotes = <Finding>[];

  void addDrift(
    String message, {
    List<FindingLink> links = const [],
    List<String> pointers = const [],
  }) {
    findings.add(
      Finding(
        message: message,
        category: FindingCategory.drift,
        links: links,
        localPointers: pointers,
      ),
    );
  }

  void addMechanical(
    String message, {
    List<FindingLink> links = const [],
    List<String> pointers = const [],
  }) {
    findings.add(
      Finding(
        message: message,
        category: FindingCategory.mechanicalMismatch,
        links: links,
        localPointers: pointers,
      ),
    );
  }

  void addReview(
    String message, {
    List<FindingLink> links = const [],
    List<String> pointers = const [],
  }) {
    reviewNotes.add(
      Finding(
        message: message,
        category: FindingCategory.upstreamReview,
        links: links,
        localPointers: pointers,
      ),
    );
  }

  FindingLink metadataLink(int? line) => FindingLink(
    'metadata',
    fdroiddataMetadataBlobUrl(ref: upstream.fdroiddataCommit, line: line),
  );

  List<String> distinctPointers(Iterable<SourceRef> sources) {
    final seen = <String>{};
    return [
      for (final source in sources)
        if (seen.add(source.pointer)) source.pointer,
    ];
  }

  if (pin.fdroiddataCommit != upstream.fdroiddataCommit) {
    addDrift(
      'fdroiddata metadata commit ($fdroiddataMetadataPath): '
      'pinned ${pin.fdroiddataCommit}, current ${upstream.fdroiddataCommit}',
      links: [
        metadataLink(null),
        FindingLink(
          'fdroiddata commit',
          gitlabCommitUrl(fdroiddataProject, upstream.fdroiddataCommit),
        ),
        FindingLink(
          'fdroiddata compare',
          gitlabCompareUrl(
            fdroiddataProject,
            pin.fdroiddataCommit,
            upstream.fdroiddataCommit,
          ),
        ),
      ],
    );
  }
  if (pin.fdroidserverCommit != upstream.fdroidserverCommit) {
    addDrift(
      'fdroidserver $fdroidserverPath/ commit: '
      'pinned ${pin.fdroidserverCommit}, current ${upstream.fdroidserverCommit}',
      links: [
        FindingLink(
          'fdroidserver commit',
          gitlabCommitUrl(fdroidserverProject, upstream.fdroidserverCommit),
        ),
        FindingLink(
          'fdroidserver compare',
          gitlabCompareUrl(
            fdroidserverProject,
            pin.fdroidserverCommit,
            upstream.fdroidserverCommit,
          ),
        ),
      ],
    );
  }

  final pinnedFiles = pin.fdroidserverFiles.toSet();
  final currentFiles = upstream.fdroidserverFiles.toSet();
  final removedFiles = pinnedFiles.difference(currentFiles).toList()..sort();
  final addedFiles = currentFiles.difference(pinnedFiles).toList()..sort();
  final serverCompareLink = FindingLink(
    'fdroidserver compare',
    gitlabCompareUrl(
      fdroidserverProject,
      pin.fdroidserverCommit,
      upstream.fdroidserverCommit,
    ),
  );
  for (final path in removedFiles) {
    addDrift(
      'buildserver file removed upstream: $path',
      links: [
        FindingLink(
          'removed file',
          fdroidserverBlobUrl(path, ref: pin.fdroidserverCommit),
        ),
        serverCompareLink,
      ],
    );
  }
  for (final path in addedFiles) {
    addDrift(
      'buildserver file added upstream: $path',
      links: [
        FindingLink(
          'added file',
          fdroidserverBlobUrl(path, ref: upstream.fdroidserverCommit),
        ),
        serverCompareLink,
      ],
    );
  }

  if (watchedFiles != null) {
    for (final state in watchedFiles) {
      final pinnedContent = state.pinnedContent;
      final currentContent = state.currentContent;
      if (pinnedContent == null ||
          currentContent == null ||
          pinnedContent == currentContent) {
        continue;
      }
      addDrift(
        'buildserver file content changed upstream: ${state.path}',
        links: [
          FindingLink(
            'pinned file',
            fdroidserverBlobUrl(state.path, ref: pin.fdroidserverCommit),
          ),
          FindingLink(
            'current file',
            fdroidserverBlobUrl(state.path, ref: upstream.fdroidserverCommit),
          ),
          serverCompareLink,
        ],
      );
    }
  }

  void compareFact(
    String label,
    String? pinned,
    String? current, {
    String? sourceLineKey,
  }) {
    if (pinned != current) {
      final line = sourceLineKey == null
          ? null
          : upstream.recipe.sourceLines[sourceLineKey];
      addDrift(
        'recipe $label: pinned ${quotePinValue(pinned)}, current ${quotePinValue(current)}',
        links: [metadataLink(line)],
      );
    }
  }

  final expected = pin.recipe;
  final actual = upstream.recipe;
  compareFact(
    'AutoUpdateMode',
    expected.autoUpdateMode,
    actual.autoUpdateMode,
    sourceLineKey: 'autoUpdateMode',
  );
  compareFact(
    'UpdateCheckMode',
    expected.updateCheckMode,
    actual.updateCheckMode,
    sourceLineKey: 'updateCheckMode',
  );
  compareFact(
    'AllowedAPKSigningKeys',
    expected.allowedApkSigningKeys,
    actual.allowedApkSigningKeys,
    sourceLineKey: 'allowedApkSigningKeys',
  );
  compareFact(
    'checkout path',
    expected.checkoutPath,
    actual.checkoutPath,
    sourceLineKey: 'checkoutPath',
  );

  int? buildMetadataLine(String field) {
    for (final build in actual.builds) {
      final line = actual.sourceLines['build:${build.versionCode}:$field'];
      if (line != null) return line;
    }
    return actual.sourceLines['builds'];
  }

  final pinnedBuilds = {
    for (final build in expected.builds) build.versionCode: build,
  };
  final currentBuilds = {
    for (final build in actual.builds) build.versionCode: build,
  };
  final pinnedCodes = pinnedBuilds.keys.toList()..sort();
  final currentCodes = currentBuilds.keys.toList()..sort();

  for (final code in pinnedCodes) {
    final pinnedBuild = pinnedBuilds[code]!;
    final currentBuild = currentBuilds[code];
    if (currentBuild == null) {
      addDrift(
        'recipe build versionCode $code removed upstream '
        '(pinned versionName ${quotePinValue(pinnedBuild.versionName)}, '
        'output ${quotePinValue(pinnedBuild.output)})',
        links: [metadataLink(buildMetadataLine('versionName'))],
      );
      continue;
    }
    if (pinnedBuild.versionName != currentBuild.versionName) {
      addDrift(
        'recipe build versionCode $code versionName: '
        'pinned ${quotePinValue(pinnedBuild.versionName)}, '
        'current ${quotePinValue(currentBuild.versionName)}',
        links: [metadataLink(actual.sourceLines['build:$code:versionName'])],
      );
    }
    if (pinnedBuild.output != currentBuild.output) {
      addDrift(
        'recipe build versionCode $code output: '
        'pinned ${quotePinValue(pinnedBuild.output)}, '
        'current ${quotePinValue(currentBuild.output)}',
        links: [metadataLink(actual.sourceLines['build:$code:output'])],
      );
    }
    if (pinnedBuild.binary != currentBuild.binary) {
      addDrift(
        'recipe build versionCode $code binary: '
        'pinned ${quotePinValue(pinnedBuild.binary)}, '
        'current ${quotePinValue(currentBuild.binary)}',
        links: [metadataLink(actual.sourceLines['build:$code:binary'])],
      );
    }
  }

  for (final code in currentCodes) {
    if (pinnedBuilds.containsKey(code)) continue;
    final build = currentBuilds[code]!;
    addDrift(
      'recipe build versionCode $code added upstream '
      '(versionName ${quotePinValue(build.versionName)}, '
      'output ${quotePinValue(build.output)})',
      links: [metadataLink(actual.sourceLines['build:$code:versionName'])],
    );
  }

  if (repoFacts == null) {
    return DriftReport(detailedFindings: findings, reviewNotes: reviewNotes);
  }

  final toolchain =
      toolchainFacts ??
      extractUpstreamToolchainFacts({
        for (final state in watchedFiles ?? const <WatchedFileState>[])
          if (state.currentContent != null) state.path: state.currentContent!,
      });

  if (actual.allowedApkSigningKeys != repoFacts.signingFingerprint.value) {
    addMechanical(
      'recipe AllowedAPKSigningKeys ${quotePinValue(actual.allowedApkSigningKeys)} '
      'does not match $releaseFingerprintPath '
      '${quotePinValue(repoFacts.signingFingerprint.value)}',
      links: [metadataLink(actual.sourceLines['allowedApkSigningKeys'])],
      pointers: [repoFacts.signingFingerprint.source.pointer],
    );
  }

  final checkoutPathLines = <String, List<int?>>{};
  if (actual.checkoutPaths.isNotEmpty) {
    for (final occurrence in actual.checkoutPaths) {
      checkoutPathLines
          .putIfAbsent(occurrence.value, () => [])
          .add(occurrence.line);
    }
  } else if (actual.checkoutPath != null) {
    checkoutPathLines[actual.checkoutPath!] = [
      actual.sourceLines['checkoutPath'],
    ];
  }
  for (final entry in checkoutPathLines.entries) {
    if (entry.key == repoFacts.checkoutPath.value) continue;
    addMechanical(
      'recipe checkout path ${quotePinValue(entry.key)} does not match '
      'release workflow checkout path ${quotePinValue(repoFacts.checkoutPath.value)}',
      links: [for (final line in entry.value.toSet()) metadataLink(line)],
      pointers: distinctPointers([
        repoFacts.checkoutPath.source,
        repoFacts.pubCachePath.source,
      ]),
    );
  }

  String? newestVersionName;
  for (final build in actual.builds) {
    if (newestVersionName == null ||
        compareReleaseVersionNames(build.versionName, newestVersionName) > 0) {
      newestVersionName = build.versionName;
    }
  }
  final newestBuilds = [
    for (final build in actual.builds)
      if (build.versionName == newestVersionName) build,
  ];

  final recipeAbis = <String>{};
  final abisByVersion = <String, List<String>>{};
  final basesByVersion = <String, Set<int>>{};
  final multiplier = repoFacts.abiVersionCodeMultiplier.value;
  final abiCodes = repoFacts.abiCodes.value;
  for (final build in newestBuilds) {
    final abi = _abiFromOutput(build.output);
    if (abi == null) {
      throw FormatException(
        'cannot derive an ABI from recipe output ${quotePinValue(build.output)}',
      );
    }
    recipeAbis.add(abi);
    abisByVersion.putIfAbsent(build.versionName, () => []).add(abi);

    final abiCode = abiCodes[abi];
    if (abiCode == null) continue;
    if (build.versionCode % multiplier != abiCode) {
      addMechanical(
        'recipe build versionCode ${build.versionCode} for ABI $abi does not '
        'match Android ABI code $abiCode with multiplier $multiplier',
        links: [
          metadataLink(
            actual.sourceLines['build:${build.versionCode}:versionCode'],
          ),
        ],
        pointers: distinctPointers([
          repoFacts.abiCodes.source,
          repoFacts.abiVersionCodeMultiplier.source,
        ]),
      );
    } else {
      basesByVersion
          .putIfAbsent(build.versionName, () => {})
          .add(build.versionCode ~/ multiplier);
    }
  }
  final repoAbis = abiCodes.keys.toList()..sort();
  final sortedRecipeAbis = recipeAbis.toList()..sort();
  final abiLine = buildMetadataLine('output');
  if (sortedRecipeAbis.join(',') != repoAbis.join(',')) {
    addMechanical(
      'recipe build output ABIs [${sortedRecipeAbis.join(', ')}] do not match '
      'Android ABI map [${repoAbis.join(', ')}]',
      links: [metadataLink(abiLine)],
      pointers: [repoFacts.abiCodes.source.pointer],
    );
  }
  for (final entry in abisByVersion.entries) {
    final uniqueAbis = entry.value.toSet();
    if (entry.value.length != repoAbis.length ||
        uniqueAbis.length != repoAbis.length) {
      addMechanical(
        'recipe build count for versionName ${quotePinValue(entry.key)} is '
        '${entry.value.length}, Android ABI map has ${repoAbis.length}',
        links: [metadataLink(abiLine)],
        pointers: [repoFacts.abiCodes.source.pointer],
      );
    }
  }
  for (final entry in basesByVersion.entries) {
    if (entry.value.length <= 1) continue;
    addMechanical(
      'recipe build versionCodes for versionName ${quotePinValue(entry.key)} do not '
      'share one split versionCode base (multiplier $multiplier)',
      links: [metadataLink(actual.sourceLines['builds'])],
      pointers: distinctPointers([
        repoFacts.abiCodes.source,
        repoFacts.abiVersionCodeMultiplier.source,
      ]),
    );
  }

  final hints = upstream.recipeHints;
  final literalHints = hints.allLiteralFlutterVersions;
  if (literalHints.isNotEmpty) {
    final mismatches = <String, List<SourceFact<String>>>{};
    for (final literal in literalHints) {
      if (literal.value == repoFacts.flutterVersion.value) continue;
      mismatches.putIfAbsent(literal.value, () => []).add(literal);
    }
    for (final entry in mismatches.entries) {
      addMechanical(
        'recipe literal Flutter version ${quotePinValue(entry.key)} does not '
        'match $flutterVersionPath ${quotePinValue(repoFacts.flutterVersion.value)}',
        links: [
          for (final literal in entry.value) metadataLink(literal.source.line),
        ],
        pointers: [repoFacts.flutterVersion.source.pointer],
      );
    }
  } else if (!hints.referencesFlutterVersionFile) {
    addReview(
      'recipe neither parses tool/flutter-version nor pins a literal Flutter '
      'version; repo pins ${repoFacts.flutterVersion.value}',
      links: [metadataLink(null)],
      pointers: [repoFacts.flutterVersion.source.pointer],
    );
  }

  final ndkHints = hints.allNdkHints;
  final mismatchedNdkHints = <String, List<SourceFact<String>>>{};
  for (final hint in ndkHints) {
    if (_ndkHintMatches(hint.value, repoFacts)) continue;
    mismatchedNdkHints.putIfAbsent(hint.value, () => []).add(hint);
  }
  for (final entry in mismatchedNdkHints.entries) {
    final release = repoFacts.ndkRelease;
    addMechanical(
      'recipe ndk hint ${quotePinValue(entry.key)} does not match repo NDK pin '
      '${quotePinValue(repoFacts.ndkVersion.value)}'
      '${release == null ? '' : ' (${release.value})'}',
      links: [for (final hint in entry.value) metadataLink(hint.source.line)],
      pointers: distinctPointers([
        repoFacts.ndkVersion.source,
        if (release != null) release.source,
      ]),
    );
  }

  void compareExplicitToolchain({
    required String label,
    required ToolchainSelection selection,
    required String? repoValue,
    required String repoDescription,
    required List<SourceRef> repoSources,
    bool Function(String value)? matchesRepo,
  }) {
    if (!selection.isExplicit) return;
    final source = selection.explicitSource!;
    final link = FindingLink(
      '$label upstream',
      fdroidserverBlobUrl(
        source.path,
        ref: upstream.fdroidserverCommit,
        line: source.line,
      ),
    );
    final values = selection.explicitEntries;
    final display = selection.explicitValue ?? values.join(' ');
    if (repoValue == null) {
      addReview(
        'upstream $label literal ${quotePinValue(display)} has no repo pin to compare',
        links: [link],
      );
      return;
    }
    final aligned = matchesRepo != null
        ? values.any(matchesRepo)
        : values.length == 1 && values.single == repoValue;
    if (!aligned) {
      addMechanical(
        'upstream $label literal ${quotePinValue(display)} does not match '
        '$repoDescription ${quotePinValue(repoValue)}',
        links: [link],
        pointers: distinctPointers(repoSources),
      );
    }
  }

  void addImplicitToolchain({
    required String label,
    required ToolchainSelection selection,
    required String repoNote,
    required List<SourceRef> repoSources,
  }) {
    if (!selection.isImplicit) return;
    final source = selection.implicitSource!;
    addReview(
      'upstream $label selection is implicit: '
      '${selection.implicitDescription}; $repoNote',
      links: [
        FindingLink(
          '$label upstream',
          fdroidserverBlobUrl(
            source.path,
            ref: upstream.fdroidserverCommit,
            line: source.line,
          ),
        ),
      ],
      pointers: distinctPointers(repoSources),
    );
  }

  compareExplicitToolchain(
    label: 'JDK',
    selection: toolchain.jdk,
    repoValue: '${repoFacts.jdkMajor.value}',
    repoDescription: 'release workflow JDK',
    repoSources: [repoFacts.jdkMajor.source],
  );
  addImplicitToolchain(
    label: 'JDK',
    selection: toolchain.jdk,
    repoNote: 'repo pins JDK ${repoFacts.jdkMajor.value}',
    repoSources: [repoFacts.jdkMajor.source],
  );

  final ndkRelease = repoFacts.ndkRelease;
  compareExplicitToolchain(
    label: 'NDK',
    selection: toolchain.ndk,
    repoValue:
        '${repoFacts.ndkVersion.value}'
        '${ndkRelease == null ? '' : ' (${ndkRelease.value})'}',
    repoDescription: 'release workflow NDK',
    repoSources: [
      repoFacts.ndkVersion.source,
      if (ndkRelease != null) ndkRelease.source,
    ],
    matchesRepo: (value) => _ndkHintMatches(value, repoFacts),
  );
  addImplicitToolchain(
    label: 'NDK',
    selection: toolchain.ndk,
    repoNote:
        'repo pins NDK ${repoFacts.ndkVersion.value}'
        '${ndkRelease == null ? '' : ' (${ndkRelease.value})'}',
    repoSources: [
      repoFacts.ndkVersion.source,
      if (ndkRelease != null) ndkRelease.source,
    ],
  );

  compareExplicitToolchain(
    label: 'Gradle',
    selection: toolchain.gradle,
    repoValue: repoFacts.gradleDistributionVersion.value,
    repoDescription: 'Gradle wrapper distribution',
    repoSources: [repoFacts.gradleDistributionVersion.source],
  );
  addImplicitToolchain(
    label: 'Gradle',
    selection: toolchain.gradle,
    repoNote:
        'project wrapper pins Gradle '
        '${repoFacts.gradleDistributionVersion.value}',
    repoSources: [repoFacts.gradleDistributionVersion.source],
  );

  final buildTools = repoFacts.buildToolsVersion;
  compareExplicitToolchain(
    label: 'build-tools',
    selection: toolchain.buildTools,
    repoValue: buildTools?.value,
    repoDescription: 'Gradle build-tools pin',
    repoSources: [if (buildTools != null) buildTools.source],
  );
  addImplicitToolchain(
    label: 'build-tools',
    selection: toolchain.buildTools,
    repoNote: buildTools == null
        ? 'repo has no explicit build-tools pin'
        : 'repo pins build-tools ${buildTools.value}',
    repoSources: [if (buildTools != null) buildTools.source],
  );

  addImplicitToolchain(
    label: 'clang',
    selection: toolchain.clang,
    repoNote:
        'repo drift guard pins ${quotePinValue(repoFacts.clangDriftGuardPattern.value)}',
    repoSources: [repoFacts.clangDriftGuardPattern.source],
  );

  return DriftReport(detailedFindings: findings, reviewNotes: reviewNotes);
}
