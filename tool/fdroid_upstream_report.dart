// Drift-report findings, links, pin-refresh rendering and report output for
// the F-Droid upstream-drift checker.

import 'dart:convert';

import 'fdroid_upstream_pin.dart';
import 'fdroid_upstream_recipe.dart';

class FindingLink {
  const FindingLink(this.label, this.url);

  final String label;
  final String url;

  String get markdown => '[$label]($url)';
}

enum FindingCategory { drift, mechanicalMismatch, upstreamReview }

class Finding {
  const Finding({
    required this.message,
    required this.category,
    this.links = const [],
    this.localPointers = const [],
  });

  final String message;
  final FindingCategory category;
  final List<FindingLink> links;
  final List<String> localPointers;

  bool get isMechanicalMismatch =>
      category == FindingCategory.mechanicalMismatch;

  String get rendered {
    final buffer = StringBuffer(message);
    if (localPointers.isNotEmpty) {
      buffer.write(' (local: ${localPointers.map((p) => '`$p`').join(', ')})');
    }
    if (links.isNotEmpty) {
      buffer.write(' (${links.map((link) => link.markdown).join(', ')})');
    }
    return buffer.toString();
  }
}

class DriftReport {
  const DriftReport({
    required this.detailedFindings,
    this.reviewNotes = const [],
  });

  final List<Finding> detailedFindings;
  final List<Finding> reviewNotes;

  List<String> get findings => [
    for (final finding in detailedFindings) finding.rendered,
  ];

  List<Finding> get mechanicalMismatches => [
    for (final finding in detailedFindings)
      if (finding.isMechanicalMismatch) finding,
  ];

  bool get hasMechanicalMismatch => mechanicalMismatches.isNotEmpty;
  bool get hasDrift => detailedFindings.isNotEmpty;
}

/// Top-level recipe facts that [UpstreamPin.parse] requires; a refreshed pin
/// missing any of them would be unreadable.
List<String> missingPinnedRecipeFacts(RecipeFacts recipe) => [
  if (recipe.autoUpdateMode == null) 'AutoUpdateMode',
  if (recipe.updateCheckMode == null) 'UpdateCheckMode',
  if (recipe.allowedApkSigningKeys == null) 'AllowedAPKSigningKeys',
  if (recipe.checkoutPath == null) 'checkout path',
];

UpstreamPin refreshedPin(UpstreamPin pin, UpstreamSnapshot upstream) {
  final files = List<String>.of(upstream.fdroidserverFiles)..sort();
  return UpstreamPin(
    fdroidserverCommit: upstream.fdroidserverCommit,
    fdroidserverFiles: files,
    fdroiddataCommit: upstream.fdroiddataCommit,
    recipe: upstream.recipe,
  );
}

String encodeUpstreamPin(UpstreamPin pin) =>
    '${const JsonEncoder.withIndent('  ').convert(pin.toJson())}\n';

