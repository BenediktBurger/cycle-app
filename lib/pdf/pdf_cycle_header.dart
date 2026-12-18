// The PDF page header: fact rows, geometry and the header scaffold.
// Part of the cycle_pdf.dart library.

part of 'cycle_pdf.dart';

/// The header facts as ready-to-label rows, one record per line: the pure
/// mapping from model + per-cycle index + per-export anonymize toggle to
/// the paper-form info (every missing value becomes the "—" convention).
///
/// The cumulative facts are read at [cycleIndex] — the printed cycle's
/// point of view, never the whole record's, so a page shows the state as
/// of ITS cycle (print idempotency). The anonymized mapping hides name and
/// birth date and adds the marker line; the OBSERVATION WINDOW is NOT
/// anonymized — it belongs to the evaluation, not the person.
List<({String label, String value})> pdfHeaderFacts({
  required PdfExportModel model,
  required bool anonymized,
  required int cycleIndex,
  ({DateTime first, DateTime last})? cycleWindow,
}) {
  final birthDate = model.birthDate == null
      ? null
      : _formatDate(DateOnly.normalize(model.birthDate!));
  final earliest = model.earliestFirstHigherCycleDays[cycleIndex];
  final shortest = model.shortestCycleLengths[cycleIndex];
  // A model with fewer facts than cycles indexes past the list — that
  // page reads as "—", never throws.
  final method = cycleIndex < model.measurementMethods.length
      ? model.measurementMethods[cycleIndex]
      : null;
  final infertileStart = cycleIndex < model.infertileStarts.length
      ? model.infertileStarts[cycleIndex]
      : null;
  return [
    if (anonymized) (label: 'Anonymisierung', value: 'anonymisiert'),
    (label: 'Name', value: anonymized ? 'anonymisiert' : (model.name ?? '—')),
    (label: 'Geburtsdatum', value: anonymized ? '—' : (birthDate ?? '—')),
    (label: 'Beobachtete Zyklen', value: '${model.ordinalOf(cycleIndex)}'),
    (
      label: 'Kürzester Zyklus',
      value: shortest == null ? '—' : '$shortest Tage',
    ),
    (
      label: 'Früheste erste höhere Messung',
      value: earliest == null ? '—' : 'Zyklustag $earliest',
    ),
    (
      label: 'Messmethode',
      value: method == null
          ? '—'
          : pdfMethodFactText(method.route, method.thermometer),
    ),
    (
      label: 'Unfruchtbare Zeit am Zyklusanfang',
      value: _infertileStartFactText(infertileStart),
    ),
    if (cycleWindow != null)
      (
        label: 'Zykluszeitraum',
        value:
            '${_formatDate(DateOnly.normalize(cycleWindow.first))} – '
            '${_formatDate(DateOnly.normalize(cycleWindow.last))}',
      ),
  ];
}

const int _pdfInfertileStartNoteMaxChars = 60;

String _infertileStartFactText(({int days, String? note})? start) {
  if (start == null) return '—';
  final value = start.days == 0 ? '0 Tage' : 'bis Tag ${start.days}';
  final note = start.note;
  if (note == null) return value;
  final displayNote = note.length <= _pdfInfertileStartNoteMaxChars
      ? note
      : '${note.substring(0, _pdfInfertileStartNoteMaxChars - 1).trimRight()}…';
  return '$value — $displayNote';
}

/// The app identifier printed in every page header (German wording).
const String pdfAppIdentifier = 'Zyklus-App';

/// The header block's fixed height, pt.
const double pdfHeaderHeight = 58;

/// The header block's fact lines' ink size, pt.
const double pdfHeaderFactFontSize = 6.4;

pw.Widget _cycleHeader({
  required int ordinal,
  required int pageInCycle,
  required int pagesInCycle,
  required DateTime exportDate,
  required List<({String label, String value})> facts,
}) {
  const bold = pw.TextStyle(fontSize: 10.5);
  const normal = pw.TextStyle(fontSize: pdfHeaderFactFontSize);
  final continuation = pagesInCycle > 1
      ? ' — Blatt ${pageInCycle + 1}/$pagesInCycle'
      : '';
  return pw.SizedBox(
    height: pdfHeaderHeight,
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(pdfAppIdentifier, style: bold),
              pw.SizedBox(height: 3),
              pw.Text('Zyklus $ordinal$continuation', style: bold),
              pw.SizedBox(height: 3),
              pw.Text(
                'Exportiert am ${_formatDate(exportDate)}',
                style: normal,
              ),
            ],
          ),
        ),
        pw.Expanded(child: _factColumns(facts)),
      ],
    ),
  );
}

/// The header's fact lines, split into two side-by-side columns: a full
/// page's fact set (7–8 lines incl. the anonymize marker) overflows the
/// fixed header height as one stack — the pdf package paints a Column
/// beyond (then past) a container's bounds and the last line drops off
/// the sheet. The paper-form reading order flows down the left column
/// then the right.
pw.Widget _factColumns(List<({String label, String value})> facts) {
  const normal = pw.TextStyle(fontSize: pdfHeaderFactFontSize);
  final lines = [
    for (final fact in facts)
      pw.Text('${fact.label}: ${fact.value}', style: normal),
  ];
  final mid = (lines.length + 1) ~/ 2;
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      for (final half in [lines.sublist(0, mid), lines.sublist(mid)])
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: half,
          ),
        ),
    ],
  );
}

/// The German calendar-date format "24.12.1980" (no intl dependency — the
/// document fixed its German wording).
String _formatDate(DateTime date) => [
  date.day.toString().padLeft(2, '0'),
  date.month.toString().padLeft(2, '0'),
  date.year.toString(),
].join('.');
