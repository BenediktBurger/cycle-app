// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'entries.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Live stream of the tracked days (as pure domain models) — the single
/// source of truth behind Tagebuch, Zyklus and Statistik screens. Re-emits
/// on every write.

@ProviderFor(dailyEntries)
final dailyEntriesProvider = DailyEntriesProvider._();

/// Live stream of the tracked days (as pure domain models) — the single
/// source of truth behind Tagebuch, Zyklus and Statistik screens. Re-emits
/// on every write.

final class DailyEntriesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DailyEntry>>,
          List<DailyEntry>,
          Stream<List<DailyEntry>>
        >
    with $FutureModifier<List<DailyEntry>>, $StreamProvider<List<DailyEntry>> {
  /// Live stream of the tracked days (as pure domain models) — the single
  /// source of truth behind Tagebuch, Zyklus and Statistik screens. Re-emits
  /// on every write.
  DailyEntriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dailyEntriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dailyEntriesHash();

  @$internal
  @override
  $StreamProviderElement<List<DailyEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<DailyEntry>> create(Ref ref) {
    return dailyEntries(ref);
  }
}

String _$dailyEntriesHash() => r'2a04be3ebc3e8f0cbed01df2f828cbeb4945e58f';

/// Live stream of the user-placed marks (as pure domain models) — the read
/// side of the evaluation feature (Mode M, the counterpart to
/// [dailyEntriesProvider]). Re-emits on every mark write (add/remove);
/// consumers recompute the derived evaluation (baseline, circled higher
/// measurements, „Sicher unfruchtbare Zeit“) from it at render time —
/// never from a persisted copy, per ADR-0001.

@ProviderFor(marks)
final marksProvider = MarksProvider._();

/// Live stream of the user-placed marks (as pure domain models) — the read
/// side of the evaluation feature (Mode M, the counterpart to
/// [dailyEntriesProvider]). Re-emits on every mark write (add/remove);
/// consumers recompute the derived evaluation (baseline, circled higher
/// measurements, „Sicher unfruchtbare Zeit“) from it at render time —
/// never from a persisted copy, per ADR-0001.

final class MarksProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<CycleMark>>,
          List<CycleMark>,
          Stream<List<CycleMark>>
        >
    with $FutureModifier<List<CycleMark>>, $StreamProvider<List<CycleMark>> {
  /// Live stream of the user-placed marks (as pure domain models) — the read
  /// side of the evaluation feature (Mode M, the counterpart to
  /// [dailyEntriesProvider]). Re-emits on every mark write (add/remove);
  /// consumers recompute the derived evaluation (baseline, circled higher
  /// measurements, „Sicher unfruchtbare Zeit“) from it at render time —
  /// never from a persisted copy, per ADR-0001.
  MarksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'marksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$marksHash();

  @$internal
  @override
  $StreamProviderElement<List<CycleMark>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<CycleMark>> create(Ref ref) {
    return marks(ref);
  }
}

String _$marksHash() => r'5caa831b4920c0bd557c09b53a1df1d3f4295ff1';

/// Live stream of the measurement-method snapshots (as pure domain models)
/// — the state history of the TRACKED method ("from this day onwards").
/// Re-emits on every methods write; consumers derive the per-day effective
/// method from it (effectiveMeasurementMethod).

@ProviderFor(measurementMethods)
final measurementMethodsProvider = MeasurementMethodsProvider._();

/// Live stream of the measurement-method snapshots (as pure domain models)
/// — the state history of the TRACKED method ("from this day onwards").
/// Re-emits on every methods write; consumers derive the per-day effective
/// method from it (effectiveMeasurementMethod).

