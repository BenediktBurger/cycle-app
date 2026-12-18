// Shared anchoring constants for the user-placed „Sicher unfruchtbare Zeit“
// glyph and the beginning-of-cycle annotation lane — pure Dart, NO Flutter
// imports (the chart and the PDF export anchor in °C scale units, and PDF
// generation must stay material-free for the host smoke scripts,
// tool/pdf_smoke.dart).
//
// The vertical bars (the SUZ bar and the beginning-of-cycle limit tick) hang
// DOWN from the plot's top border by [suzBarHangSpanDegrees]; the
// right-pointing arrow and the beginning-of-cycle horizontal line center on
// the shared annotation lane at [suzArrowTopInsetDegrees] below that border,
// between the sex X row above and the mucus-peak row below.
// TODO(user-review): both values are owner-eyeball rendering details, not
// settled rules — no avoidance logic.
const double suzBarHangSpanDegrees = 0.2;
const double suzArrowTopInsetDegrees = 0.10;
