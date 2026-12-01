/// Enforces the import direction between the layers under `lib/`.
///
/// Run with `dart run tool/check_layering.dart`. Exits non-zero on a new
/// edge that points upward. Edges that existed when the rule landed are
/// listed in [_legacyEdges]; those may only be removed.
///
/// The rules are the module boundaries in AGENTS.md. A file directly under
/// `lib/` is the composition root (`providers.dart`, `main.dart`) and may
/// import any layer; layers must not import it.
library;

// ignore_for_file: avoid_print

import 'dart:io';

/// Layer -> layers it must not import.
const _forbidden = <String, Set<String>>{
  'domain': {'db', 'ui', 'pdf', 'platform', 'root', 'flutter', 'dart:ui'},
  'db': {'ui', 'pdf', 'root'},
  'pdf': {'db', 'platform', 'ui', 'root'},
  'platform': {'db', 'ui', 'pdf', 'root'},
  'ui': {'db'},
};

/// Known upward edges, as `from-file|target-layer`. Remove an entry when
/// the edge is gone; never add one for new code.
const _legacyEdges = <String>{
  'lib/ui/json_export.dart|db',
  'lib/ui/settings/web_storage_card.dart|db',
  'lib/ui/settings/export_import_card.dart|db',
  'lib/ui/settings/general_info_card.dart|db',
  'lib/ui/settings/pdf_export_card.dart|db',
  'lib/ui/settings/drip_import_card.dart|db',
  'lib/ui/measurement_method_dialog.dart|db',
  'lib/ui/diary.dart|db',
  'lib/pdf/cycle_pdf.dart|ui',
  'lib/pdf/pdf_curve.dart|ui',
};

final _directive = RegExp(
  r'''^[ \t]*(?:(?:import|export)[ \t]+\s*|part[ \t]+\s*(?:of[ \t]+\s*)?)(?=r?['"])''',
  multiLine: true,
);
final _identifierPart = RegExp(r'[A-Za-z0-9_$]');
final _scheme = RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*$');

const _flutterPackages = {
  'flutter',
  'flutter_localizations',
  'flutter_web_plugins',
  'flutter_test',
};

class Edge {
  const Edge(this.from, this.to, this.line);

  final String from;
  final String to;
  final int line;

  String get key => '$from|$to';
}

void main() {
  final edges = <Edge>[];
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    if (entity.path.endsWith('.g.dart') || entity.path.contains('/l10n/')) {
      continue;
    }
    edges.addAll(edgesIn(entity.path, entity.readAsLinesSync()));
  }

  final violations = violationsIn(edges);
  final stale = staleAllowancesIn(edges);

  for (final edge in violations) {
    stderr.writeln(
      'layering: ${edge.from}:${edge.line} imports '
      '${edge.to}, which points upward',
    );
  }
  for (final key in stale) {
    stderr.writeln(
      'layering: stale allowlist entry "$key" — the edge is '
      'gone, remove it from tool/check_layering.dart',
    );
  }
  if (violations.isEmpty && stale.isEmpty) {
    print('layering: ${edges.length} internal edges, all downward');
    return;
  }
  exitCode = 1;
}

/// The edges from one file, using [source] instead of disk for tests.
List<Edge> edgesIn(String fromPath, List<String> source) {
  final scanned = _stripComments(source.join('\n'));
  final result = <Edge>[];
  for (final match in _directive.allMatches(scanned.code)) {
    if (_insideString(match.start, scanned.strings)) continue;
    final end = _directiveEnd(scanned.code, match.end, scanned.strings);
    if (end == null) continue;
    final line =
        '\n'.allMatches(scanned.code.substring(0, match.start)).length + 1;
    for (final literal in scanned.strings) {
      if (literal.$1 < match.end || literal.$2 > end) continue;
      final uri = _literalText(scanned.code, literal);
      final target = resolveTarget(fromPath, uri);
      if (target == null) continue;
      result.add(Edge(fromPath, target, line));
    }
  }
  return result;
}

/// The offset of the `;` that ends the directive after [start], or null when
/// no terminator follows. Literal ranges are skipped so a `;` inside a URI
/// does not end the directive early.
int? _directiveEnd(String code, int start, List<(int, int)> strings) {
  var index = start;
  while (index < code.length) {
    final literal = _literalAt(index, strings);
    if (literal != null) {
      index = literal.$2;
      continue;
    }
    if (code[index] == ';') return index;
    index++;
  }
  return null;
}

(int, int)? _literalAt(int offset, List<(int, int)> strings) {
  for (final range in strings) {
    if (offset >= range.$1 && offset < range.$2) return range;
  }
  return null;
}

