// Store-only ZIP writer for the analysis export. No compression and no clock
// reads: the same inputs and timestamp produce byte-identical archives.
// Pure domain code — the web entrypoint only downloads the bytes.

import 'dart:convert';
import 'dart:typed_data';

import 'analysis_export.dart';

/// Timestamp used when [buildAnalysisZip] gets no explicit one: the earliest
/// DOS timestamp, so repeated builds stay byte-identical.
final DateTime _analysisZipTimestamp = DateTime.utc(1980, 1, 1);

/// Packages the four analysis tables and their README into one store-only ZIP
/// archive. Entry names and text are UTF-8; [modifiedAt] is written as the DOS
/// timestamp and nothing else varies between calls.
Uint8List buildAnalysisZip(AnalysisExport export, {DateTime? modifiedAt}) {
  final timestamp = modifiedAt ?? _analysisZipTimestamp;
  return _writeZip([
    _ZipEntry('entries.csv', export.entriesCsv),
    _ZipEntry('marks.csv', export.marksCsv),
    _ZipEntry('custom-marks.csv', export.customMarksCsv),
    _ZipEntry('methods.csv', export.methodsCsv),
    _ZipEntry('README.md', export.readme),
  ], timestamp);
}

final class _ZipEntry {
  _ZipEntry(String name, String text)
    : nameBytes = utf8.encode(name),
      data = utf8.encode(text);

  final List<int> nameBytes;
  final List<int> data;

  late final int crc = _crc32(data);
}

const int _localHeaderSignature = 0x04034b50;
const int _centralHeaderSignature = 0x02014b50;
const int _endOfCentralDirectorySignature = 0x06054b50;
const int _versionNeeded = 20;
const int _utf8NameFlag = 0x0800;

Uint8List _writeZip(List<_ZipEntry> entries, DateTime timestamp) {
  final output = BytesBuilder(copy: false);
  final localOffsets = <int>[];
  final dosTime = _dosTime(timestamp);
  final dosDate = _dosDate(timestamp);

  for (final entry in entries) {
    localOffsets.add(output.length);
    final header = ByteData(30)
      ..setUint32(0, _localHeaderSignature, Endian.little)
      ..setUint16(4, _versionNeeded, Endian.little)
      ..setUint16(6, _utf8NameFlag, Endian.little)
      ..setUint16(8, 0, Endian.little)
      ..setUint16(10, dosTime, Endian.little)
      ..setUint16(12, dosDate, Endian.little)
      ..setUint32(14, entry.crc, Endian.little)
      ..setUint32(18, entry.data.length, Endian.little)
      ..setUint32(22, entry.data.length, Endian.little)
      ..setUint16(26, entry.nameBytes.length, Endian.little)
      ..setUint16(28, 0, Endian.little);
    output
      ..add(header.buffer.asUint8List())
      ..add(entry.nameBytes)
      ..add(entry.data);
  }

  final centralOffset = output.length;
  for (var index = 0; index < entries.length; index++) {
    final entry = entries[index];
    final header = ByteData(46)
      ..setUint32(0, _centralHeaderSignature, Endian.little)
      ..setUint16(4, _versionNeeded, Endian.little)
      ..setUint16(6, _versionNeeded, Endian.little)
      ..setUint16(8, _utf8NameFlag, Endian.little)
      ..setUint16(10, 0, Endian.little)
      ..setUint16(12, dosTime, Endian.little)
      ..setUint16(14, dosDate, Endian.little)
      ..setUint32(16, entry.crc, Endian.little)
      ..setUint32(20, entry.data.length, Endian.little)
      ..setUint32(24, entry.data.length, Endian.little)
      ..setUint16(28, entry.nameBytes.length, Endian.little)
      ..setUint16(30, 0, Endian.little)
      ..setUint16(32, 0, Endian.little)
      ..setUint16(34, 0, Endian.little)
      ..setUint16(36, 0, Endian.little)
      ..setUint32(38, 0, Endian.little)
      ..setUint32(42, localOffsets[index], Endian.little);
    output
      ..add(header.buffer.asUint8List())
      ..add(entry.nameBytes);
  }

  final centralSize = output.length - centralOffset;
  final end = ByteData(22)
    ..setUint32(0, _endOfCentralDirectorySignature, Endian.little)
    ..setUint16(4, 0, Endian.little)
    ..setUint16(6, 0, Endian.little)
    ..setUint16(8, entries.length, Endian.little)
    ..setUint16(10, entries.length, Endian.little)
    ..setUint32(12, centralSize, Endian.little)
    ..setUint32(16, centralOffset, Endian.little)
    ..setUint16(20, 0, Endian.little);
  output.add(end.buffer.asUint8List());

  return output.takeBytes();
}

// DOS timestamps store two-second resolution and a 1980-based year.
int _dosTime(DateTime timestamp) =>
    (timestamp.hour << 11) | (timestamp.minute << 5) | (timestamp.second ~/ 2);

int _dosDate(DateTime timestamp) {
  final year = timestamp.year.clamp(1980, 2107);
  return ((year - 1980) << 9) | (timestamp.month << 5) | timestamp.day;
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

final List<int> _crcTable = List<int>.generate(256, (index) {
  var value = index;
  for (var bit = 0; bit < 8; bit++) {
    value = (value & 1) != 0 ? (value >> 1) ^ 0xEDB88320 : value >> 1;
  }
  return value;
}, growable: false);
