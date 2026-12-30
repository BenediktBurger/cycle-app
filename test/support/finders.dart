// Shared finders and chart-view-state helpers for the widget tests — the
// interaction helpers the chart and shell tests kept copy-pasting.
import 'dart:math' as math;

import 'package:cycle_app/ui/bleeding_symbol.dart';
import 'package:cycle_app/ui/cycle_marks.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// The navigation shell carries each tab's label exactly once per surface;
/// scoping the taps here keeps them unambiguous even though every screen
/// (and its AppBar) is mounted at once — the shell keeps all tabs mounted in
/// an IndexedStack, so a bare find.text(label) matches the bar's/rail's
/// destination AND the mounted screen's AppBar title (tree order puts the
/// AppBar first, so a bare .first tap would miss). Both adaptive surfaces
/// match: the bottom NavigationBar (phone portrait) and the NavigationRail
/// (wide/landscape shell, width >= 720) — the shell test pins which one
/// renders at which size, this finder only needs to tap through either.
Finder navLabel(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is NavigationBar || w is NavigationRail),
  matching: find.text(label),
);

/// The non-modal day options panel on the cycle screen: keyed card the
/// Zyklus screen docks at the bottom of the surface in front of the chart
/// list while a tapped day's options are showing.
Finder cycleDayPanel() => find.byKey(const ValueKey('cycleDayPanel'));

/// The day options panel's "edit day" icon button (the form-jump affordance
/// in the panel header next to the day label and the close button).
Finder cycleDayPanelEditButton() =>
    find.byKey(const ValueKey('cycleDayPanelEdit'));

/// The Zyklus screen's vertical list scroller (the horizontal chart
/// scroller is excluded by direction). Offstage tabs are skipped
/// by default, so in the full-app scope this still matches once — if a
/// tree carries more than one vertical scroller in view, scope the finder
/// to the screen's descendant.
Finder cycleListScroller() => find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