final class MeasurementMethodsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MeasurementMethodSnapshot>>,
          List<MeasurementMethodSnapshot>,
          Stream<List<MeasurementMethodSnapshot>>
        >
    with
        $FutureModifier<List<MeasurementMethodSnapshot>>,
        $StreamProvider<List<MeasurementMethodSnapshot>> {
  /// Live stream of the measurement-method snapshots (as pure domain models)
  /// — the state history of the TRACKED method ("from this day onwards").
  /// Re-emits on every methods write; consumers derive the per-day effective
  /// method from it (effectiveMeasurementMethod).
  MeasurementMethodsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'measurementMethodsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$measurementMethodsHash();

  @$internal
  @override
  $StreamProviderElement<List<MeasurementMethodSnapshot>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<MeasurementMethodSnapshot>> create(Ref ref) {
    return measurementMethods(ref);
  }
}

String _$measurementMethodsHash() =>
    r'da72cf769b6b6fffd0ba8079c6129da9db5cadce';

/// Live stream of the "Unfruchtbare Zeit am Zyklusanfang" entries (as pure
/// domain models). Re-emits on every write; consumers derive the per-cycle
/// effective entry from it (effectiveInfertileStartEntry).

@ProviderFor(infertileStartEntries)
final infertileStartEntriesProvider = InfertileStartEntriesProvider._();

/// Live stream of the "Unfruchtbare Zeit am Zyklusanfang" entries (as pure
/// domain models). Re-emits on every write; consumers derive the per-cycle
/// effective entry from it (effectiveInfertileStartEntry).

final class InfertileStartEntriesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<InfertileStartEntry>>,
          List<InfertileStartEntry>,
          Stream<List<InfertileStartEntry>>
        >
    with
        $FutureModifier<List<InfertileStartEntry>>,
        $StreamProvider<List<InfertileStartEntry>> {
  /// Live stream of the "Unfruchtbare Zeit am Zyklusanfang" entries (as pure
  /// domain models). Re-emits on every write; consumers derive the per-cycle
  /// effective entry from it (effectiveInfertileStartEntry).
  InfertileStartEntriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'infertileStartEntriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$infertileStartEntriesHash();

  @$internal
  @override
  $StreamProviderElement<List<InfertileStartEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<InfertileStartEntry>> create(Ref ref) {
    return infertileStartEntries(ref);
  }
}

String _$infertileStartEntriesHash() =>
    r'ac22f9a600bb730922888a56d98b8b157159d999';

/// The earliest moment the app tracked data: the minimum `createdAt` over
/// entries and measurement-method snapshots. A marks-only database anchors at
/// its earliest mark day because marks carry no timestamp.
///
/// The stream providers are watched only as invalidation triggers; the
/// streamed domain models carry no timestamps, so the anchor is read from the
/// tables.

@ProviderFor(earliestTrackedDataAt)
final earliestTrackedDataAtProvider = EarliestTrackedDataAtProvider._();

/// The earliest moment the app tracked data: the minimum `createdAt` over
/// entries and measurement-method snapshots. A marks-only database anchors at
/// its earliest mark day because marks carry no timestamp.
///
/// The stream providers are watched only as invalidation triggers; the
/// streamed domain models carry no timestamps, so the anchor is read from the
/// tables.

final class EarliestTrackedDataAtProvider
    extends
        $FunctionalProvider<
          AsyncValue<DateTime?>,
          DateTime?,
          FutureOr<DateTime?>
        >
    with $FutureModifier<DateTime?>, $FutureProvider<DateTime?> {
  /// The earliest moment the app tracked data: the minimum `createdAt` over
  /// entries and measurement-method snapshots. A marks-only database anchors at
  /// its earliest mark day because marks carry no timestamp.
  ///
  /// The stream providers are watched only as invalidation triggers; the
  /// streamed domain models carry no timestamps, so the anchor is read from the
  /// tables.
  EarliestTrackedDataAtProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'earliestTrackedDataAtProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$earliestTrackedDataAtHash();

  @$internal
  @override
  $FutureProviderElement<DateTime?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<DateTime?> create(Ref ref) {
    return earliestTrackedDataAt(ref);
  }
}

String _$earliestTrackedDataAtHash() =>
    r'a5ca29f8aaca94c23731144d507940d60565674d';
