// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Locale of the whole app: `null` (the default) means "follow the system
/// language", a non-null value is an explicit choice from the settings
/// language switcher that wins over the platform.
///
/// With null, `main.CycleApp` leaves `MaterialApp.locale` unset, so
/// Flutter's locale resolution matches the platform language against the
/// supported de/en set and falls back to the first supported locale —
/// English — for any other device language (ADR-0007; the list lives in
/// main.dart and the resolution story in its comment).
///
/// Persisted: an entry in the hydration registrar's table (below) fills
/// this provider from the app_settings snapshot and echoes every change
/// back to the table.

@ProviderFor(LocaleNotifier)
final localeProvider = LocaleNotifierProvider._();

/// Locale of the whole app: `null` (the default) means "follow the system
/// language", a non-null value is an explicit choice from the settings
/// language switcher that wins over the platform.
///
/// With null, `main.CycleApp` leaves `MaterialApp.locale` unset, so
/// Flutter's locale resolution matches the platform language against the
/// supported de/en set and falls back to the first supported locale —
/// English — for any other device language (ADR-0007; the list lives in
/// main.dart and the resolution story in its comment).
///
/// Persisted: an entry in the hydration registrar's table (below) fills
/// this provider from the app_settings snapshot and echoes every change
/// back to the table.
final class LocaleNotifierProvider
    extends $NotifierProvider<LocaleNotifier, Locale?> {
  /// Locale of the whole app: `null` (the default) means "follow the system
  /// language", a non-null value is an explicit choice from the settings
  /// language switcher that wins over the platform.
  ///
  /// With null, `main.CycleApp` leaves `MaterialApp.locale` unset, so
  /// Flutter's locale resolution matches the platform language against the
  /// supported de/en set and falls back to the first supported locale —
  /// English — for any other device language (ADR-0007; the list lives in
  /// main.dart and the resolution story in its comment).
  ///
  /// Persisted: an entry in the hydration registrar's table (below) fills
  /// this provider from the app_settings snapshot and echoes every change
  /// back to the table.
  LocaleNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localeNotifierHash();

  @$internal
  @override
  LocaleNotifier create() => LocaleNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Locale? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Locale?>(value),
    );
  }
}

String _$localeNotifierHash() => r'fe6084f2f6d91db3c29d592c995c79946e62d005';

/// Locale of the whole app: `null` (the default) means "follow the system
/// language", a non-null value is an explicit choice from the settings
/// language switcher that wins over the platform.
///
/// With null, `main.CycleApp` leaves `MaterialApp.locale` unset, so
/// Flutter's locale resolution matches the platform language against the
/// supported de/en set and falls back to the first supported locale —
/// English — for any other device language (ADR-0007; the list lives in
/// main.dart and the resolution story in its comment).
///
/// Persisted: an entry in the hydration registrar's table (below) fills
/// this provider from the app_settings snapshot and echoes every change
/// back to the table.

abstract class _$LocaleNotifier extends $Notifier<Locale?> {
  Locale? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Locale?, Locale?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Locale?, Locale?>,
              Locale?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Theme mode of the whole app: `ThemeMode.system` (the default) follows the
/// device brightness setting, an explicit light/dark choice from the settings
/// switcher wins over the platform. The light/dark `ThemeData`s themselves
/// live in `main.CycleApp` (both derived from one seed color).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

@ProviderFor(ThemeModeNotifier)
final themeModeProvider = ThemeModeNotifierProvider._();

/// Theme mode of the whole app: `ThemeMode.system` (the default) follows the
/// device brightness setting, an explicit light/dark choice from the settings
/// switcher wins over the platform. The light/dark `ThemeData`s themselves
/// live in `main.CycleApp` (both derived from one seed color).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
final class ThemeModeNotifierProvider
    extends $NotifierProvider<ThemeModeNotifier, ThemeMode> {
  /// Theme mode of the whole app: `ThemeMode.system` (the default) follows the
  /// device brightness setting, an explicit light/dark choice from the settings
  /// switcher wins over the platform. The light/dark `ThemeData`s themselves
  /// live in `main.CycleApp` (both derived from one seed color).
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below).
  ThemeModeNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'themeModeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$themeModeNotifierHash();

