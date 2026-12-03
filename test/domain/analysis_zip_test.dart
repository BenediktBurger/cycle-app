// ZIP packaging for the analysis export: store-only entries, UTF-8 text, deterministic bytes.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cycle_app/domain/converter/analysis_export.dart';
import 'package:cycle_app/domain/converter/zip_writer.dart';
import 'package:flutter_test/flutter_test.dart';

const analysisFileNames = [
  'entries.csv',
  'marks.csv',
  'custom-marks.csv',
  'methods.csv',
  'README.md',
];

final DateTime fixedTimestamp = DateTime.utc(2026, 3, 2, 7, 0);

String sampleDocument({String notes = 'Notiz'}) => jsonEncode({
  'schema_version': 6,
  'exported_at': '2026-03-02T07:00:00Z',
  'entries': [
    {
      'date': '2026-03-04',
      'bbt_c': 36.65,
      'notes': notes,
      'custom_marks': {
        'Sport': ['Joggen'],
      },
    },
  ],
  'marks': [
    {'entry_date': '2026-03-05', 'mark_type': 'cycleStart', 'author': 'user'},
  ],
  'methods': [
    {'date': '2026-03-01', 'method': 'vaginal', 'thermometer': 'Thermo A'},
  ],
});

Archive decodeZip(Uint8List bytes) =>
    ZipDecoder().decodeBytes(bytes, verify: true);

Uint8List fixedZip(AnalysisExport result) =>
    buildAnalysisZip(result, modifiedAt: fixedTimestamp);

Archive fixedArchive(AnalysisExport result) => decodeZip(fixedZip(result));

ArchiveFile fileNamed(Archive archive, String name) => archive.files.firstWhere(
  (file) => file.name == name,
  orElse: () => throw StateError('no $name entry'),
);

String textOf(Archive archive, String name) =>
    utf8.decode(fileNamed(archive, name).content);

int uint16(Uint8List bytes, int offset) =>
    bytes[offset] | (bytes[offset + 1] << 8);

int uint32(Uint8List bytes, int offset) =>
    bytes[offset] |
    (bytes[offset + 1] << 8) |
    (bytes[offset + 2] << 16) |
    (bytes[offset + 3] << 24);

int byteOffset(List<int> haystack, List<int> needle) {
  for (var start = 0; start + needle.length <= haystack.length; start++) {
    var matches = true;
    for (var index = 0; index < needle.length; index++) {
      if (haystack[start + index] != needle[index]) {
        matches = false;
        break;
      }
    }
    if (matches) return start;
  }
  return -1;
}

/// Walks the local headers and the central directory, returning each entry's
/// general-purpose flag so the UTF-8 bit can be asserted on both records.
({List<int> local, List<int> central}) entryFlags(Uint8List bytes) {
  const localSignature = 0x04034b50;
  const centralSignature = 0x02014b50;

  final local = <int>[];
  var offset = 0;
  while (offset + 4 <= bytes.length &&
      uint32(bytes, offset) == localSignature) {
    local.add(uint16(bytes, offset + 6));
    final compressedSize = uint32(bytes, offset + 18);
    final nameLength = uint16(bytes, offset + 26);
    final extraLength = uint16(bytes, offset + 28);
    offset += 30 + nameLength + extraLength + compressedSize;
  }

  final central = <int>[];
  while (offset + 4 <= bytes.length &&
      uint32(bytes, offset) == centralSignature) {
    central.add(uint16(bytes, offset + 8));
    final nameLength = uint16(bytes, offset + 28);
    final extraLength = uint16(bytes, offset + 30);
    final commentLength = uint16(bytes, offset + 32);
    offset += 46 + nameLength + extraLength + commentLength;
  }

  return (local: local, central: central);
}

void main() {
  group('file set', () {
    test('packages exactly the five analysis files in order', () {
      final result = buildAnalysisExport(sampleDocument());
      final archive = fixedArchive(result);

      expect(
        archive.files.map((file) => file.name).toList(),
        analysisFileNames,
      );
    });

    test('stores every entry without compression', () {
      final result = buildAnalysisExport(sampleDocument());
      final archive = fixedArchive(result);

      expect(archive.files, hasLength(analysisFileNames.length));
      for (final file in archive.files) {
        expect(
          file.compression,
          CompressionType.none,
          reason: '${file.name} must be stored, not deflated',
        );
      }
    });
  });

  group('contents', () {
    test('each entry is byte-for-byte its table or README text', () {
      final result = buildAnalysisExport(sampleDocument());
      final archive = fixedArchive(result);

      expect(textOf(archive, 'entries.csv'), result.entriesCsv);
      expect(textOf(archive, 'marks.csv'), result.marksCsv);
      expect(textOf(archive, 'custom-marks.csv'), result.customMarksCsv);
      expect(textOf(archive, 'methods.csv'), result.methodsCsv);
      expect(textOf(archive, 'README.md'), result.readme);
    });
  });

  group('UTF-8', () {
    test('round-trips umlauts in notes and custom categories', () {
      final result = buildAnalysisExport(
        sampleDocument(notes: 'Grüße für dich'),
      );
      final bytes = fixedZip(result);
      final archive = decodeZip(bytes);

      expect(textOf(archive, 'entries.csv'), contains('Grüße für dich'));
      expect(textOf(archive, 'custom-marks.csv'), contains('Sport'));

      final utf8Text = utf8.encode('Grüße für dich');
      expect(
        byteOffset(fileNamed(archive, 'entries.csv').content, utf8Text),
        isNonNegative,
        reason: 'the stored entry must carry the contiguous UTF-8 bytes',
      );
      expect(byteOffset(bytes, utf8Text), isNonNegative);
      expect(
        byteOffset(bytes, latin1.encode('Grüße für dich')),
        -1,
        reason: 'the archive must not carry Latin-1 umlaut bytes',
      );
    });

    test('marks local headers and central records as UTF-8', () {
      final result = buildAnalysisExport(sampleDocument());
      final flags = entryFlags(fixedZip(result));

      expect(flags.local, hasLength(analysisFileNames.length));
      expect(flags.central, hasLength(analysisFileNames.length));
      expect(flags.local, everyElement(0x0800));
      expect(flags.central, everyElement(0x0800));
    });
  });

  group('determinism', () {
    test('the same fixed timestamp produces byte-identical archives', () {
      final result = buildAnalysisExport(sampleDocument());

      final first = buildAnalysisZip(result, modifiedAt: fixedTimestamp);
      final second = buildAnalysisZip(result, modifiedAt: fixedTimestamp);

      expect(second, first);
    });

    test('writes the fixed timestamp into the local DOS header fields', () {
      final bytes = fixedZip(buildAnalysisExport(sampleDocument()));
      final expectedTime = 7 << 11;
      final expectedDate = ((2026 - 1980) << 9) | (3 << 5) | 2;

      expect(uint16(bytes, 10), expectedTime);
      expect(uint16(bytes, 12), expectedDate);
    });

    test('the default timestamp decodes to the earliest DOS date', () {
      final result = buildAnalysisExport(sampleDocument());
      final bytes = buildAnalysisZip(result);
      final expectedTime = 0;
      final expectedDate = (1 << 5) | 1;
      final expectedDos = (expectedDate << 16) | expectedTime;

      for (final file in decodeZip(bytes).files) {
        expect(
          file.lastModDosTime,
          expectedDos,
          reason: 'DOS date 1980-01-01, time 00:00:00',
        );
      }
      expect(uint16(bytes, 10), expectedTime);
      expect(uint16(bytes, 12), expectedDate);
      expect(buildAnalysisZip(result), bytes);
    });
  });
}