/// The horizontal scroll view that carries the chart block. Callers that
/// share the tree with other screens (the tab shell keeps every tab
/// mounted) wrap this in a ZyklusScreen-scoped descendant finder.
Finder chartScrollView() => find.byWidgetPredicate(
  (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
);

/// A chart-block recording-row cell: [row] = signal key (e.g. `bleeding`,
/// `cervix`, `disturbance`), [index] = the day column.
Finder chartCell(int index, String row) =>
    find.byKey(ValueKey('${row}Cell-$index'));

/// The row's header-corner prototype cell outside the day columns.
Finder chartCellCorner(String row) => find.byKey(ValueKey('${row}Corner'));

/// A finder scoped inside a chart-block cell.
Finder chartCellContent(int index, String row, Finder inner) =>
    find.descendant(of: chartCell(index, row), matching: inner);

/// A diary entry-form chip: [group] is the chip row's key group (`bleeding`,
/// `disturbance`, `mucusSign`, `mucusQuality`, `cervixPosition`,
/// `cervixOpening`, `cervixFirmness`, `sexTiming`, `pain`) and [value] the
/// option token — the domain enum's `.name` (e.g. bleeding `none`…`maximum`,
/// sex timing `start`/`middle`/`end`, pain `breast`/`mittelschmerz`, whose
/// row has no enum of its own), or `unset` for the mucus sign row's
/// "no sign" chip. The cervix rows' leading unset chips ("—") carry no key
/// (the mucus sign row's does, via the `unset` value above), and the
/// mucusQuality chips only exist while the S sign is selected (the row
/// wrapper is keyed `mucusQualityRow`).
///
/// The Tagebuch screen mounts exactly once (the shell's IndexedStack keeps
/// every tab built, but offstage tabs are skipped by default finders), so a
/// bare key matches once whenever the diary tab is in view; tests that
/// reach the form from a shell-level scope keep their existing
/// TagebuchScreen-descendant wrapper around this finder.
Finder diaryChip(String group, String value) =>
    find.byKey(ValueKey('${group}Chip-$value'));

/// The entry form's temperature input (the BBT wheel, the form's first
/// field).
Finder diaryTemperatureField() =>
    find.byKey(const ValueKey('diaryTemperatureField'));

/// The temperature wheel's scroller (the drag target of the wheel tests).
Finder diaryTemperatureWheel() =>
    find.byKey(const ValueKey('diaryTemperatureWheel'));

/// The temperature clear button — present only in the wheel's solid state
/// (the shown value is the day's own, stored or just committed).
Finder diaryTemperatureClearButton() =>
    find.byKey(const ValueKey('diaryTemperatureClearButton'));

/// The stored-value note below the wheel — present only while the stored
/// temperature differs from the wheel's nearest grid step.
Finder diaryTemperatureStoredNote() =>
    find.byKey(const ValueKey('diaryTemperatureStoredNote'));

/// The rendered label nearest the temperature wheel's vertical centre —
/// the value the wheel is currently resting on, whether stored, suggested
/// or the default. Its `data` is the locale-formatted grid value. Candidates
/// must parse as bare numbers, so the selected item's unit Text (same dy as
/// the number) can never win the nearest-centre tie.
Text diaryTemperatureCenteredLabel(WidgetTester tester) {
  final wheel = diaryTemperatureWheel();
  final wheelBox = tester.renderObject<RenderBox>(wheel);
  final wheelCenter = wheelBox
      .localToGlobal(wheelBox.size.center(Offset.zero))
      .dy;
  final candidates = find
      .descendant(of: wheel, matching: find.byType(Text))
      .evaluate()
      .where((element) {
        final data = (element.widget as Text).data;
        return data != null &&
            double.tryParse(data.replaceAll(',', '.')) != null;
      })
      .toList();
  var best = candidates.first.widget as Text;
  var bestDistance = double.infinity;
  for (final element in candidates) {
    final box = element.renderObject! as RenderBox;
    final distance =
        (box.localToGlobal(box.size.center(Offset.zero)).dy - wheelCenter)
            .abs();
    if (distance < bestDistance) {
      bestDistance = distance;
      best = element.widget as Text;
    }
  }
  return best;
}

/// The grid value the temperature wheel is currently resting on, in the
/// pinned locale's formatting — the round-trip signal for the form-level
/// wheel tests (the wheel always renders, so this never returns null).
String diaryTemperatureCenteredValue(WidgetTester tester) =>
    diaryTemperatureCenteredLabel(tester).data!;

/// The wheel's solid state: a value is committed for the day. The state
/// carrier is the selection bar — its rules render the scheme's primary
/// colour — and the clear button is present as the redundant second signal.
/// False means gray (a suggestion or the default centre is shown; nothing
/// is stored for the day).
bool diaryTemperatureWheelSolid(WidgetTester tester) {
  final context = tester.element(diaryTemperatureWheel());
  final barRules = find.descendant(
    of: find.byKey(const ValueKey('diaryTemperatureWheelBar')),
    matching: find.byWidgetPredicate((w) => w is Container && w.color != null),
  );
  return barRules.evaluate().isNotEmpty &&
      barRules.evaluate().every(
        (rule) =>
            (rule.widget as Container).color ==
            Theme.of(context).colorScheme.primary,
      ) &&
      diaryTemperatureClearButton().evaluate().isNotEmpty;
}

/// The entry form's measured-time button: visible while a temperature
/// value is present, showing the recorded time (or "not set").
Finder measuredTimeField() => find.byKey(const ValueKey('measuredTimeField'));

/// The entry form's bottom save button — NOT the AppBar's save action,
/// which carries its own `diarySaveAction` key.
Finder diarySaveButton() => find.byKey(const ValueKey('diarySaveButton'));

/// A mark chip in the day options panel: [markType] is the mark-type token
/// (`cycleStart`, `mucusPeakDay`, `temperatureRise`, `suzEvening`,
/// `suzMorning`, `ignoreTemperature`) — the panel keys every chip
/// `cycleSheetChip-<token>`, so the finder argument follows the domain's
/// mark vocabulary instead of the chip's static label. The
/// temperature-exclusion chip carries its chip key too, inside the keyed
/// `cycleSheetExcludeGroup` cell of the shared grid; the group key stays
/// available for tests that scope at the whole group.
///
/// The chip keys are unique in the tree (mark chips render only in the
/// panel, whose presence a test already ensures before a tap), so a bare
/// key matches once; a test sharing the tree with a retargeted open
/// panel must gate the tap behind the day tap that opens it, as everywhere
/// else in the cycle-list harnesses.
Finder cycleSheetChip(String markType) =>
    find.byKey(ValueKey('cycleSheetChip-$markType'));

/// The rise-consistency dialog's Keep choice (keeps the just-placed,
/// inconsistent temperature-rise mark standing — same effect as dismissing).
Finder cycleSheetRiseKeepButton() =>
    find.byKey(const ValueKey('cycleSheetRiseKeepButton'));

/// The rise-consistency dialog's Remove choice (removes the just-placed
/// temperature-rise mark through the toggle path).
Finder cycleSheetRiseRemoveButton() =>
    find.byKey(const ValueKey('cycleSheetRiseRemoveButton'));

// --- settings screen -------------------------------------------------------

/// The settings screen's language switcher (the `SegmentedButton<String>`
/// heading the language card).
///
/// The screen mounts once, and default finders skip the IndexedStack's
/// offstage tabs, so a bare key matches once whenever the settings tab is
/// in view — but it stays resolvable UNDER a pushed route (the about page,
/// an import dialog), since those leave the settings screen on stage; a
/// test sharing the tree with such an overlay scopes through it.
Finder settingsLanguageSwitcher() =>
    find.byKey(const ValueKey('languageSwitcher'));

/// One segment of the language switcher: [value] is the switcher's model
/// token (`'system'`/`'de'`/`'en'` — the segment model strings, not the
/// label wording). The key lives on the segment's label Text (a
/// ButtonSegment cannot carry a key, and the rendered segment is an
/// unkeyed TextButton — see settings.dart); it is sought as the
/// switcher-scoped descendant so the tap cannot land anywhere else.
Finder settingsLanguageSegment(String value) => find.descendant(
  of: settingsLanguageSwitcher(),
  matching: find.byKey(ValueKey('languageSegment-$value')),
);

/// The settings screen's theme-mode switcher (the
/// `SegmentedButton<ThemeMode>` heading the theme card) — same
/// mounting/offstage story as settingsLanguageSwitcher above.
Finder settingsThemeSwitcher() => find.byKey(const ValueKey('themeSwitcher'));

/// One segment of the theme-mode switcher: [value] is the ThemeMode enum
/// name (`'system'`/`'light'`/`'dark'`), not the label wording. Key rides on
/// the segment label Text, scoped inside the switcher (mirrors
/// settingsLanguageSegment above).
Finder settingsThemeSegment(String value) => find.descendant(
  of: settingsThemeSwitcher(),
  matching: find.byKey(ValueKey('themeSegment-$value')),
);

/// The settings pane's Export launch button (the download action of the
/// export card).
Finder settingsExportButton() =>
    find.byKey(const ValueKey('settingsExportButton'));

/// The settings pane's Import launch button (opens the import dialog).
Finder settingsImportJsonButton() =>
    find.byKey(const ValueKey('settingsImportJsonButton'));

/// The drip CSV import card's launch button — distinct from the dialog's
/// apply action, which shares the l10n label and is scoped through the
/// AlertDialog where needed.
Finder settingsImportDripButton() =>
    find.byKey(const ValueKey('settingsImportDripButton'));

/// The PDF export card's save button (generates the document and hands it
/// to the save-as dialog; the card carries the summary line, the anonymize
/// switch and the save+share action row — see [pdfExportShareButton]).
Finder pdfExportButton() => find.byKey(const ValueKey('pdfExportButton'));

/// The PDF export card's share button (the second hand-off next to the
/// save button: same generated document, system share sheet instead of the
/// save-as dialog). It renders only where the platform can share files
/// (`canShareFile`).
Finder pdfExportShareButton() =>
    find.byKey(const ValueKey('pdfExportShareButton'));

/// The PDF export card's anonymize switch (card-local state; it never
/// writes a provider or settings row).
Finder pdfExportAnonymizeSwitch() =>
    find.byKey(const ValueKey('pdfExportAnonymizeSwitch'));

/// The cycle-selection sub-page's confirm button: applies the toggled
/// selection back onto the card — distinct from the All/None shortcuts
/// that only change the page's rows.
Finder pdfExportSelectionConfirmButton() =>
    find.byKey(const ValueKey('pdfExportSelectionConfirmButton'));

/// The color-scheme brightness actually materialized by the running app,
/// taken from the shell's Scaffold (below the MaterialApp theme wiring).
Brightness materializedBrightness(WidgetTester tester) {
  final scaffoldContext = tester.element(find.byType(Scaffold).first);
  return Theme.of(scaffoldContext).colorScheme.brightness;
}

/// The full LineChartData of the (single) chart on screen.
LineChartData chartData(WidgetTester tester) =>
    tester.widget<LineChart>(find.byType(LineChart)).data;

/// The Material scheme the chart renders with (the app's ThemeData from
/// the harness MaterialApp).
ColorScheme chartScheme(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!.colorScheme;

/// The dot-only bars (invisible line) whose per-spot dot painters decide
/// how each temperature renders.
List<LineChartBarData> dotBars(WidgetTester tester) =>
    chartData(tester).lineBarsData.where((bar) {
      final color = bar.color;
      return color == null || color.a == 0;
    }).toList();

/// The dot painter for a day index, or null when the day has no temperature
/// point on the chart.
FlDotPainter? dotPainterOrNull(WidgetTester tester, int dayIndex) {
  for (final bar in dotBars(tester)) {
    for (var i = 0; i < bar.spots.length; i++) {
      final spot = bar.spots[i];
      if (spot.x.round() == dayIndex) {
        return bar.dotData.getDotPainter(spot, 0, bar, i);
      }
    }
  }
  return null;
}

/// The dot painter the chart would use for the temperature dot of [dayIndex]
/// (fails when that day has no temperature point on the chart).
FlDotPainter dotPainter(WidgetTester tester, int dayIndex) {
  final painter = dotPainterOrNull(tester, dayIndex);
  if (painter == null) fail('no temperature dot at day index $dayIndex');
  return painter;
}

/// The evaluation-candidate dot kinds, keyed by day index: which days render
/// a RING (circled candidate) and which an ARROW (first-higher candidate).
/// Days outside both sets have plain (or no) temperature dots.
({Set<int> rings, Set<int> arrows}) candidateKinds(WidgetTester tester) {
  var maxDay = -1;
  for (final bar in dotBars(tester)) {
    for (final spot in bar.spots) {
      maxDay = math.max(maxDay, spot.x.round());
    }
  }
  final kinds = (rings: <int>{}, arrows: <int>{});
  for (var day = 0; day <= maxDay; day++) {
    final painter = dotPainterOrNull(tester, day);
    if (painter is RingDotPainter) kinds.rings.add(day);
    if (painter is ArrowUpDotPainter) kinds.arrows.add(day);
  }
  return kinds;
}

/// The tooltip messages rendered under [of] — the localized row/corner names
/// (and header-prototype names) the chart's rail slots carry.
List<String> tooltipMessages(WidgetTester tester, Finder of) => tester
    .widgetList<Tooltip>(
      find.descendant(of: of, matching: find.byType(Tooltip)),
    )
    .map((t) => t.message!)
    .toList();

/// The day/cycle header label cell of day column [index].
Finder dayLabel(int index) => find.byKey(ValueKey('dayLabel-$index'));

/// The text [text] inside day column [index]'s day label cell.
Finder dayLabelText(int index, String text) =>
    find.descendant(of: dayLabel(index), matching: find.text(text));

/// The rendered global x of [dayIndex]'s chart dot: the chart maps its x
/// domain linearly onto the plot area, which spans the chart widget's full
/// width — the stripless scroll content starts at the plot's left edge (the
/// frozen rail sits outside).
double chartDotX(WidgetTester tester, int dayIndex) {
  final rect = tester.getRect(find.byType(LineChart));
  final data = chartData(tester);
  final t = (dayIndex - data.minX) / (data.maxX - data.minX);
  return rect.left + t * rect.width;
}

/// The rendered global x of the left border of [dayIndex]'s chart column.
double chartDayLeftEdge(WidgetTester tester, int dayIndex) {
  final rect = tester.getRect(find.byType(LineChart));
  final data = chartData(tester);
  final t = (dayIndex - 0.5 - data.minX) / (data.maxX - data.minX);
  return rect.left + t * rect.width;
}

/// The rendered global x of the right border of [dayIndex]'s chart column.
double chartDayRightEdge(WidgetTester tester, int dayIndex) {
  final rect = tester.getRect(find.byType(LineChart));
  final data = chartData(tester);
  final t = (dayIndex + 0.5 - data.minX) / (data.maxX - data.minX);
  return rect.left + t * rect.width;
}

/// Asserts the shared painted-text contract for a beginning-of-cycle label
/// and an ordinal chip text: both start at [boundaryLeft] plus the shared
/// 4 px inset, render at the same height, and use the explicit 9 px / 1.0
/// annotation style.
void expectSharedChartAnnotationText({
  required WidgetTester tester,
  required Finder labelText,
  required Finder chipText,
  required double boundaryLeft,
  required String scenario,
}) {
  final labelRect = tester.getRect(labelText);
  final chipRect = tester.getRect(chipText);
  final expectedLeft = boundaryLeft + 4;
  expect(
    labelRect.left,
    closeTo(expectedLeft, 0.5),
    reason:
        '$scenario: the label painted text starts at the cycle boundary '
        'plus the shared 4 px inset',
  );
  expect(
    chipRect.left,
    closeTo(expectedLeft, 0.5),
    reason:
        '$scenario: the ordinal painted text starts at the cycle boundary '
        'plus the shared 4 px inset',
  );
  expect(
    labelRect.height,
    closeTo(chipRect.height, 0.5),
    reason:
        '$scenario: the tight label row must not scale the text below the '
        'ordinal chip\'s rendered size',
  );
  for (final style in [
    tester.widget<Text>(labelText).style!,
    tester.widget<Text>(chipText).style!,
  ]) {
    expect(style.fontSize, 9);
    expect(style.height, 1.0);
  }
}

/// The in-plot mucus-peak dot of [dayIndex].
Finder inPlotPeakDot(int dayIndex) =>
    find.byKey(ValueKey('inPlotPeakDot-$dayIndex'));

/// The in-plot evaluation day-number glyph of [dayIndex] carrying [number].
Finder dayNumberGlyph(int dayIndex, int number) =>
    find.byKey(ValueKey('inPlotDayNumber-$dayIndex-$number'));

/// The number rendered in-plot at [dayIndex], or null when none: the
/// glyphs key their value (`inPlotDayNumber-$index-$n`), so absence is a
/// prefix sweep.
String? numberUnder(WidgetTester tester, int dayIndex) {
  final prefix = 'inPlotDayNumber-$dayIndex-';
  final numbers = [
    for (final widget in tester.widgetList(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(prefix),
      ),
    ))
      (widget.key! as ValueKey<String>).value.substring(prefix.length),
  ];
  return numbers.isEmpty ? null : numbers.single;
}

/// All bleed-fill regions (the shared symbol's fill widgets) inside the
/// bleeding cell of [index]: the solid bottom bar of a menstruation-level
/// day, or the dots of a spotting day.
Finder bleedingFills(int index) => find.descendant(
  of: chartCell(index, 'bleeding'),
  matching: find.byType(BleedingFill),
);