  @$internal
  @override
  ThemeModeNotifier create() => ThemeModeNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ThemeMode value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ThemeMode>(value),
    );
  }
}

String _$themeModeNotifierHash() => r'dcef87d43497ac11ec2f47751066d63f48d64b9e';

/// Theme mode of the whole app: `ThemeMode.system` (the default) follows the
/// device brightness setting, an explicit light/dark choice from the settings
/// switcher wins over the platform. The light/dark `ThemeData`s themselves
/// live in `main.CycleApp` (both derived from one seed color).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

abstract class _$ThemeModeNotifier extends $Notifier<ThemeMode> {
  ThemeMode build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ThemeMode, ThemeMode>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ThemeMode, ThemeMode>,
              ThemeMode,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The cycle chart's temperature display range ("Temperaturbereich"
/// settings card): the FIXED y bounds the chart's plot and the frozen
/// rail's scale share — settings-selectable, default 36–38 °C. Readings
/// outside the range are not rendered: their dots are skipped and the
/// curve's drawable line pieces clip at the boundary crossings (see
/// lib/domain/cycle_curve.dart); the scale never stretches to fit an outlier.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
/// The °C unit stays the unit of record —
/// a later Fahrenheit display conversion would happen above this provider.

@ProviderFor(TemperatureRangeNotifier)
final temperatureRangeProvider = TemperatureRangeNotifierProvider._();

/// The cycle chart's temperature display range ("Temperaturbereich"
/// settings card): the FIXED y bounds the chart's plot and the frozen
/// rail's scale share — settings-selectable, default 36–38 °C. Readings
/// outside the range are not rendered: their dots are skipped and the
/// curve's drawable line pieces clip at the boundary crossings (see
/// lib/domain/cycle_curve.dart); the scale never stretches to fit an outlier.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
/// The °C unit stays the unit of record —
/// a later Fahrenheit display conversion would happen above this provider.
final class TemperatureRangeNotifierProvider
    extends $NotifierProvider<TemperatureRangeNotifier, TemperatureRange> {
  /// The cycle chart's temperature display range ("Temperaturbereich"
  /// settings card): the FIXED y bounds the chart's plot and the frozen
  /// rail's scale share — settings-selectable, default 36–38 °C. Readings
  /// outside the range are not rendered: their dots are skipped and the
  /// curve's drawable line pieces clip at the boundary crossings (see
  /// lib/domain/cycle_curve.dart); the scale never stretches to fit an outlier.
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below).
  /// The °C unit stays the unit of record —
  /// a later Fahrenheit display conversion would happen above this provider.
  TemperatureRangeNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'temperatureRangeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$temperatureRangeNotifierHash();

  @$internal
  @override
  TemperatureRangeNotifier create() => TemperatureRangeNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TemperatureRange value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TemperatureRange>(value),
    );
  }
}

String _$temperatureRangeNotifierHash() =>
    r'dd8f555f05696e85b9216726184a4be5add95faa';

/// The cycle chart's temperature display range ("Temperaturbereich"
/// settings card): the FIXED y bounds the chart's plot and the frozen
/// rail's scale share — settings-selectable, default 36–38 °C. Readings
/// outside the range are not rendered: their dots are skipped and the
/// curve's drawable line pieces clip at the boundary crossings (see
/// lib/domain/cycle_curve.dart); the scale never stretches to fit an outlier.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
/// The °C unit stays the unit of record —
/// a later Fahrenheit display conversion would happen above this provider.

