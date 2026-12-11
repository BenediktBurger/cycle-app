// The in-chart glyph layer's shared constants and the per-day placement
// map for the ENTRY-bound marks rendered INSIDE the temperature plot
// (sex glyphs X / O, mucus sign letters, the Mittelschmerz M) — the mucus
// peak dot and the evaluation day numbers are no map entries: both
// renderers read them straight from the overlay artifacts. Pure Dart,
// NO Flutter imports (the cycle
// chart and the PDF export both place the glyphs in °C scale units, and
// the PDF generation layer must stay free of material imports for the
// host smoke scripts, tool/pdf_smoke.dart).
//
// The notes band's geometry (its zone heights, the cervix slot mapping
// and the per-day layout) comes from the shared band module
// (band_layout.dart), re-exported here so the cycle tab and the
// tests keep importing it from this one place.
//
// The glyphs paint OVER the fl_chart temperature dots with no avoidance
// logic — an occasional collision reads as accepted ink-over-dot.
//
// TODO(user-review): the row pitches and the alpha below are
// owner-eyeball rendering details, not settled rules; the top-anchored
// rows sit between the 0.1 K grid lines at the −0.05 (sex glyphs),
// −0.15 (peak dot / „Sicher unfruchtbare Zeit“ arrow), −0.25 (mucus
// letters) and −0.35 (M) offsets from the scale max, and the day numbers
// anchor from the BOTTOM at min + 0.05.
import 'mucus.dart';
import 'models.dart';
import 'temperature_range.dart';

export 'band_layout.dart';

/// The gridline-gap margin every visibility predicate keeps free at both
/// ends of the settings range: a row's center must stay at or inside
/// `min + [chartEdgeMarginK] … max − [chartEdgeMarginK]` to render.
const double chartEdgeMarginK = 0.05;

/// The in-chart glyph of full intercourse recorded at a timing.
const String sexIntercourseGlyph = 'X';

/// The in-chart glyph of intercourse with contraception at a timing.
/// TODO(user-review): generic O vs. the book's per-method symbols (S. 63).
const String sexContraceptionGlyph = 'O';

/// Vertical pitch of the sex glyph row's center, in °C below the scale
/// max ([TemperatureRange.max]).
const double sexRowCenterOffsetK = 0.05;

/// Vertical pitch of the mucus peak dot's center, in °C below the scale
/// max — shared with the „Sicher unfruchtbare Zeit“ arrow row (see
/// suz_glyph.dart), so a same-column peak/arrow co-occurrence collides
/// (accepted). The dot is ITS OWN row: it hides and shows at this offset,
/// decoupled from the letters row below it.
const double peakDotCenterOffsetK = 0.15;

/// Vertical pitch of the mucus letter row's glyph center, in °C below the
/// scale max.
const double mucusRowCenterOffsetK = 0.25;

/// Vertical pitch of the Mittelschmerz M row's glyph center, in °C below
/// the scale max — the bottommost in-plot signal row.
const double mRowCenterOffsetK = 0.35;

/// Vertical pitch of the evaluation day numbers' center, in °C ABOVE the
/// scale min ([TemperatureRange.min]) — the one bottom-anchored row; all
/// other rows anchor from the max.
const double dayNumbersRowCenterOffsetK = 0.05;

/// Vertical pitch of the method glyph's anchor BELOW its day's plotted
/// temperature point: the glyph's center sits this many °C under the
/// measured value in scale space (a value offset, never a clamped pixel
/// offset).
const double methodGlyphUnderPointOffsetK = 0.2;

/// Vertical pitch of the method glyph's fixed fallback slot's center, in °C
/// above the scale min — bottom-anchored like the day numbers
/// ([dayNumbersRowCenterOffsetK]), one row above them. A snapshot day
/// without a plotted point parks the glyph there.
const double methodGlyphFallbackCenterOffsetK = 0.15;

/// The one alpha every in-chart glyph renders at.
const double chartMarkAlpha = 0.85;

/// The halo stroke's width in logical pixels: the surface-colored stroke
/// pass behind every in-plot ink glyph (screen) paints at this weight.
/// TODO(user-review): the width is an owner-eyeball rendering detail.
const double chartMarkHaloStrokeWidth = 2.0;

/// The width of the fixed box centering a sex glyph at its slot's column
/// fraction — wide enough to never clip the glyph; screen and PDF share it.
const double sexGlyphBoxWidth = 14;

