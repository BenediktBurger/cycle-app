// Unit tests of the pure chart glyph layer: the per-day observation records
// and narrow-range visibility rules from lib/ui/chart_marks.dart (the letter
// vocabulary stays mucusDisplay's), plus the evaluation glyph geometry from
// lib/ui/cycle_marks.dart (arrow-up tip, „Sicher unfruchtbare Zeit“ legend
// footprint).
import 'package:cycle_app/domain/mucus.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/temperature_range.dart';
import 'package:cycle_app/domain/chart_marks.dart';
import 'package:cycle_app/ui/cycle_marks.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

DailyEntry _entry(
  int i, {
  MucusSign? sign,
  MucusQuality? quality,
  int sexTimings = 0,
  int sexContraceptionTimings = 0,
  bool mittelschmerz = false,
}) => DailyEntry(
  date: DateTime.utc(2026, 9, 3).add(Duration(days: i)),
  mucusSign: sign,
  mucusQuality: quality,
  sexTimings: sexTimings,
  sexContraceptionTimings: sexContraceptionTimings,
  painMittelschmerz: mittelschmerz,
);

void main() {
  group('chartDayMarks — sex timing slots', () {
    test('no recorded timing → no slot', () {
      final marks = chartDayMarks({0: _entry(0)});
      expect(marks[0]!.sexSlots, isEmpty);
    });

    test('start / middle / end each map to their column fraction', () {
      final start = chartDayMarks({
        0: _entry(0, sexTimings: SexTiming.morning.bit),
      });
      expect(start[0]!.sexSlots.single.timing, SexTiming.morning);
      expect(start[0]!.sexSlots.single.columnFraction, closeTo(1 / 6, 1e-9));

      final middle = chartDayMarks({
        0: _entry(0, sexTimings: SexTiming.midday.bit),
      });
      expect(middle[0]!.sexSlots.single.timing, SexTiming.midday);
      expect(middle[0]!.sexSlots.single.columnFraction, closeTo(0.5, 1e-9));

      final end = chartDayMarks({
        0: _entry(0, sexTimings: SexTiming.evening.bit),
      });
      expect(end[0]!.sexSlots.single.timing, SexTiming.evening);
      expect(end[0]!.sexSlots.single.columnFraction, closeTo(5 / 6, 1e-9));
    });

    test('a contraception-only timing yields one O slot', () {
      final marks = chartDayMarks({
        0: _entry(0, sexContraceptionTimings: SexTiming.midday.bit),
      });
      final slot = marks[0]!.sexSlots.single;
      expect(slot.timing, SexTiming.midday);
      expect(slot.glyph, sexContraceptionGlyph);
      expect(slot.glyph, 'O');
    });

    test('overlap at one timing yields exactly one X slot (X precedence)', () {
      final marks = chartDayMarks({
        0: _entry(
          0,
          sexTimings: SexTiming.midday.bit,
          sexContraceptionTimings: SexTiming.midday.bit,
        ),
      });
      final slot = marks[0]!.sexSlots.single;
      expect(slot.glyph, sexIntercourseGlyph);
      expect(slot.glyph, 'X');
    });

    test('mixed timings yield X for full slots and O for contraception-only '
        'slots in SexTiming.values order', () {
      final marks = chartDayMarks({
        0: _entry(
          0,
          sexTimings: SexTiming.evening.bit,
          sexContraceptionTimings:
              SexTiming.morning.bit | SexTiming.evening.bit,
        ),
      });
      expect(
        [for (final slot in marks[0]!.sexSlots) (slot.timing, slot.glyph)],
        [
          (SexTiming.morning, sexContraceptionGlyph),
          (SexTiming.evening, sexIntercourseGlyph),
        ],
      );
    });

    test('full-sex slots keep the X glyph', () {
      final marks = chartDayMarks({
        0: _entry(0, sexTimings: SexTiming.morning.bit),
      });
      expect(marks[0]!.sexSlots.single.glyph, sexIntercourseGlyph);
    });

    test('two bits list both slots in SexTiming.values order', () {
      final marks = chartDayMarks({
        0: _entry(0, sexTimings: SexTiming.evening.bit | SexTiming.morning.bit),
      });
      expect(
        [for (final slot in marks[0]!.sexSlots) slot.timing],
        [SexTiming.morning, SexTiming.evening],
      );
      expect(marks[0]!.sexSlots[0].columnFraction, closeTo(1 / 6, 1e-9));
      expect(marks[0]!.sexSlots[1].columnFraction, closeTo(5 / 6, 1e-9));
    });

    test('all three bits list all three slots in SexTiming.values order', () {
      final marks = chartDayMarks({
        0: _entry(
          0,
          sexTimings:
              SexTiming.morning.bit |
              SexTiming.midday.bit |
              SexTiming.evening.bit,
        ),
      });
      expect([
        for (final slot in marks[0]!.sexSlots) slot.timing,
      ], SexTiming.values);
      expect(marks[0]!.sexSlots[0].columnFraction, closeTo(1 / 6, 1e-9));
      expect(marks[0]!.sexSlots[1].columnFraction, closeTo(0.5, 1e-9));
      expect(marks[0]!.sexSlots[2].columnFraction, closeTo(5 / 6, 1e-9));
    });
  });

  group('chartDayMarks — mucus letters (mucusDisplay vocabulary)', () {
    test('every sign maps through mucusDisplay unchanged', () {
      for (final sign in MucusSign.values) {
        final marks = chartDayMarks({0: _entry(0, sign: sign)});
        expect(marks[0]!.mucus, mucusDisplay(sign: sign), reason: '$sign');
      }
      final fs = chartDayMarks({0: _entry(0, sign: MucusSign.fs)});
      expect(fs[0]!.mucus!.symbol, 'f/S');
      final nothing = chartDayMarks({0: _entry(0, sign: MucusSign.nothing)});
      expect(nothing[0]!.mucus!.symbol, 'Ø');
    });

    test('quality renders only as an S superscript token', () {
      final marks = chartDayMarks({
        0: _entry(0, sign: MucusSign.s, quality: MucusQuality.ew),
      });
      expect(marks[0]!.mucus, (symbol: 'S', superscript: 'EW'));

      final bare = chartDayMarks({0: _entry(0, sign: MucusSign.s)});
      expect(bare[0]!.mucus, (symbol: 'S', superscript: null));

      final noQualitySign = chartDayMarks({
        0: _entry(0, sign: MucusSign.fs, quality: null),
      });
      expect(noQualitySign[0]!.mucus!.superscript, isNull);
    });

    test('a sign-free day maps to no mucus glyph', () {
      final marks = chartDayMarks({0: _entry(0)});
      expect(marks[0]!.mucus, isNull);
    });
  });

  group('chartDayMarks — a pure observations map (entries.keys only)', () {
    test('records exist exactly for the entries.keys', () {
      final marks = chartDayMarks({0: _entry(0), 2: _entry(2)});
      expect(marks.keys.toSet(), {0, 2});
    });

    /// A day outside the entries' keys gets NO record at all — no X
    /// slots, no mucus glyph, no M, nothing.
    test('a day absent from the entries has no record at all', () {
      final marks = chartDayMarks({
        0: _entry(
          0,
          sign: MucusSign.s,
          quality: MucusQuality.ew,
          sexTimings: SexTiming.values.fold(0, (m, t) => m | t.bit),
          mittelschmerz: true,
        ),
        1: _entry(1),
        3: _entry(3),
      });
      expect(marks.keys.toSet(), {0, 1, 3});
      expect(
        marks[2],
        isNull,
        reason: 'the gapped day gets no placement record',
      );
    });
  });

  group('chartDayMarks — Mittelschmerz M flag', () {
    test('an entry with painMittelschmerz recorded carries the M', () {
      final marks = chartDayMarks({0: _entry(0, mittelschmerz: true)});
      expect(marks[0]!.mittelschmerz, isTrue);
    });

    test('an entry without the flag carries no M', () {
      final marks = chartDayMarks({0: _entry(0)});
      expect(marks[0]!.mittelschmerz, isFalse);
    });
  });

  group('methodGlyphFallbackRowVisible — the fallback slot\'s pitch', () {
    test('a span below 0.20 hides the fallback slot; at span 0.20 it '
        'reappears', () {
      expect(
        methodGlyphFallbackRowVisible(TemperatureRange(min: 37.9, max: 38.0)),
        isFalse,
      );
      expect(
        methodGlyphFallbackRowVisible(TemperatureRange(min: 37.8, max: 38.0)),
        isTrue,
        reason: 'at span 0.20 the slot\'s center sits on the margin — visible',
      );
    });
  });

  group('chartMarkRowVisible — narrow-range hiding, new pitch', () {
    test('the default range keeps every row (and the numbers) visible', () {
      final range = TemperatureRange.defaults;
      expect(chartMarkRowVisible(sexRowCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(peakDotCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mucusRowCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mRowCenterOffsetK, range), isTrue);
      expect(dayNumbersRowVisible(range), isTrue);
    });

    test('span 0.10 — sex AND the numbers sit on the boundary: visible', () {
      final range = TemperatureRange(min: 37.9, max: 38.0);
      // Boundary equality stays VISIBLE for both anchored kinds.
      expect(chartMarkRowVisible(sexRowCenterOffsetK, range), isTrue);
      expect(dayNumbersRowVisible(range), isTrue);
      expect(chartMarkRowVisible(peakDotCenterOffsetK, range), isFalse);
      expect(chartMarkRowVisible(mucusRowCenterOffsetK, range), isFalse);
      expect(chartMarkRowVisible(mRowCenterOffsetK, range), isFalse);
    });

    test('span 0.20 — sex AND the peak dot, mucus and M hidden', () {
      final range = TemperatureRange(min: 37.8, max: 38.0);
      expect(chartMarkRowVisible(sexRowCenterOffsetK, range), isTrue);
      // The peak dot hides with ITS OWN row (0.15), decoupled from the
      // letters band: on this boundary it stays visible.
      expect(chartMarkRowVisible(peakDotCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mucusRowCenterOffsetK, range), isFalse);
      expect(chartMarkRowVisible(mRowCenterOffsetK, range), isFalse);
      expect(dayNumbersRowVisible(range), isTrue);
    });

    test('span 0.30 — mucus joins on the boundary, M still hidden', () {
      final range = TemperatureRange(min: 37.7, max: 38.0);
      expect(chartMarkRowVisible(sexRowCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(peakDotCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mucusRowCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mRowCenterOffsetK, range), isFalse);
      expect(dayNumbersRowVisible(range), isTrue);
    });

    test('span 0.40 — M joins on the boundary: every row visible', () {
      final range = TemperatureRange(min: 37.6, max: 38.0);
      expect(chartMarkRowVisible(sexRowCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(peakDotCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mucusRowCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mRowCenterOffsetK, range), isTrue);
      expect(dayNumbersRowVisible(range), isTrue);
    });

    test('just below a span of 0.10 everything top-anchored hides', () {
      final range = TemperatureRange(min: 37.91, max: 38.0);
      expect(chartMarkRowVisible(sexRowCenterOffsetK, range), isFalse);
      expect(chartMarkRowVisible(peakDotCenterOffsetK, range), isFalse);
      expect(chartMarkRowVisible(mucusRowCenterOffsetK, range), isFalse);
      expect(chartMarkRowVisible(mRowCenterOffsetK, range), isFalse);
    });

    test('the peak dot hides just below span 0.20 — its own row, alone', () {
      final range = TemperatureRange(min: 37.81, max: 38.0);
      expect(chartMarkRowVisible(peakDotCenterOffsetK, range), isFalse);
      expect(chartMarkRowVisible(mucusRowCenterOffsetK, range), isFalse);
    });

    test('rows hide independently — a hand-built mixed case at the floor', () {
      // Same 0.4 span as above but at the window floor: hiding is
      // min-anchored, not a rule pinned to one absolute scale position.
      final range = TemperatureRange(min: 34.0, max: 34.4);
      expect(chartMarkRowVisible(sexRowCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(peakDotCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mucusRowCenterOffsetK, range), isTrue);
      expect(chartMarkRowVisible(mRowCenterOffsetK, range), isTrue);
      expect(dayNumbersRowVisible(range), isTrue);
    });
  });

  group('dayNumbersRowVisible — bottom-anchored numbers rule', () {
    test('a span below 0.10 hides the numbers row', () {
      expect(
        dayNumbersRowVisible(TemperatureRange(min: 37.91, max: 38.0)),
        isFalse,
      );
      // Not pinned to one absolute position.
      expect(
        dayNumbersRowVisible(TemperatureRange(min: 36.0, max: 36.09)),
        isFalse,
      );
    });

    test(
      'a span of exactly 0.10 keeps the row (boundary equality visible)',
      () {
        expect(
          dayNumbersRowVisible(TemperatureRange(min: 37.9, max: 38.0)),
          isTrue,
        );
        expect(
          dayNumbersRowVisible(TemperatureRange(min: 34.0, max: 34.1)),
          isTrue,
        );
      },
    );

    test('every wider span keeps the row visible', () {
      expect(dayNumbersRowVisible(TemperatureRange.defaults), isTrue);
      expect(
        dayNumbersRowVisible(
          TemperatureRange(
            min: TemperatureRange.windowLower,
            max: TemperatureRange.windowUpper,
          ),
        ),
        isTrue,
      );
    });
  });

  group('arrow-up glyph placement (higher measurement before the peak)', () {
    test('the arrow candidate glyph paints BELOW the temperature dot', () {
      // The paper sheet writes the upward arrow under the column's dot:
      // position-below, not orientation change — the head keeps pointing
      // up at the dot it marks.
      const center = Offset(100, 200);
      final tip = arrowUpTipFor(center, radius: 3);

      expect(
        tip.dy,
        greaterThan(center.dy),
        reason: 'the glyph tip sits below the dot center',
      );
      expect(
        tip.dx,
        center.dx,
        reason: 'the glyph stays centered on the day column',
      );
    });
  });

  group('„Sicher unfruchtbare Zeit“ arrow glyph size', () {
    testWidgets('the legend sample scales with the chart glyph', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SuzArrowGlyph(color: const Color(0xFF000000))),
        ),
      );

      final sample = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(SuzArrowGlyph),
          matching: find.byType(CustomPaint),
        ),
      );
      // The sample box must carry the chart glyph's footprint — the very
      // Size the chart painter reports — next to its companion bar: the
      // 2 px bar sits at the 0.5 px left inset (see _SuzArrowGlyphPainter),
      // so the box is at least bar + inset + glyph wide, and at least the
      // glyph tall. Stated as proportions of the chart glyph's size, not
      // as bare absolutes.
      final glyphSize = SuzArrowDotPainter(
        color: const Color(0xFF000000),
      ).getSize(const FlSpot(0, 0));
      expect(
        sample.size.width,
        greaterThanOrEqualTo(glyphSize.width + 2.5),
        reason:
            'the bar (2 px) plus its 0.5 px inset precede the glyph '
            'in the sample box',
      );
      expect(
        sample.size.height,
        greaterThanOrEqualTo(glyphSize.height),
        reason:
            'the sample is at least as tall as the glyph '
            '(the bar spans the box\'s full height)',
      );
    });
  });
}