abstract class _$TemperatureRangeNotifier extends $Notifier<TemperatureRange> {
  TemperatureRange build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TemperatureRange, TemperatureRange>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TemperatureRange, TemperatureRange>,
              TemperatureRange,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The count of cycles the user observed OUTSIDE this app (set in the
/// settings pane's integer field). The cycle page's "Zyklus N" ordinals —
/// the chart's boundary labels AND the evaluation table's column headers —
/// add this count on top of the mark-opened cycles recorded in the
/// database, so numbering continues seamlessly across the migration
/// (lib/domain/cycle_grouping.dart's shared ordinal rule).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

@ProviderFor(ObservedCyclesOutsideAppNotifier)
final observedCyclesOutsideAppProvider =
    ObservedCyclesOutsideAppNotifierProvider._();

/// The count of cycles the user observed OUTSIDE this app (set in the
/// settings pane's integer field). The cycle page's "Zyklus N" ordinals —
/// the chart's boundary labels AND the evaluation table's column headers —
/// add this count on top of the mark-opened cycles recorded in the
/// database, so numbering continues seamlessly across the migration
/// (lib/domain/cycle_grouping.dart's shared ordinal rule).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
final class ObservedCyclesOutsideAppNotifierProvider
    extends $NotifierProvider<ObservedCyclesOutsideAppNotifier, int> {
  /// The count of cycles the user observed OUTSIDE this app (set in the
  /// settings pane's integer field). The cycle page's "Zyklus N" ordinals —
  /// the chart's boundary labels AND the evaluation table's column headers —
  /// add this count on top of the mark-opened cycles recorded in the
  /// database, so numbering continues seamlessly across the migration
  /// (lib/domain/cycle_grouping.dart's shared ordinal rule).
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below).
  ObservedCyclesOutsideAppNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'observedCyclesOutsideAppProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$observedCyclesOutsideAppNotifierHash();

  @$internal
  @override
  ObservedCyclesOutsideAppNotifier create() =>
      ObservedCyclesOutsideAppNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$observedCyclesOutsideAppNotifierHash() =>
    r'f38373543f42d23f20fec525cb13aa37b0e060da';

/// The count of cycles the user observed OUTSIDE this app (set in the
/// settings pane's integer field). The cycle page's "Zyklus N" ordinals —
/// the chart's boundary labels AND the evaluation table's column headers —
/// add this count on top of the mark-opened cycles recorded in the
/// database, so numbering continues seamlessly across the migration
/// (lib/domain/cycle_grouping.dart's shared ordinal rule).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

abstract class _$ObservedCyclesOutsideAppNotifier extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The count of cycles the user evaluated OUTSIDE this app (NER-evaluated
/// temperature curve and S on paper), explicitly entered in the paper-history
/// card. Feeds only the beginning-of-cycle rule check's evaluated-cycle count
/// and outside-earliest fold — never the observed-cycle ordinals, statistics
/// or PDF facts.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

@ProviderFor(EvaluatedCyclesOutsideAppNotifier)
final evaluatedCyclesOutsideAppProvider =
    EvaluatedCyclesOutsideAppNotifierProvider._();

/// The count of cycles the user evaluated OUTSIDE this app (NER-evaluated
/// temperature curve and S on paper), explicitly entered in the paper-history
/// card. Feeds only the beginning-of-cycle rule check's evaluated-cycle count
/// and outside-earliest fold — never the observed-cycle ordinals, statistics
/// or PDF facts.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
final class EvaluatedCyclesOutsideAppNotifierProvider
    extends $NotifierProvider<EvaluatedCyclesOutsideAppNotifier, int> {
  /// The count of cycles the user evaluated OUTSIDE this app (NER-evaluated
  /// temperature curve and S on paper), explicitly entered in the paper-history
  /// card. Feeds only the beginning-of-cycle rule check's evaluated-cycle count
  /// and outside-earliest fold — never the observed-cycle ordinals, statistics
  /// or PDF facts.
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below).
  EvaluatedCyclesOutsideAppNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'evaluatedCyclesOutsideAppProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$evaluatedCyclesOutsideAppNotifierHash();

  @$internal
  @override
  EvaluatedCyclesOutsideAppNotifier create() =>
      EvaluatedCyclesOutsideAppNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$evaluatedCyclesOutsideAppNotifierHash() =>
    r'a9008476bb6a70947a84e767463f570f6f690f22';

/// The count of cycles the user evaluated OUTSIDE this app (NER-evaluated
/// temperature curve and S on paper), explicitly entered in the paper-history
/// card. Feeds only the beginning-of-cycle rule check's evaluated-cycle count
/// and outside-earliest fold — never the observed-cycle ordinals, statistics
/// or PDF facts.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

abstract class _$EvaluatedCyclesOutsideAppNotifier extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The shortest cycle's LENGTH IN DAYS (>= 1) observed outside this app
/// (the paper-history family next to [observedCyclesOutsideApp]); null
/// means "not given" — the value is optional. Statistics and the PDF
/// export min-combine it with the in-app figures (a paper fact predates
/// every in-app cycle).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

@ProviderFor(ShortestCycleLengthOutsideAppNotifier)
final shortestCycleLengthOutsideAppProvider =
    ShortestCycleLengthOutsideAppNotifierProvider._();

/// The shortest cycle's LENGTH IN DAYS (>= 1) observed outside this app
/// (the paper-history family next to [observedCyclesOutsideApp]); null
/// means "not given" — the value is optional. Statistics and the PDF
/// export min-combine it with the in-app figures (a paper fact predates
/// every in-app cycle).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
final class ShortestCycleLengthOutsideAppNotifierProvider
    extends $NotifierProvider<ShortestCycleLengthOutsideAppNotifier, int?> {
  /// The shortest cycle's LENGTH IN DAYS (>= 1) observed outside this app
  /// (the paper-history family next to [observedCyclesOutsideApp]); null
  /// means "not given" — the value is optional. Statistics and the PDF
  /// export min-combine it with the in-app figures (a paper fact predates
  /// every in-app cycle).
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below).
  ShortestCycleLengthOutsideAppNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'shortestCycleLengthOutsideAppProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$shortestCycleLengthOutsideAppNotifierHash();

  @$internal
  @override
  ShortestCycleLengthOutsideAppNotifier create() =>
      ShortestCycleLengthOutsideAppNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int?>(value),
    );
  }
}

