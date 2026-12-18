// Curve-block painting primitives: part of the cycle_pdf.dart library.

part of 'cycle_pdf.dart';

/// Paints the beginning-of-cycle infertile-time limit line: the full plot
/// height on the last infertile day column's right border, in the curve
/// overlay accent.
void _paintInfertileLimitLine(
  PdfGraphics canvas,
  double plotHeight,
  int lastInfertileColumn,
) {
  final x = (lastInfertileColumn + 1) * pdfColumnWidth;
  canvas
    ..setStrokeColor(_markAccent)
    ..setLineWidth(2)
    ..drawLine(x, 0, x, plotHeight)
    ..strokePath();
}

/// Fills a circle centered at (x, y) with the given radius.
///
/// SEMANTICS PIN: PdfGraphics.drawEllipse(x, y, radiusX, radiusY) draws an
/// ellipse CENTERED on (x, y) with the two radii as HALF-axes —
/// corner+size arithmetic drifts every circle off-center and double its
/// size (pinned byte-level in test/pdf/pdf_circle_geometry_test.dart).
void pdfFillCircle(PdfGraphics canvas, double x, double y, double radius) {
  canvas
    ..drawEllipse(x, y, radius, radius)
    ..fillPath();
}

/// Strokes a circle centered at (x, y) with the given radius (see
/// [pdfFillCircle] for the drawEllipse semantics pin).
void pdfStrokeCircle(PdfGraphics canvas, double x, double y, double radius) {
  canvas
    ..drawEllipse(x, y, radius, radius)
    ..strokePath();
}