/// Whether a glyph row whose center sits [rowCenterOffsetK] °C below the
/// scale max still lands inside the plot: hidden (false) when the center
/// falls below the `min + [chartEdgeMarginK]` margin of the settings
/// range, which is never rescaled. Each row is evaluated independently at
/// its own offset — the peak dot at [peakDotCenterOffsetK], the letters
/// row at [mucusRowCenterOffsetK].
bool chartMarkRowVisible(double rowCenterOffsetK, TemperatureRange range) =>
    range.max - rowCenterOffsetK >= range.min + chartEdgeMarginK;

/// Whether a bottom-anchored row whose center sits [rowCenterOffsetK] °C
/// above the scale min still lands inside the plot — the shared
/// `chartEdgeMarginK` guard; the day numbers ([dayNumbersRowVisible]) and
/// the method glyph's fallback slot ([methodGlyphFallbackRowVisible]) run
/// their own pitch through it.
bool bottomRowVisible(double rowCenterOffsetK, TemperatureRange range) =>
    range.min + rowCenterOffsetK <= range.max - chartEdgeMarginK;

/// Whether the bottom-anchored day-numbers row still lands inside the
/// plot: its center sits [dayNumbersRowCenterOffsetK] °C above the scale
/// min, visible only while that center stays at or below
/// `max − [chartEdgeMarginK]` — i.e. when the range's span is at least
/// twice the edge margin. Boundary equality is visible.
bool dayNumbersRowVisible(TemperatureRange range) =>
    bottomRowVisible(dayNumbersRowCenterOffsetK, range);

/// Whether the method glyph's fixed fallback slot still lands inside the
/// plot — the bottom-anchored shape with its own (larger than the day
/// numbers') pitch, so a narrow range can hide the slot while the day
/// numbers stay visible.
bool methodGlyphFallbackRowVisible(TemperatureRange range) =>
    bottomRowVisible(methodGlyphFallbackCenterOffsetK, range);

/// One sex glyph inside a day column: the recorded timing, its horizontal
/// slot as a fraction of the column width (start → 1/6, middle → 1/2,
/// end → 5/6 — the rows' exact x mapping, mirrored here) and the glyph to
/// draw ([sexIntercourseGlyph] wins an overlap with the sibling mask).
typedef SexTimingSlot = ({
  SexTiming timing,
  double columnFraction,
  String glyph,
});

/// The in-chart observations of one plotted day: the sex glyph slots, the
/// mucus letter (mucusDisplay's record, null when the day recorded no sign)
/// and the Mittelschmerz M flag. The peak dot and the evaluation day
/// number do NOT ride this record — they render from the overlay's
/// `peakIndexes` / numbers artifact, which the callers hold alongside.
typedef ChartDayMarks = ({
  List<SexTimingSlot> sexSlots,
  MucusDisplay? mucus,
  bool mittelschmerz,
});

/// Maps the plotted days' entries (by day index, the chart's shapes) into
/// per-day placement records consumed by the screen widget and the PDF
/// painter: exactly one record per [entries] key, built from that entry
/// alone. Records never extend beyond the entries, so an in-window
/// lookup of a day without one renders nothing for the observation rows.
Map<int, ChartDayMarks> chartDayMarks(Map<int, DailyEntry> entries) {
  return {
    for (final MapEntry(key: key, value: value) in entries.entries)
      key: (
        sexSlots: _sexSlots(value),
        mucus: _mucusOrNothing(
          sign: value.mucusSign,
          quality: value.mucusQuality,
        ),
        mittelschmerz: value.painMittelschmerz,
      ),
  };
}

/// One slot per timing recorded in EITHER mask, in [SexTiming.values] order.
/// X precedence: a timing recorded as full intercourse and with
/// contraception still yields one X slot.
List<SexTimingSlot> _sexSlots(DailyEntry entry) => [
  for (final timing in SexTiming.values)
    if ((entry.sexTimings | entry.sexContraceptionTimings) & timing.bit != 0)
      (
        timing: timing,
        columnFraction: _sexFraction(timing),
        glyph: entry.sexTimings & timing.bit != 0
            ? sexIntercourseGlyph
            : sexContraceptionGlyph,
      ),
];

/// A day without a recorded sign gets NO mucus record — null, not
/// mucusDisplay's all-null record — so both renderers skip empty days the
/// same way without re-checking the symbol.
MucusDisplay? _mucusOrNothing({MucusSign? sign, MucusQuality? quality}) {
  final display = mucusDisplay(sign: sign, quality: quality);
  return display.symbol == null ? null : display;
}

double _sexFraction(SexTiming timing) => switch (timing) {
  SexTiming.morning => 1 / 6,
  SexTiming.midday => 0.5,
  SexTiming.evening => 5 / 6,
};