List<String> describePinChanges(UpstreamPin oldPin, UpstreamPin newPin) {
  final changes = <String>[];
  if (oldPin.fdroiddataCommit != newPin.fdroiddataCommit) {
    changes.add(
      'fdroiddata.commit: ${oldPin.fdroiddataCommit} -> '
      '${newPin.fdroiddataCommit}',
    );
  }
  if (oldPin.fdroidserverCommit != newPin.fdroidserverCommit) {
    changes.add(
      'fdroidserver.commit: ${oldPin.fdroidserverCommit} -> '
      '${newPin.fdroidserverCommit}',
    );
  }
  final oldFiles = oldPin.fdroidserverFiles.toSet();
  final newFiles = newPin.fdroidserverFiles.toSet();
  final removed = oldFiles.difference(newFiles).toList()..sort();
  final added = newFiles.difference(oldFiles).toList()..sort();
  if (removed.isNotEmpty) {
    changes.add('fdroidserver.files removed: ${removed.join(', ')}');
  }
  if (added.isNotEmpty) {
    changes.add('fdroidserver.files added: ${added.join(', ')}');
  }

  void compareField(String label, String? oldValue, String? newValue) {
    if (oldValue != newValue) {
      changes.add(
        'recipe $label: ${quotePinValue(oldValue)} -> '
        '${quotePinValue(newValue)}',
      );
    }
  }

  compareField(
    'AutoUpdateMode',
    oldPin.recipe.autoUpdateMode,
    newPin.recipe.autoUpdateMode,
  );
  compareField(
    'UpdateCheckMode',
    oldPin.recipe.updateCheckMode,
    newPin.recipe.updateCheckMode,
  );
  compareField(
    'AllowedAPKSigningKeys',
    oldPin.recipe.allowedApkSigningKeys,
    newPin.recipe.allowedApkSigningKeys,
  );
  compareField(
    'checkout path',
    oldPin.recipe.checkoutPath,
    newPin.recipe.checkoutPath,
  );
  final oldBuilds = {
    for (final build in oldPin.recipe.builds) build.versionCode: build,
  };
  final newBuilds = {
    for (final build in newPin.recipe.builds) build.versionCode: build,
  };
  for (final code in oldBuilds.keys) {
    if (!newBuilds.containsKey(code)) {
      changes.add('recipe build versionCode $code removed');
    }
  }
  for (final entry in newBuilds.entries) {
    final oldBuild = oldBuilds[entry.key];
    if (oldBuild == null) {
      changes.add(
        'recipe build versionCode ${entry.key} added '
        '(versionName ${quotePinValue(entry.value.versionName)})',
      );
      continue;
    }
    final build = entry.value;
    if (oldBuild.versionName != build.versionName) {
      changes.add(
        'recipe build versionCode ${entry.key} versionName: '
        '${quotePinValue(oldBuild.versionName)} -> '
        '${quotePinValue(build.versionName)}',
      );
    }
    if (oldBuild.output != build.output) {
      changes.add(
        'recipe build versionCode ${entry.key} output: '
        '${quotePinValue(oldBuild.output)} -> ${quotePinValue(build.output)}',
      );
    }
    if (oldBuild.binary != build.binary) {
      changes.add(
        'recipe build versionCode ${entry.key} binary: '
        '${quotePinValue(oldBuild.binary)} -> ${quotePinValue(build.binary)}',
      );
    }
  }
  return changes;
}

String quotePinValue(String? value) => value == null ? '<missing>' : '"$value"';

String renderDriftReport(DriftReport report) {
  final buffer = StringBuffer(
    'F-Droid upstream drift detected (${report.detailedFindings.length} '
    'finding(s)):',
  );
  for (final finding in report.detailedFindings) {
    buffer
      ..writeln()
      ..write('- ${finding.rendered}');
  }
  _writeReviewNotes(buffer, report.reviewNotes);
  buffer
    ..writeln()
    ..writeln()
    ..writeln('Review the upstream changes, then refresh the pin with:')
    ..writeln('  $refreshPinCommand');
  return buffer.toString();
}

String renderAlignedReport(UpstreamPin pin, {DriftReport? report}) {
  final buffer = StringBuffer('F-Droid upstream aligned with pin:')
    ..writeln()
    ..writeln('- fdroiddata metadata commit: ${pin.fdroiddataCommit}')
    ..writeln(
      '- fdroidserver $fdroidserverPath/ commit: ${pin.fdroidserverCommit}',
    )
    ..write('- recipe: ${pin.recipe.builds.length} build(s)');
  if (report != null) {
    _writeReviewNotes(buffer, report.reviewNotes);
  }
  buffer
    ..writeln()
    ..writeln()
    ..writeln('Refresh the pin after review with:')
    ..writeln('  $refreshPinCommand');
  return buffer.toString();
}

void _writeReviewNotes(StringBuffer buffer, List<Finding> reviewNotes) {
  if (reviewNotes.isEmpty) return;
  buffer
    ..writeln()
    ..writeln()
    ..writeln('Upstream review notes (informational, not drift):');
  for (final note in reviewNotes) {
    buffer
      ..writeln()
      ..write('- ${note.rendered}');
  }
}
