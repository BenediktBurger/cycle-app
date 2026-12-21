/// The shared derivation, chart jump and day-panel state of the cycle screen.
library;

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/marks.dart';
import '../domain/models.dart';
import '../domain/statistics.dart';
import 'clock.dart';
import 'entries.dart';
import 'settable_setting.dart';

part 'cycle.g.dart';

/// The one derived grouping+evaluation pass behind the Tagebuch, Zyklus and
/// Statistik screens: each faces its data through the SAME
/// [DerivedCycleData] instance, so a mark write or entry write re-derives it
/// once and the passing tabs (kept mounted in the app shell) read the cached
/// result instead of each re-grouping per build.
///
/// Masked stream reads: a stream still loading (or failed) drains as empty
/// data here — the same shape the screens' own masked reads consume.
/// The marks ERROR itself stays a render concern of the screens — they keep
/// their own unmasked [marksProvider] watches to surface the retry.
///
/// The derivation pins the clock at derivation time (`nowProvider`), so the
/// "today" of the span extension is refreshed on every entries/marks
/// emission; until the next emission the value can lag the wall clock by up
/// to one calendar day — an accepted staleness window, not worth timer
/// machinery.
///
/// KeepAlive on top of the autoDispose streams: the cached derivation lives
/// as long as the process, exactly what "the passing tabs read the cached
/// result" needs.
@Riverpod(keepAlive: true)
DerivedCycleData derivedCycleData(Ref ref) {
  final entries = ref.watch(dailyEntriesProvider).value;
  final marks = ref.watch(marksProvider).value;
  return deriveCycleData(
    entries ?? const <DailyEntry>[],
    marks ?? const <CycleMark>[],
    today: ref.watch(nowProvider)(),
  );
}

/// The cycle chart's jump-to-date affordance. The button lives in the Zyklus
/// AppBar's actions (next to the info action — a row of its own above the
/// chart wasted vertical space), but the jump logic needs the chart's scroll
/// state (the viewport/column geometry, the day mapping and the scroll
/// controller all live on the chart state), so the chart state registers its
/// action here while mounted and clears it again on dispose. Null while no
/// chart is on screen (entries still loading, no data) — the AppBar hides
/// the button then.
@Riverpod(keepAlive: true)
class CycleChartJumpNotifier extends _$CycleChartJumpNotifier
    implements SettableSetting<void Function(BuildContext)?> {
  @override
  void Function(BuildContext context)? build() => null;
  @override
  void set(void Function(BuildContext context)? value) => state = value;
}

/// The day whose options panel is shown on the Zyklus screen (null = no
/// panel). Chart taps (the curve, the marks row, the signal-row cells)
/// write here instead of pushing a modal route, so tapping ANOTHER day
/// retargets the panel in place — the first day's marks are never
/// deselected by a dismissal — and the panel's close button clears it.
/// UTC-midnight normalized on write (DateOnly convention, checked nowhere:
/// every writer is a chart day mapping). In-memory only: the panel is a
/// view-mode, not data.
@Riverpod(keepAlive: true)
class CycleDayPanelNotifier extends _$CycleDayPanelNotifier
    implements SettableSetting<DateTime?> {
  @override
  DateTime? build() => null;
  @override
  void set(DateTime? value) => state = value;
}