/// The content of the literal occupying [range], without its quotes and with
/// Dart escapes decoded; a raw literal keeps its content verbatim.
String _literalText(String code, (int, int) range) {
  final quote = code[range.$1];
  final triple = code.startsWith('$quote$quote$quote', range.$1);
  final width = triple ? 3 : 1;
  final start = range.$1 + width;
  final end = range.$2 - width;
  if (end < start) return '';
  final text = code.substring(start, end);
  return _isRawString(code, range.$1) ? text : _decodeEscapes(text);
}

const _simpleEscapes = <String, String>{
  'n': '\n',
  'r': '\r',
  't': '\t',
  'b': '\b',
  'f': '\f',
  'v': '\v',
};

/// Decodes Dart string escapes; a malformed escape keeps its backslash
/// instead of aborting the scan.
String _decodeEscapes(String text) {
  final out = StringBuffer();
  var index = 0;
  while (index < text.length) {
    final decoded = text[index] == r'\' && index + 1 < text.length
        ? _escapeAt(text, index)
        : null;
    if (decoded == null) {
      out.write(text[index]);
      index++;
      continue;
    }
    out.write(decoded.$1);
    index = decoded.$2;
  }
  return out.toString();
}

/// The character the escape at [index] denotes and the offset after it, or
/// null when the escape is malformed: a `\x` or `\u` sequence whose digits are
/// missing or out of range. Every other escape denotes the escaped character.
(String, int)? _escapeAt(String text, int index) {
  final char = text[index + 1];
  final simple = _simpleEscapes[char];
  if (simple != null) return (simple, index + 2);
  if (char == 'x') return _hexEscape(text, index + 2, 2);
  if (char == 'u') {
    if (text.startsWith('{', index + 2)) {
      final close = text.indexOf('}', index + 3);
      if (close == -1) return null;
      final hex = _hexEscape(text, index + 3, close - (index + 3));
      return hex == null ? null : (hex.$1, hex.$2 + 1);
    }
    return _hexEscape(text, index + 2, 4);
  }
  return (char, index + 2);
}

/// The code point spelled by [count] hex digits at [start] and the offset
/// after them, or null when the count is outside 1–6, the digits are missing,
/// or the value is out of Unicode.
(String, int)? _hexEscape(String text, int start, int count) {
  if (count < 1 || count > 6 || start + count > text.length) return null;
  var value = 0;
  for (var index = start; index < start + count; index++) {
    final digit = int.tryParse(text[index], radix: 16);
    if (digit == null) return null;
    value = value * 16 + digit;
  }
  if (value > 0x10FFFF) return null;
  return (String.fromCharCode(value), start + count);
}