String _$shortestCycleLengthOutsideAppNotifierHash() =>
    r'd12a3207ac306a68a3c5ffab771c633d4795f731';

/// The shortest cycle's LENGTH IN DAYS (>= 1) observed outside this app
/// (the paper-history family next to [observedCyclesOutsideApp]); null
/// means "not given" — the value is optional. Statistics and the PDF
/// export min-combine it with the in-app figures (a paper fact predates
/// every in-app cycle).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

abstract class _$ShortestCycleLengthOutsideAppNotifier extends $Notifier<int?> {
  int? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int?, int?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int?, int?>,
              int?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The earliest first higher measurement's CYCLE-DAY NUMBER (>= 1,
/// counting from 1) observed outside this app; null means "not given".
/// Statistics and the PDF export min-combine it with the in-app circled
/// day, like [shortestCycleLengthOutsideAppProvider].
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

@ProviderFor(EarliestFirstHigherCycleDayOutsideAppNotifier)
final earliestFirstHigherCycleDayOutsideAppProvider =
    EarliestFirstHigherCycleDayOutsideAppNotifierProvider._();

/// The earliest first higher measurement's CYCLE-DAY NUMBER (>= 1,
/// counting from 1) observed outside this app; null means "not given".
/// Statistics and the PDF export min-combine it with the in-app circled
/// day, like [shortestCycleLengthOutsideAppProvider].
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
final class EarliestFirstHigherCycleDayOutsideAppNotifierProvider
    extends
        $NotifierProvider<EarliestFirstHigherCycleDayOutsideAppNotifier, int?> {
  /// The earliest first higher measurement's CYCLE-DAY NUMBER (>= 1,
  /// counting from 1) observed outside this app; null means "not given".
  /// Statistics and the PDF export min-combine it with the in-app circled
  /// day, like [shortestCycleLengthOutsideAppProvider].
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below).
  EarliestFirstHigherCycleDayOutsideAppNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'earliestFirstHigherCycleDayOutsideAppProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$earliestFirstHigherCycleDayOutsideAppNotifierHash();

  @$internal
  @override
  EarliestFirstHigherCycleDayOutsideAppNotifier create() =>
      EarliestFirstHigherCycleDayOutsideAppNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int?>(value),
    );
  }
}

