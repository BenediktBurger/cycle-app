// PDF content tests for „Unfruchtbare Zeit am Zyklusanfang“: the header fact
// label/value/note variants and the vertical limit line in the curve block.
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/pdf_export_model.dart';
import 'package:cycle_app/pdf/cycle_pdf.dart';
import 'package:cycle_app/pdf/pdf_axis.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pdf_content.dart'
    show PdfInkPath, PdfTextRun, countPageMarkers, extractPageContent;
import '../support/pdf_fixtures.dart' show fixtureFontBytes;

const _x0 = pdfPageMargin + pdfRailWidth;
final _plotBottom = pdfPlotTop - pdfCurvePlotHeight;
const _headerBandTop = 595 - pdfPageMargin - pdfHeaderHeight;

DateTime _march(int day) => DateTime.utc(2026, 3, day);

InfertileStartEntry _entry(DateTime effectiveFrom, int days, {String? note}) =>
    InfertileStartEntry(effectiveFrom: effectiveFrom, days: days, note: note);

List<DailyEntry> _dailyEntries(DateTime start, int count) => [
  for (var i = 0; i < count; i++)
    DailyEntry(date: start.add(Duration(days: i)), bbtC: 36.5),
];

List<CycleMark> _cycleStarts(List<DateTime> starts) => [
  for (final start in starts)
    CycleMark(date: start, type: CycleMarkTypes.cycleStart),
];

PdfExportModel _headerModel({
  List<({int days, String? note})?> infertileStarts = const [],
  List<int> markOpenedIndexes = const [0],
}) => PdfExportModel(
  cycles: const [],
  markOpenedIndexes: markOpenedIndexes,
  overlays: const [],
  observedCyclesOutsideApp: 0,
  name: null,
  birthDate: null,
  shortestCycleLengths: List.filled(markOpenedIndexes.length, null),
  earliestFirstHigherCycleDays: List.filled(markOpenedIndexes.length, null),
  infertileStarts: infertileStarts,
);

String _factValue(PdfExportModel model, String label) => pdfHeaderFacts(
  model: model,
  anonymized: false,
  cycleIndex: 0,
).firstWhere((fact) => fact.label == label).value;

Future<List<int>> _render(PdfExportModel model) => generatePdfBytes(
  model: model,
  fontBytes: fixtureFontBytes(),
  options: PdfExportOptions(anonymized: false),
  compress: false,
);

bool _isAccent(List<double> color) =>
    (color[0] - 0x35 / 255).abs() < 0.01 &&
    (color[1] - 0x56 / 255).abs() < 0.01 &&
    (color[2] - 0xA8 / 255).abs() < 0.01;

List<PdfInkPath> _accentStrokesInPlot(List<PdfInkPath> paths) => [
  for (final p in paths)
    if (!p.filled &&
        _isAccent(p.color) &&
        p.minY < pdfPlotTop &&
        p.maxY > _plotBottom)
      p,
];

List<PdfInkPath> _verticalLimitLines(List<PdfInkPath> paths) => [
  for (final p in _accentStrokesInPlot(paths))
    if ((p.maxX - p.minX) < 0.5 && (p.maxY - p.minY) > pdfCurvePlotHeight * 0.9)
      p,
];

Future<List<PdfInkPath>> _plotPathsFor(
  List<InfertileStartEntry> entries, {
  int dayCount = 14,
  int? page,
}) async {
  final start = _march(1);
  final model = buildPdfExportModel(
    entries: _dailyEntries(start, dayCount),
    marks: _cycleStarts([start]),
    infertileStartEntries: entries,
    today: start.add(Duration(days: dayCount - 1)),
  );
  final bytes = await _render(model);
  final (_, paths) = extractPageContent(bytes, page: page ?? 0);
  return paths;
}