/// The layer (or `flutter` / `dart:ui` / `root`) a directive points at, or
/// null when it stays inside the same layer or leaves the app.
String? resolveTarget(String fromPath, String uri) {
  // Dart's URI parser treats `\` as a path separator.
  uri = _lowercaseScheme(uri.replaceAll(r'\', '/'));
  String? path;
  if (uri.startsWith('package:')) {
    final segments = _packageSegments(uri);
    if (segments == null || segments.isEmpty) return null;
    final package = segments.first;
    if (package == 'cycle_app') {
      path = _appLibPath(segments);
    } else if (_flutterPackages.contains(package)) {
      return 'flutter';
    } else {
      return null;
    }
  } else if (uri == 'dart:ui') {
    return 'dart:ui';
  } else if (!uri.startsWith('dart:')) {
    path = _normalize('${_dirname(fromPath)}/$uri');
  }
  if (path == null || !path.startsWith('lib/')) return null;

  final parts = path.split('/');
  if (parts.length < 3) return 'root';
  return parts[1];
}

/// The percent-decoded, root-clamped path segments of a `package:` URI, or
/// null when the URI contains malformed escapes.
List<String>? _packageSegments(String uri) {
  try {
    return Uri.parse(uri).pathSegments;
  } on FormatException {
    return null;
  }
}

/// The `lib/` path of the app files named by the segments after the package
/// name, or null when the URI stops at the package root.
String? _appLibPath(List<String> segments) {
  final rest = segments.skip(1).where((part) => part.isNotEmpty).join('/');
  if (rest.isEmpty) return null;
  return _normalize('lib/$rest');
}

/// [uri] with only its scheme lowercased: schemes are case-insensitive, the
/// path is not.
String _lowercaseScheme(String uri) {
  final colon = uri.indexOf(':');
  if (colon == -1) return uri;
  final scheme = uri.substring(0, colon);
  if (!_scheme.hasMatch(scheme)) return uri;
  return '${scheme.toLowerCase()}${uri.substring(colon)}';
}

/// The layer that is the source of [path], or null for the composition root.
String? layerOf(String path) {
  final parts = path.split('/');
  if (parts.length < 3) return null;
  return parts[1];
}

bool _isViolation(Edge edge) {
  final source = layerOf(edge.from);
  if (source == null) return false;
  if (edge.to == source) return false;
  return _forbidden[source]?.contains(edge.to) ?? false;
}

/// The upward edges that are not in [allowed].
List<Edge> violationsIn(
  Iterable<Edge> edges, {
  Set<String> allowed = _legacyEdges,
}) => [
  for (final edge in edges)
    if (_isViolation(edge) && !allowed.contains(edge.key)) edge,
];

/// Allowlist entries whose edge is gone.
Set<String> staleAllowancesIn(
  Iterable<Edge> edges, {
  Set<String> allowed = _legacyEdges,
}) {
  final present = {
    for (final edge in edges)
      if (_isViolation(edge)) edge.key,
  };
  return {...allowed.difference(present)};
}

/// Blanks comments while preserving string literals, offsets, and line breaks.
_Scanned _stripComments(String source) {
  final code = StringBuffer();
  final strings = <(int, int)>[];
  var index = 0;
  var blockDepth = 0;

  while (index < source.length) {
    if (blockDepth > 0) {
      if (source.startsWith('/*', index)) {
        blockDepth++;
        code.write('  ');
        index += 2;
      } else if (source.startsWith('*/', index)) {
        blockDepth--;
        code.write('  ');
        index += 2;
      } else {
        code.write(source[index] == '\n' ? '\n' : ' ');
        index++;
      }
      continue;
    }

    if (source.startsWith('//', index)) {
      while (index < source.length && source[index] != '\n') {
        code.write(' ');
        index++;
      }
      continue;
    }

    if (source.startsWith('/*', index)) {
      blockDepth = 1;
      code.write('  ');
      index += 2;
      continue;
    }

    if (source[index] == "'" || source[index] == '"') {
      final end = _stringEnd(source, index);
      strings.add((index, end));
      code.write(source.substring(index, end));
      index = end;
      continue;
    }

    code.write(source[index]);
    index++;
  }

  return _Scanned(code.toString(), strings);
}

int _stringEnd(String source, int start) {
  final quote = source[start];
  final raw = _isRawString(source, start);
  final triple = source.startsWith('$quote$quote$quote', start);
  final delimiter = triple ? '$quote$quote$quote' : quote;
  var index = start + delimiter.length;

  while (index < source.length) {
    if (!raw && source[index] == r'\') {
      index += 2;
      continue;
    }
    if (!raw &&
        source[index] == r'$' &&
        index + 1 < source.length &&
        source[index + 1] == '{') {
      index = _interpolationEnd(source, index + 2);
      continue;
    }
    if (source.startsWith(delimiter, index)) {
      return index + delimiter.length;
    }
    index++;
  }
  return source.length;
}

/// The offset just past the `}` matching an interpolation opened before
/// [start], skipping nested braces, string literals, and comments so their
/// punctuation cannot close the interpolation early.
int _interpolationEnd(String source, int start) {
  var depth = 1;
  var index = start;
  while (index < source.length) {
    if (source.startsWith('//', index)) {
      while (index < source.length && source[index] != '\n') {
        index++;
      }
      continue;
    }
    if (source.startsWith('/*', index)) {
      var commentDepth = 1;
      index += 2;
      while (index < source.length && commentDepth > 0) {
        if (source.startsWith('/*', index)) {
          commentDepth++;
          index += 2;
        } else if (source.startsWith('*/', index)) {
          commentDepth--;
          index += 2;
        } else {
          index++;
        }
      }
      continue;
    }
    final char = source[index];
    if (char == "'" || char == '"') {
      index = _stringEnd(source, index);
      continue;
    }
    if (char == '{') {
      depth++;
    } else if (char == '}') {
      depth--;
      if (depth == 0) return index + 1;
    }
    index++;
  }
  return source.length;
}

bool _isRawString(String source, int quoteIndex) {
  if (quoteIndex == 0) return false;
  final prefix = source[quoteIndex - 1];
  if (prefix != 'r') return false;
  if (quoteIndex == 1) return true;
  return !_identifierPart.hasMatch(source[quoteIndex - 2]);
}

bool _insideString(int offset, List<(int, int)> strings) =>
    _literalAt(offset, strings) != null;

class _Scanned {
  const _Scanned(this.code, this.strings);

  final String code;
  final List<(int, int)> strings;
}

String _dirname(String path) {
  final slash = path.lastIndexOf('/');
  return slash == -1 ? '.' : path.substring(0, slash);
}

String _normalize(String path) {
  final out = <String>[];
  for (final part in path.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (out.isNotEmpty) out.removeLast();
      continue;
    }
    out.add(part);
  }
  return out.join('/');
}