String _$earliestFirstHigherCycleDayOutsideAppNotifierHash() =>
    r'af2b41142f5e8ec46b226921279d4492fb04d593';

/// The earliest first higher measurement's CYCLE-DAY NUMBER (>= 1,
/// counting from 1) observed outside this app; null means "not given".
/// Statistics and the PDF export min-combine it with the in-app circled
/// day, like [shortestCycleLengthOutsideAppProvider].
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

abstract class _$EarliestFirstHigherCycleDayOutsideAppNotifier
    extends $Notifier<int?> {
  int? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int?, int?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int?, int?>,
              int?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Whether the onboarding page has been completed ("Weiter" tapped). The
/// default false shows the shared about-content page full-page once the
/// database is open; the continue action flips it to true, and the shell
/// takes over (main._HomeGate reads this provider).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below): an
/// absent row means not completed, for existing installs too, so the
/// welcome page shows once after the update.

@ProviderFor(OnboardingCompletedNotifier)
final onboardingCompletedProvider = OnboardingCompletedNotifierProvider._();

/// Whether the onboarding page has been completed ("Weiter" tapped). The
/// default false shows the shared about-content page full-page once the
/// database is open; the continue action flips it to true, and the shell
/// takes over (main._HomeGate reads this provider).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below): an
/// absent row means not completed, for existing installs too, so the
/// welcome page shows once after the update.
final class OnboardingCompletedNotifierProvider
    extends $NotifierProvider<OnboardingCompletedNotifier, bool> {
  /// Whether the onboarding page has been completed ("Weiter" tapped). The
  /// default false shows the shared about-content page full-page once the
  /// database is open; the continue action flips it to true, and the shell
  /// takes over (main._HomeGate reads this provider).
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below): an
  /// absent row means not completed, for existing installs too, so the
  /// welcome page shows once after the update.
  OnboardingCompletedNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'onboardingCompletedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$onboardingCompletedNotifierHash();

  @$internal
  @override
  OnboardingCompletedNotifier create() => OnboardingCompletedNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$onboardingCompletedNotifierHash() =>
    r'a669c60bfed4ebdcc714d1278422f5bde5982def';

/// Whether the onboarding page has been completed ("Weiter" tapped). The
/// default false shows the shared about-content page full-page once the
/// database is open; the continue action flips it to true, and the shell
/// takes over (main._HomeGate reads this provider).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below): an
/// absent row means not completed, for existing installs too, so the
/// welcome page shows once after the update.

abstract class _$OnboardingCompletedNotifier extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The "Was aufzeichnen" configuration: which diary entry items (mucus /
/// cervix / sex / pain) show their entry options on the Tagebuch form. A
/// later item joins through [DiaryTrack], not through a new provider.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

@ProviderFor(DiaryTrackNotifier)
final diaryTrackProvider = DiaryTrackNotifierProvider._();

/// The "Was aufzeichnen" configuration: which diary entry items (mucus /
/// cervix / sex / pain) show their entry options on the Tagebuch form. A
/// later item joins through [DiaryTrack], not through a new provider.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
final class DiaryTrackNotifierProvider
    extends $NotifierProvider<DiaryTrackNotifier, DiaryTrack> {
  /// The "Was aufzeichnen" configuration: which diary entry items (mucus /
  /// cervix / sex / pain) show their entry options on the Tagebuch form. A
  /// later item joins through [DiaryTrack], not through a new provider.
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below).
  DiaryTrackNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'diaryTrackProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$diaryTrackNotifierHash();

  @$internal
  @override
  DiaryTrackNotifier create() => DiaryTrackNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DiaryTrack value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DiaryTrack>(value),
    );
  }
}

String _$diaryTrackNotifierHash() =>
    r'323595ba462b269bc024b7c6b06687e3a38edeaf';

/// The "Was aufzeichnen" configuration: which diary entry items (mucus /
/// cervix / sex / pain) show their entry options on the Tagebuch form. A
/// later item joins through [DiaryTrack], not through a new provider.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

