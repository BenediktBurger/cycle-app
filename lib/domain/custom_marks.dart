// Lenient decoding of the `custom_marks` JSON shape: a label-keyed object
// (`{"Kategorie": ["Eintrag", …]}`, see lib/db/tables.dart). Malformed input
// collapses to the empty map so corrupt data can never throw at a read
// boundary.

import 'dart:convert';

/// Validates an already-decoded `custom_marks` value.
///
/// Lenient like the shared `tryParse*` field helpers: any malformed shape —
/// not an object, a non-list value, a list with a non-string member —
/// collapses to the empty map, so corrupt data can never throw at a read
/// boundary.
Map<String, List<String>> customMarksFromDecoded(Object? decoded) {
  if (decoded is! Map) return const {};
  final marks = <String, List<String>>{};
  for (final entry in decoded.entries) {
    final items = entry.value;
    if (entry.key is! String ||
        items is! List ||
        items.any((item) => item is! String)) {
      return const {};
    }
    marks[entry.key as String] = List<String>.from(items);
  }
  return marks;
}

/// Decodes the stored `custom_marks` JSON column into the domain map.
/// Null/empty and undecodable input collapse through
/// [customMarksFromDecoded] to the empty map.
Map<String, List<String>> tryParseCustomMarks(String? raw) {
  if (raw == null || raw.isEmpty) return const {};
  try {
    return customMarksFromDecoded(jsonDecode(raw));
  } on FormatException {
    return const {};
  }
}
