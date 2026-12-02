// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cycle.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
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

@ProviderFor(derivedCycleData)
final derivedCycleDataProvider = DerivedCycleDataProvider._();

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

final class DerivedCycleDataProvider
    extends
        $FunctionalProvider<
          DerivedCycleData,
          DerivedCycleData,
          DerivedCycleData
        >
    with $Provider<DerivedCycleData> {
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
  DerivedCycleDataProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'derivedCycleDataProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$derivedCycleDataHash();

  @$internal
  @override
  $ProviderElement<DerivedCycleData> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DerivedCycleData create(Ref ref) {
    return derivedCycleData(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DerivedCycleData value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DerivedCycleData>(value),
    );
  }
}

String _$derivedCycleDataHash() => r'3fb6504c68719d99acf7e8a8d04268867f04a0b7';

/// The cycle chart's jump-to-date affordance. The button lives in the Zyklus
/// AppBar's actions (next to the info action — a row of its own above the
/// chart wasted vertical space), but the jump logic needs the chart's scroll
/// state (the viewport/column geometry, the day mapping and the scroll
/// controller all live on the chart state), so the chart state registers its
/// action here while mounted and clears it again on dispose. Null while no
/// chart is on screen (entries still loading, no data) — the AppBar hides
/// the button then.

@ProviderFor(CycleChartJumpNotifier)
final cycleChartJumpProvider = CycleChartJumpNotifierProvider._();

/// The cycle chart's jump-to-date affordance. The button lives in the Zyklus
/// AppBar's actions (next to the info action — a row of its own above the
/// chart wasted vertical space), but the jump logic needs the chart's scroll
/// state (the viewport/column geometry, the day mapping and the scroll
/// controller all live on the chart state), so the chart state registers its
/// action here while mounted and clears it again on dispose. Null while no
/// chart is on screen (entries still loading, no data) — the AppBar hides
/// the button then.
final class CycleChartJumpNotifierProvider
    extends
        $NotifierProvider<
          CycleChartJumpNotifier,
          void Function(BuildContext context)?
        > {
  /// The cycle chart's jump-to-date affordance. The button lives in the Zyklus
  /// AppBar's actions (next to the info action — a row of its own above the
  /// chart wasted vertical space), but the jump logic needs the chart's scroll
  /// state (the viewport/column geometry, the day mapping and the scroll
  /// controller all live on the chart state), so the chart state registers its
  /// action here while mounted and clears it again on dispose. Null while no
  /// chart is on screen (entries still loading, no data) — the AppBar hides
  /// the button then.
  CycleChartJumpNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cycleChartJumpProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cycleChartJumpNotifierHash();

  @$internal
  @override
  CycleChartJumpNotifier create() => CycleChartJumpNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void Function(BuildContext context)? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<void Function(BuildContext context)?>(value),
    );
  }
}

String _$cycleChartJumpNotifierHash() =>
    r'48fc0feea50dd31cafba9850132e5c1bbc92193f';

/// The cycle chart's jump-to-date affordance. The button lives in the Zyklus
/// AppBar's actions (next to the info action — a row of its own above the
/// chart wasted vertical space), but the jump logic needs the chart's scroll
/// state (the viewport/column geometry, the day mapping and the scroll
/// controller all live on the chart state), so the chart state registers its
/// action here while mounted and clears it again on dispose. Null while no
/// chart is on screen (entries still loading, no data) — the AppBar hides
/// the button then.

abstract class _$CycleChartJumpNotifier
    extends $Notifier<void Function(BuildContext context)?> {
  void Function(BuildContext context)? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              void Function(BuildContext context)?,
              void Function(BuildContext context)?
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                void Function(BuildContext context)?,
                void Function(BuildContext context)?
              >,
              void Function(BuildContext context)?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The day whose options panel is shown on the Zyklus screen (null = no
/// panel). Chart taps (the curve, the marks row, the signal-row cells)
/// write here instead of pushing a modal route, so tapping ANOTHER day
/// retargets the panel in place — the first day's marks are never
/// deselected by a dismissal — and the panel's close button clears it.
/// UTC-midnight normalized on write (DateOnly convention, checked nowhere:
/// every writer is a chart day mapping). In-memory only: the panel is a
/// view-mode, not data.

@ProviderFor(CycleDayPanelNotifier)
final cycleDayPanelProvider = CycleDayPanelNotifierProvider._();

/// The day whose options panel is shown on the Zyklus screen (null = no
/// panel). Chart taps (the curve, the marks row, the signal-row cells)
/// write here instead of pushing a modal route, so tapping ANOTHER day
/// retargets the panel in place — the first day's marks are never
/// deselected by a dismissal — and the panel's close button clears it.
/// UTC-midnight normalized on write (DateOnly convention, checked nowhere:
/// every writer is a chart day mapping). In-memory only: the panel is a
/// view-mode, not data.
final class CycleDayPanelNotifierProvider
    extends $NotifierProvider<CycleDayPanelNotifier, DateTime?> {
  /// The day whose options panel is shown on the Zyklus screen (null = no
  /// panel). Chart taps (the curve, the marks row, the signal-row cells)
  /// write here instead of pushing a modal route, so tapping ANOTHER day
  /// retargets the panel in place — the first day's marks are never
  /// deselected by a dismissal — and the panel's close button clears it.
  /// UTC-midnight normalized on write (DateOnly convention, checked nowhere:
  /// every writer is a chart day mapping). In-memory only: the panel is a
  /// view-mode, not data.
  CycleDayPanelNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cycleDayPanelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cycleDayPanelNotifierHash();

  @$internal
  @override
  CycleDayPanelNotifier create() => CycleDayPanelNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime?>(value),
    );
  }
}

String _$cycleDayPanelNotifierHash() =>
    r'3e4f60a07ffc40628aa6d64f72ebdb42cccfb16a';

/// The day whose options panel is shown on the Zyklus screen (null = no
/// panel). Chart taps (the curve, the marks row, the signal-row cells)
/// write here instead of pushing a modal route, so tapping ANOTHER day
/// retargets the panel in place — the first day's marks are never
/// deselected by a dismissal — and the panel's close button clears it.
/// UTC-midnight normalized on write (DateOnly convention, checked nowhere:
/// every writer is a chart day mapping). In-memory only: the panel is a
/// view-mode, not data.

abstract class _$CycleDayPanelNotifier extends $Notifier<DateTime?> {
  DateTime? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DateTime?, DateTime?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DateTime?, DateTime?>,
              DateTime?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