abstract class _$DiaryTrackNotifier extends $Notifier<DiaryTrack> {
  DiaryTrack build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DiaryTrack, DiaryTrack>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DiaryTrack, DiaryTrack>,
              DiaryTrack,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The user's custom diary category definitions ("eigene Kategorien"), in
/// display order; empty until the first category is added. The whole list
/// is the value — every card edit replaces it wholesale (the list is small
/// and the caps keep it that way).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

@ProviderFor(CustomDiaryCategoriesNotifier)
final customDiaryCategoriesProvider = CustomDiaryCategoriesNotifierProvider._();

/// The user's custom diary category definitions ("eigene Kategorien"), in
/// display order; empty until the first category is added. The whole list
/// is the value — every card edit replaces it wholesale (the list is small
/// and the caps keep it that way).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
final class CustomDiaryCategoriesNotifierProvider
    extends
        $NotifierProvider<CustomDiaryCategoriesNotifier, List<CustomCategory>> {
  /// The user's custom diary category definitions ("eigene Kategorien"), in
  /// display order; empty until the first category is added. The whole list
  /// is the value — every card edit replaces it wholesale (the list is small
  /// and the caps keep it that way).
  ///
  /// Persisted exactly as [localeProvider] (registrar-table entry below).
  CustomDiaryCategoriesNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'customDiaryCategoriesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$customDiaryCategoriesNotifierHash();

  @$internal
  @override
  CustomDiaryCategoriesNotifier create() => CustomDiaryCategoriesNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<CustomCategory> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<CustomCategory>>(value),
    );
  }
}

String _$customDiaryCategoriesNotifierHash() =>
    r'bbab20777b880390434421eaea0ae19dfd9bf415';

/// The user's custom diary category definitions ("eigene Kategorien"), in
/// display order; empty until the first category is added. The whole list
/// is the value — every card edit replaces it wholesale (the list is small
/// and the caps keep it that way).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).

abstract class _$CustomDiaryCategoriesNotifier
    extends $Notifier<List<CustomCategory>> {
  List<CustomCategory> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<List<CustomCategory>, List<CustomCategory>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<CustomCategory>, List<CustomCategory>>,
              List<CustomCategory>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The persisted general settings as one snapshot, freshly loaded from the
/// app_settings table the moment the database opens ([databaseProvider]).
/// The hydration registrar's driver ([hydratePersistedSettings], called
/// from main.CycleApp's snapshot listener) applies each snapshot into the
/// providers of the table below — the shared fill rule lives on that
/// table.
/// KeepAlive like [databaseProvider] — the load keeps the database open for
/// the app lifetime.

@ProviderFor(persistedSettings)
final persistedSettingsProvider = PersistedSettingsProvider._();

/// The persisted general settings as one snapshot, freshly loaded from the
/// app_settings table the moment the database opens ([databaseProvider]).
/// The hydration registrar's driver ([hydratePersistedSettings], called
/// from main.CycleApp's snapshot listener) applies each snapshot into the
/// providers of the table below — the shared fill rule lives on that
/// table.
/// KeepAlive like [databaseProvider] — the load keeps the database open for
/// the app lifetime.

final class PersistedSettingsProvider
    extends
        $FunctionalProvider<
          AsyncValue<PersistedSettings>,
          PersistedSettings,
          FutureOr<PersistedSettings>
        >
    with
        $FutureModifier<PersistedSettings>,
        $FutureProvider<PersistedSettings> {
  /// The persisted general settings as one snapshot, freshly loaded from the
  /// app_settings table the moment the database opens ([databaseProvider]).
  /// The hydration registrar's driver ([hydratePersistedSettings], called
  /// from main.CycleApp's snapshot listener) applies each snapshot into the
  /// providers of the table below — the shared fill rule lives on that
  /// table.
  /// KeepAlive like [databaseProvider] — the load keeps the database open for
  /// the app lifetime.
  PersistedSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'persistedSettingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$persistedSettingsHash();

  @$internal
  @override
  $FutureProviderElement<PersistedSettings> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<PersistedSettings> create(Ref ref) {
    return persistedSettings(ref);
  }
}

String _$persistedSettingsHash() => r'33bcf0b5392e99e9d5d7ef3c193a09545b12df5a';
