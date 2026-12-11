// The generated PDF's in-plot sex glyph row: X for full intercourse, O for
// contraception-only timings, X winning an overlap. Separate from the
// 2160-line allowlisted PDF suite, which must not grow.

import 'package:cycle_app/domain/chart_marks.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/pdf_export_model.dart';
import 'package:cycle_app/pdf/cycle_pdf.dart';
import 'package:cycle_app/pdf/pdf_axis.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pdf_content.dart' show PdfTextRun, extractPageContent;
import '../support/pdf_fixtures.dart' show d, fixtureFontBytes;

/// Column 1: O only (morning). Column 2: X morning + O midday (mixed).
/// Column 3: X morning + O morning (overlap → X). Column 0 anchors the
/// cycle start.
List<DailyEntry> _entries() => [
  for (var i = 0; i < 10; i++)
    DailyEntry(
      date: d(3, 1 + i),
      bbtC: 36.5,
      sexTimings: i == 2 || i == 3 ? SexTiming.morning.bit : 0,
      sexContraceptionTimings: switch (i) {
        1 => SexTiming.morning.bit,
        2 => SexTiming.midday.bit,
        3 => SexTiming.morning.bit,
        _ => 0,
      },
    ),
];

Future<List<int>> _generate() => generatePdfBytes(
  model: buildPdfExportModel(
    entries: _entries(),
    marks: [CycleMark(date: d(3, 1), type: CycleMarkTypes.cycleStart)],
    today: d(3, 10),
  ),
  fontBytes: fixtureFontBytes(),
  options: PdfExportOptions(anonymized: false),
  compress: false,
);

void main() {
  test('the sex glyph row renders O for contraception-only slots and X where '
      'full intercourse is recorded', () async {
    final bytes = await _generate();
    final (runs, _) = extractPageContent(bytes);

    final blutungY = runs.firstWhere((r) => r.text == 'Blutung').y;
    final temperatureY = runs.firstWhere((r) => r.text == 'Temperatur').y;
    bool inPlot(PdfTextRun run) => run.y > temperatureY && run.y < blutungY;

    final glyphs = [
      for (final run in runs)
        if (inPlot(run) &&
            (run.text == 'X' || run.text == 'O') &&
            (run.fontSize - pdfLabelFontSize).abs() < 0.05)
          run,
    ]..sort((a, b) => a.x.compareTo(b.x));

    final x0 = pdfPageMargin + pdfRailWidth;
    double at(int column, double fraction) =>
        x0 + (column + fraction) * pdfColumnWidth;

    expect(
      [for (final run in glyphs) run.text],
      ['O', 'X', 'O', 'X'],
      reason:
          'contraception-only slots render O, full-intercourse slots X, and '
          'the overlap at column 3 renders exactly one X at its slot',
    );
    final slotCenters = [
      at(1, 1 / 6),
      at(2, 1 / 6),
      at(2, 1 / 2),
      at(3, 1 / 6),
    ];
    for (var i = 0; i < glyphs.length; i++) {
      // The run's x is the glyph baseline's left edge inside the shared
      // fixed box, so it sits within half a box width of the slot center.
      expect(
        glyphs[i].x,
        inInclusiveRange(
          slotCenters[i] - sexGlyphBoxWidth / 2,
          slotCenters[i] + sexGlyphBoxWidth / 2,
        ),
        reason: '${glyphs[i].text} at index $i sits in its timing slot box',
      );
    }
  });
}
