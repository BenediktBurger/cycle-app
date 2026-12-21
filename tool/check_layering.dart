/// Enforces the import direction between the layers under `lib/`.
///
/// Run with `dart run tool/check_layering.dart`. Exits non-zero on a new
/// edge that points upward. Edges that existed when the rule landed are
/// listed in [_legacyEdges]; those may only be removed.
///
/// The rules are the module boundaries in AGENTS.md. A file directly under
/// `lib/` and every file under `lib/providers/` belong to the composition root
/// (`main.dart`, `providers.dart`, `providers/settings.dart`) and may import
/// any layer; the layers that forbid the root in [_forbidden] must not import
/// it (`ui` is the exception).
library;

// ignore_for_file: avoid_print

import 'dart:convert';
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
  'lib/ui/settings/export_import_card.dart|db',
  'lib/ui/settings/general_info_card.dart|db',
  'lib/ui/settings/drip_import_card.dart|db',
  'lib/ui/measurement_method_dialog.dart|db',
  'lib/ui/diary.dart|db',
};

final _directive = RegExp(
  r'''^[ \t]*(?:(?:import|export)\s+|part\s+(?:of\s+)?)(?=r?['"])''',
  multiLine: true,
);
final _tripleFirstLine = RegExp(r'^[ \t]*(\r\n|\r|\n)');
final _identifierPart = RegExp(r'[A-Za-z0-9_$]');
final _scheme = RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*$');

const _flutterPackages = {
  'cupertino_ui',
  'flutter',
  'flutter_localizations',
  'flutter_web_plugins',
  'flutter_test',
  'material_ui',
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
    for (final uri in _directiveUris(
      scanned.code,
      match.end,
      end,
      scanned.strings,
    )) {
      final target = resolveTarget(fromPath, uri);
      if (target == null) continue;
      result.add(Edge(fromPath, target, line));
    }
  }
  return result;
}

/// The URI expressions of the directive in `code[start..end]`: the default
/// target, then each conditional target. Adjacent literals are one expression;
/// literals inside a condition are not targets.
List<String> _directiveUris(
  String code,
  int start,
  int end,
  List<(int, int)> strings,
) {
  final uris = <String>[];
  var index = _skipSpace(code, start, end);
  final first = _literalRun(code, index, end, strings);
  if (first == null) return uris;
  uris.add(first.uri);
  index = first.next;

  while (true) {
    if (!_keywordAt(code, index, 'if')) break;
    index = _skipSpace(code, index + 2, end);
    if (index >= end || code[index] != '(') break;
    final close = _conditionEnd(code, index, end, strings);
    if (close == null) break;
    index = _skipSpace(code, close, end);
    final run = _literalRun(code, index, end, strings);
    if (run == null) break;
    uris.add(run.uri);
    index = run.next;
  }
  return uris;
}

/// The value of the adjacent string literals starting at [start] and the offset
/// after them, or null when no literal starts there.
({String uri, int next})? _literalRun(
  String code,
  int start,
  int end,
  List<(int, int)> strings,
) {
  final buffer = StringBuffer();
  var index = start;
  var count = 0;
  while (true) {
    final literal = _literalStartingAt(code, index, strings);
    if (literal == null || literal.$2 > end) break;
    buffer.write(_literalText(code, literal));
    index = _skipSpace(code, literal.$2, end);
    count++;
  }
  if (count == 0) return null;
  return (uri: buffer.toString(), next: index);
}

/// The literal range that begins at [offset], allowing an `r` prefix.
(int, int)? _literalStartingAt(
  String code,
  int offset,
  List<(int, int)> strings,
) {
  final literal = _literalAt(offset, strings);
  if (literal != null && literal.$1 == offset) return literal;
  if (offset + 1 < code.length && code[offset] == 'r') {
    final prefixed = _literalAt(offset + 1, strings);
    if (prefixed != null && prefixed.$1 == offset + 1) return prefixed;
  }
  return null;
}

int _skipSpace(String code, int start, int end) {
  var index = start;
  while (index < end) {
    final char = code[index];
    if (char != ' ' && char != '\t' && char != '\r' && char != '\n') break;
    index++;
  }
  return index;
}

bool _keywordAt(String code, int index, String keyword) {
  if (!code.startsWith(keyword, index)) return false;
  final after = index + keyword.length;
  return after >= code.length || !_identifierPart.hasMatch(code[after]);
}

/// The offset just past the `)` matching the `(` at [start], skipping string
/// literals so their parentheses do not count.
int? _conditionEnd(String code, int start, int end, List<(int, int)> strings) {
  var depth = 0;
  var index = start;
  while (index < end) {
    final literal = _literalAt(index, strings);
    if (literal != null) {
      index = literal.$2;
      continue;
    }
    if (code[index] == '(') {
      depth++;
    } else if (code[index] == ')') {
      depth--;
      if (depth == 0) return index + 1;
    }
    index++;
  }
  return null;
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
  var text = code.substring(start, end);
  // A triple-quoted literal ignores a first line that is only whitespace;
  // the lexer never exposes that line to the URI.
  if (triple) text = text.replaceFirst(_tripleFirstLine, '');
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
/// null when it stays inside the same layer or leaves the app. A path anywhere
/// under `lib/providers/` resolves to the composition root.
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
    final decoded = _percentDecoded(uri);
    if (decoded == null) return null;
    path = _normalize('${_dirname(fromPath)}/$decoded');
  }
  if (path == null || !path.startsWith('lib/')) return null;

  final parts = path.split('/');
  if (parts.length < 3 || parts[1] == 'providers') return 'root';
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

/// [uri] with its percent-encoded bytes decoded the way the compiler decodes
/// an import path, or null when the decoded bytes are not valid UTF-8. A
/// malformed escape such as `%ZZ` or `%2` stays literal.
String? _percentDecoded(String uri) {
  final out = StringBuffer();
  var index = 0;
  while (index < uri.length) {
    if (uri[index] != '%') {
      out.write(uri[index]);
      index++;
      continue;
    }
    final bytes = <int>[];
    while (index < uri.length && uri[index] == '%') {
      final byte = _hexByte(uri, index + 1);
      if (byte == null) break;
      bytes.add(byte);
      index += 3;
    }
    if (bytes.isEmpty) {
      out.write('%');
      index++;
      continue;
    }
    try {
      out.write(utf8.decode(bytes));
    } on FormatException {
      return null;
    }
  }
  return out.toString();
}

int? _hexByte(String text, int start) {
  if (start + 1 >= text.length) return null;
  final high = _hexValue(text.codeUnitAt(start));
  final low = _hexValue(text.codeUnitAt(start + 1));
  if (high == null || low == null) return null;
  return high * 16 + low;
}

int? _hexValue(int codeUnit) {
  if (codeUnit >= 0x30 && codeUnit <= 0x39) return codeUnit - 0x30;
  if (codeUnit >= 0x41 && codeUnit <= 0x46) return codeUnit - 0x41 + 10;
  if (codeUnit >= 0x61 && codeUnit <= 0x66) return codeUnit - 0x61 + 10;
  return null;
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