void main() {
  group('header fact (pdfHeaderFacts)', () {
    const label = 'Unfruchtbare Zeit am Zyklusanfang';

    test('prints the dash convention when no entry governs the cycle', () {
      expect(_factValue(_headerModel(), label), '—');
      expect(_factValue(_headerModel(infertileStarts: [null]), label), '—');
    });

    test('prints 0 Tage for zero days and bis Tag N for a positive limit', () {
      expect(
        _factValue(
          _headerModel(infertileStarts: [(days: 0, note: null)]),
          label,
        ),
        '0 Tage',
      );
      expect(
        _factValue(
          _headerModel(infertileStarts: [(days: 8, note: null)]),
          label,
        ),
        'bis Tag 8',
      );
    });

    test('appends the note as the reason for both value shapes', () {
      expect(
        _factValue(
          _headerModel(infertileStarts: [(days: 8, note: 'Postpill')]),
          label,
        ),
        'bis Tag 8 — Postpill',
      );
      expect(
        _factValue(
          _headerModel(infertileStarts: [(days: 0, note: 'geplant')]),
          label,
        ),
        '0 Tage — geplant',
      );
    });

    test('reads the fact at the printed cycle index', () {
      final model = _headerModel(
        infertileStarts: [(days: 8, note: 'A'), (days: 0, note: null)],
        markOpenedIndexes: const [0, 1],
      );
      expect(
        pdfHeaderFacts(
          model: model,
          anonymized: false,
          cycleIndex: 1,
        ).firstWhere((fact) => fact.label == label).value,
        '0 Tage',
      );
    });
  });

  group('vertical limit line (rendered PDF content)', () {
    test('draws only a full-height vertical line on the right border of the '
        'limit day column', () async {
      final paths = await _plotPathsFor([_entry(_march(1), 8)]);
      final strokes = _accentStrokesInPlot(paths);
      expect(
        strokes,
        hasLength(1),
        reason: 'no horizontal span joins the limit line',
      );
      final line = strokes.single;
      final borderX = _x0 + 8.0 * pdfColumnWidth;
      expect(line.minX, closeTo(borderX, 0.5));
      expect(line.maxX, closeTo(borderX, 0.5));
      expect(line.maxX - line.minX, lessThan(0.5));
      expect(line.minY, closeTo(_plotBottom, 0.5));
      expect(line.maxY, closeTo(pdfPlotTop, 0.5));
    });

    test(
      'a limit on the last tracked day sits on that day\'s right column border',
      () async {
        final paths = await _plotPathsFor([_entry(_march(1), 8)], dayCount: 8);
        final line = _accentStrokesInPlot(paths).single;
        final borderX = _x0 + 8.0 * pdfColumnWidth;
        expect(line.minX, closeTo(borderX, 0.5));
        expect(line.maxX, closeTo(borderX, 0.5));
      },
    );

    test('is omitted when no entry governs the cycle', () async {
      final paths = await _plotPathsFor(const []);
      expect(_accentStrokesInPlot(paths), isEmpty);
    });

    test('is omitted for zero days', () async {
      final paths = await _plotPathsFor([_entry(_march(1), 0)]);
      expect(_accentStrokesInPlot(paths), isEmpty);
    });

    test(
      'is omitted on a running cycle whose limit day is still ahead',
      () async {
        final start = _march(1);
        final model = buildPdfExportModel(
          entries: _dailyEntries(start, 3),
          marks: _cycleStarts([start]),
          infertileStartEntries: [_entry(start, 8)],
          today: _march(3),
        );
        expect(model.cycles, hasLength(1));
        final bytes = await _render(model);
        final (_, paths) = extractPageContent(bytes);
        expect(
          _verticalLimitLines(paths),
          isEmpty,
          reason: 'day 3 is not the day 8 limit the header names',
        );
      },
    );

    test('is omitted on a running cycle when a future cycle-start mark already '
        'exists', () async {
      final start = _march(1);
      final model = buildPdfExportModel(
        entries: _dailyEntries(start, 5),
        marks: _cycleStarts([start, DateTime.utc(2026, 4, 1)]),
        infertileStartEntries: [_entry(start, 8)],
        today: _march(5),
      );
      final bytes = await _render(model);
      final pages = countPageMarkers(bytes);
      for (var page = 0; page < pages; page++) {
        final (_, paths) = extractPageContent(bytes, page: page);
        expect(
          _verticalLimitLines(paths),
          isEmpty,
          reason: 'the day 8 limit is still ahead on page $page',
        );
      }
    });

    test(
      'clamps to the last cycle column when the limit crosses the cycle end',
      () async {
        final start = _march(1);
        final model = buildPdfExportModel(
          entries: _dailyEntries(start, 28),
          marks: _cycleStarts([start, _march(29)]),
          infertileStartEntries: [_entry(start, 40)],
          exportStartsUpTo: _march(28),
          today: _march(29),
        );
        expect(model.cycles, hasLength(1));
        final bytes = await _render(model);
        expect(countPageMarkers(bytes), 1);
        final (_, paths) = extractPageContent(bytes);
        final lines = _verticalLimitLines(paths);
        expect(lines, hasLength(1));
        expect(lines.single.minX, closeTo(_x0 + 28.0 * pdfColumnWidth, 0.5));
      },
    );

    test('renders on the page window that contains the limit column', () async {
      final start = _march(1);
      final model = buildPdfExportModel(
        entries: _dailyEntries(start, 45),
        marks: _cycleStarts([start]),
        infertileStartEntries: [_entry(start, 42)],
        today: start.add(const Duration(days: 44)),
      );
      final bytes = await _render(model);
      expect(countPageMarkers(bytes), 2);
      final (_, firstPaths) = extractPageContent(bytes, page: 0);
      expect(_verticalLimitLines(firstPaths), isEmpty);
      final (_, secondPaths) = extractPageContent(bytes, page: 1);
      final lines = _verticalLimitLines(secondPaths);
      expect(lines, hasLength(1));
      expect(lines.single.minX, closeTo(_x0 + 2.0 * pdfColumnWidth, 0.5));
    });

    test('a long note is bounded so the other header facts stay in the '
        'header band', () async {
      final start = _march(1);
      final longNote = List.filled(80, 'Postpill').join(' ');
      final model = buildPdfExportModel(
        entries: _dailyEntries(start, 14),
        marks: _cycleStarts([start]),
        infertileStartEntries: [_entry(start, 8, note: longNote)],
        today: _march(14),
      );
      final facts = pdfHeaderFacts(
        model: model,
        anonymized: false,
        cycleIndex: 0,
        cycleWindow: (first: start, last: _march(14)),
      );
      final bytes = await _render(model);
      final (runs, _) = extractPageContent(bytes);
      final headerText = [
        for (final run in runs)
          if ((run.fontSize - pdfHeaderFactFontSize).abs() < 0.05 &&
              run.y > _headerBandTop)
            run.text,
      ].join();
      for (final fact in facts) {
        expect(
          headerText,
          contains(fact.label.replaceAll(' ', '')),
          reason: 'header fact "${fact.label}" stays inside the header band',
        );
      }
    });

    test('keeps the note in the header and out of the plot labels', () async {
      final start = _march(1);
      final model = buildPdfExportModel(
        entries: _dailyEntries(start, 14),
        marks: _cycleStarts([start]),
        infertileStartEntries: [_entry(start, 8, note: 'Postpill')],
        today: _march(14),
      );
      final bytes = await _render(model);
      final (runs, _) = extractPageContent(bytes);
      final headerText = [
        for (final run in runs)
          if ((run.fontSize - pdfHeaderFactFontSize).abs() < 0.05 &&
              run.y > _headerBandTop)
            run.text,
      ].join().replaceAll(' ', '');
      expect(headerText, contains('UnfruchtbareZeitamZyklusanfang:'));
      expect(headerText, contains('bisTag8—Postpill'));

      final noteRuns = [
        for (final run in runs)
          if (run.text.contains('Postpill')) run,
      ];
      expect(noteRuns, isNotEmpty);
      expect(
        noteRuns.every((run) => run.y > _headerBandTop),
        isTrue,
        reason: 'the reason stays a header fact, not a plot label',
      );
      final plotNoteRuns = <PdfTextRun>[
        for (final run in runs)
          if (run.y <= _headerBandTop && run.text.contains('Postpill')) run,
      ];
      expect(plotNoteRuns, isEmpty);
    });
  });
}
