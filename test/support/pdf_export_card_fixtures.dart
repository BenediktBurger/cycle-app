// Shared fixtures for the PDF-export card widget tests: three mark-opened
// cycles, the captured generation run, stubbed PDF bytes and the save seam.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/pdf_export_model.dart';
import 'package:cycle_app/pdf/cycle_pdf.dart' show PdfExportOptions;
import 'package:cycle_app/ui/file_transfer_io.dart' show saveFileBytesOverride;
import 'package:flutter_test/flutter_test.dart';

import 'pdf_fixtures.dart';

const List<int> fakePdfBytes = [37, 80, 68, 70, 45, 102, 97, 107, 101];

/// Three mark-opened cycles with starts Mar 1, Mar 29 and Apr 26.
List<DailyEntry> cardEntries() => [
  for (var i = 0; i < 28; i++) DailyEntry(date: d(3, 1 + i), bbtC: 36.5),
  for (var i = 0; i < 28; i++) DailyEntry(date: d(3, 29 + i), bbtC: 36.6),
  for (var i = 0; i < 5; i++) DailyEntry(date: d(4, 26 + i), bbtC: 36.7),
];

List<CycleMark> cardMarks() => [
  CycleMark(date: d(3, 1), type: CycleMarkTypes.cycleStart),
  CycleMark(date: d(3, 29), type: CycleMarkTypes.cycleStart),
  CycleMark(date: d(4, 26), type: CycleMarkTypes.cycleStart),
];

Future<void> seedCycles(CycleDatabase db) async {
  for (final entry in cardEntries()) {
    await db.entriesDao.upsertDaily(entry);
  }
  for (final mark in cardMarks()) {
    await db.marksDao.addMark(mark.date, mark.type);
  }
}

class CapturedRun {
  PdfExportModel? model;
  PdfExportOptions? options;
}

void stubSaveFile({List<String>? filenames}) {
  saveFileBytesOverride = (filename, bytes) async {
    filenames?.add(filename);
    return true;
  };
  addTearDown(() => saveFileBytesOverride = null);
}
