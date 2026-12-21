/// The persisted settings and the registrar that binds them to the
/// app_settings table.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// ProviderBase/Refreshable (the registrar bind's parameter types) ship from
// the misc entry — the main import doesn't export them.
import 'package:flutter_riverpod/misc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../db/settings_store.dart';
import '../domain/backup_reminder.dart';
import '../domain/custom_categories.dart';
import '../domain/diary_track.dart';
import '../domain/export_import.dart';
import '../domain/temperature_range.dart';
import 'backup.dart';
import 'database.dart';
import 'pdf_export.dart';
import 'settable_setting.dart';

part 'settings.g.dart';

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
@Riverpod(keepAlive: true)
class LocaleNotifier extends _$LocaleNotifier
    implements SettableSetting<Locale?> {
  @override
  Locale? build() => null;
  @override
  void set(Locale? value) => state = value;
}

/// Theme mode of the whole app: `ThemeMode.system` (the default) follows the
/// device brightness setting, an explicit light/dark choice from the settings
/// switcher wins over the platform. The light/dark `ThemeData`s themselves
/// live in `main.CycleApp` (both derived from one seed color).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
@Riverpod(keepAlive: true)
class ThemeModeNotifier extends _$ThemeModeNotifier
    implements SettableSetting<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;
  @override
  void set(ThemeMode value) => state = value;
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
@Riverpod(keepAlive: true)
class TemperatureRangeNotifier extends _$TemperatureRangeNotifier
    implements SettableSetting<TemperatureRange> {
  @override
  TemperatureRange build() => TemperatureRange.defaults;
  @override
  void set(TemperatureRange value) => state = value;
}

/// The count of cycles the user observed OUTSIDE this app (set in the
/// settings pane's integer field). The cycle page's "Zyklus N" ordinals —
/// the chart's boundary labels AND the evaluation table's column headers —
/// add this count on top of the mark-opened cycles recorded in the
/// database, so numbering continues seamlessly across the migration
/// (lib/domain/cycle_grouping.dart's shared ordinal rule).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
@Riverpod(keepAlive: true)
class ObservedCyclesOutsideAppNotifier
    extends _$ObservedCyclesOutsideAppNotifier
    implements SettableSetting<int> {
  @override
  int build() => 0;
  @override
  void set(int value) => state = value;
}

/// The count of cycles the user evaluated OUTSIDE this app (NER-evaluated
/// temperature curve and S on paper), explicitly entered in the paper-history
/// card. Feeds only the beginning-of-cycle rule check's evaluated-cycle count
/// and outside-earliest fold — never the observed-cycle ordinals, statistics
/// or PDF facts.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
@Riverpod(keepAlive: true)
class EvaluatedCyclesOutsideAppNotifier
    extends _$EvaluatedCyclesOutsideAppNotifier
    implements SettableSetting<int> {
  @override
  int build() => 0;
  @override
  void set(int value) => state = value;
}

/// The shortest cycle's LENGTH IN DAYS (>= 1) observed outside this app
/// (the paper-history family next to [observedCyclesOutsideApp]); null
/// means "not given" — the value is optional. Statistics and the PDF
/// export min-combine it with the in-app figures (a paper fact predates
/// every in-app cycle).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
@Riverpod(keepAlive: true)
class ShortestCycleLengthOutsideAppNotifier
    extends _$ShortestCycleLengthOutsideAppNotifier
    implements SettableSetting<int?> {
  @override
  int? build() => null;
  @override
  void set(int? value) => state = value;
}

/// The earliest first higher measurement's CYCLE-DAY NUMBER (>= 1,
/// counting from 1) observed outside this app; null means "not given".
/// Statistics and the PDF export min-combine it with the in-app circled
/// day, like [shortestCycleLengthOutsideAppProvider].
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
@Riverpod(keepAlive: true)
class EarliestFirstHigherCycleDayOutsideAppNotifier
    extends _$EarliestFirstHigherCycleDayOutsideAppNotifier
    implements SettableSetting<int?> {
  @override
  int? build() => null;
  @override
  void set(int? value) => state = value;
}

/// Whether the onboarding page has been completed ("Weiter" tapped). The
/// default false shows the shared about-content page full-page once the
/// database is open; the continue action flips it to true, and the shell
/// takes over (main._HomeGate reads this provider).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below): an
/// absent row means not completed, for existing installs too, so the
/// welcome page shows once after the update.
@Riverpod(keepAlive: true)
class OnboardingCompletedNotifier extends _$OnboardingCompletedNotifier
    implements SettableSetting<bool> {
  @override
  bool build() => false;
  @override
  void set(bool value) => state = value;
}

/// The "Was aufzeichnen" configuration: which diary entry items (mucus /
/// cervix / sex / pain) show their entry options on the Tagebuch form. A
/// later item joins through [DiaryTrack], not through a new provider.
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
@Riverpod(keepAlive: true)
class DiaryTrackNotifier extends _$DiaryTrackNotifier
    implements SettableSetting<DiaryTrack> {
  @override
  DiaryTrack build() => DiaryTrack.defaults;
  @override
  void set(DiaryTrack value) => state = value;
}

/// The user's custom diary category definitions ("eigene Kategorien"), in
/// display order; empty until the first category is added. The whole list
/// is the value — every card edit replaces it wholesale (the list is small
/// and the caps keep it that way).
///
/// Persisted exactly as [localeProvider] (registrar-table entry below).
@Riverpod(keepAlive: true)
class CustomDiaryCategoriesNotifier extends _$CustomDiaryCategoriesNotifier
    implements SettableSetting<List<CustomCategory>> {
  @override
  List<CustomCategory> build() => const [];
  @override
  void set(List<CustomCategory> value) => state = value;
}

/// The persisted general settings as one snapshot, freshly loaded from the
/// app_settings table the moment the database opens ([databaseProvider]).
/// The hydration registrar's driver ([hydratePersistedSettings], called
/// from main.CycleApp's snapshot listener) applies each snapshot into the
/// providers of the table below — the shared fill rule lives on that
/// table.
/// KeepAlive like [databaseProvider] — the load keeps the database open for
/// the app lifetime.
@Riverpod(keepAlive: true)
Future<PersistedSettings> persistedSettings(Ref ref) async {
  final db = await ref.watch(databaseProvider.future);
  return SettingsStore(db.settingsDao).load();
}

/// Write-through seam for the registrar: one call per provider change with
/// a write closure holding that change's typed store upsert. The root
/// widget supplies the sink (its fire-and-forget per-change persistence,
/// silent storage failures) so the error policy stays a root-widget
/// concern and the registrar stays policy-free.
typedef SettingsWriteSink = void Function(
  Future<void> Function(SettingsStore store) write,
);

/// One table entry of the hydration registrar: a persisted setting bound
/// to its in-memory [ProviderBase], its untouched sentinel and the typed
/// store write. The generic [PersistedSetting.bind] keeps the heterogeneous
/// value types out of the drivers — both iterate the registrar's plain
/// entries without knowing `T`.
final class PersistedSetting {
  const PersistedSetting._(this._applyOnUntouched, this._listenWriteThrough);

  /// Fills the entry's provider from [snapshot] when (and only when) the
  /// provider still holds its untouched sentinel and the snapshot differs
  /// from it.
  final void Function(WidgetRef ref, PersistedSettings snapshot)
  _applyOnUntouched;

  /// Registers one write-through listener for the entry's provider.
  final void Function(WidgetRef ref, SettingsWriteSink sink)
  _listenWriteThrough;

  /// Binds one persisted setting: its provider (plus its notifier
  /// accessor), the untouched sentinel (also the provider's declared
  /// default) and the typed persist helper. The binding captures `T`
  /// inside the two driver-facing closures, so the table itself is
  /// type-safe while the drivers stay generic.
  static PersistedSetting bind<T, N extends SettableSetting<T>>({
    required ProviderBase<T> provider,
    required Refreshable<N> notifier,
    required T untouched,
    required T Function(PersistedSettings snapshot) fromSnapshot,
    required Future<void> Function(SettingsStore store, T value) persist,
  }) {
    return PersistedSetting._(
      (ref, snapshot) {
        final value = fromSnapshot(snapshot);
        if (ref.read(provider) == untouched && value != untouched) {
          ref.read(notifier).set(value);
        }
      },
      (ref, sink) => ref.listen<T>(
        provider,
        (_, value) => sink((store) => persist(store, value)),
      ),
    );
  }
}

/// The hydration registrar's table — EVERY persisted setting as exactly
/// one entry. Adding a persisted setting means adding one entry here:
/// hydration AND write-through follow it.
///
/// The shared fill rule (applied per entry by [hydratePersistedSettings])
/// is fill-if-untouched:
/// - A live choice always wins: a provider whose state still equals its
///   untouched sentinel takes the snapshot value; an already-set provider
///   (user choice, test override) is never clobbered.
/// - A snapshot default equals the sentinel and is skipped as a no-op —
///   for the onboarding flag this is the whole one-way flip: the snapshot
///   value only ever completes the flag, a false/absent row never re-sets
///   a completed one.
/// - A hydration assignment echoes back through the (already or about to
///   be) registered write-through listener as the same-content upsert —
///   storing a hydrated value again is idempotent, so hydrated values
///   need no special-casing there.
final _persistedSettings = <PersistedSetting>[
  PersistedSetting.bind(
    provider: localeProvider,
    notifier: localeProvider.notifier,
    untouched: null,
    fromSnapshot: (snapshot) => snapshot.locale,
    persist: (store, value) => store.persistLocale(value),
  ),
  PersistedSetting.bind(
    provider: themeModeProvider,
    notifier: themeModeProvider.notifier,
    untouched: ThemeMode.system,
    fromSnapshot: (snapshot) => snapshot.themeMode,
    persist: (store, value) => store.persistThemeMode(value),
  ),
  PersistedSetting.bind(
    provider: temperatureRangeProvider,
    notifier: temperatureRangeProvider.notifier,
    untouched: TemperatureRange.defaults,
    fromSnapshot: (snapshot) => snapshot.temperatureRange,
    persist: (store, value) => store.persistTemperatureRange(value),
  ),
  PersistedSetting.bind(
    provider: observedCyclesOutsideAppProvider,
    notifier: observedCyclesOutsideAppProvider.notifier,
    untouched: 0,
    fromSnapshot: (snapshot) => snapshot.observedCyclesOutsideApp,
    persist: (store, value) => store.persistObservedCyclesOutsideApp(value),
  ),
  PersistedSetting.bind(
    provider: evaluatedCyclesOutsideAppProvider,
    notifier: evaluatedCyclesOutsideAppProvider.notifier,
    untouched: 0,
    fromSnapshot: (snapshot) => snapshot.evaluatedCyclesOutsideApp,
    persist: (store, value) => store.persistEvaluatedCyclesOutsideApp(value),
  ),
  PersistedSetting.bind(
    provider: shortestCycleLengthOutsideAppProvider,
    notifier: shortestCycleLengthOutsideAppProvider.notifier,
    untouched: null,
    fromSnapshot: (snapshot) => snapshot.shortestCycleLengthOutsideApp,
    persist: (store, value) =>
        store.persistShortestCycleLengthOutsideApp(value),
  ),
  PersistedSetting.bind(
    provider: earliestFirstHigherCycleDayOutsideAppProvider,
    notifier: earliestFirstHigherCycleDayOutsideAppProvider.notifier,
    untouched: null,
    fromSnapshot: (snapshot) => snapshot.earliestFirstHigherCycleDayOutsideApp,
    persist: (store, value) =>
        store.persistEarliestFirstHigherCycleDayOutsideApp(value),
  ),
  PersistedSetting.bind(
    provider: pdfExportNameProvider,
    notifier: pdfExportNameProvider.notifier,
    untouched: null,
    fromSnapshot: (snapshot) => snapshot.pdfExportName,
    persist: (store, value) => store.persistPdfExportName(value),
  ),
  PersistedSetting.bind(
    provider: pdfExportBirthDateProvider,
    notifier: pdfExportBirthDateProvider.notifier,
    untouched: null,
    fromSnapshot: (snapshot) => snapshot.pdfExportBirthDate,
    persist: (store, value) => store.persistPdfExportBirthDate(value),
  ),
  PersistedSetting.bind(
    provider: diaryTrackProvider,
    notifier: diaryTrackProvider.notifier,
    untouched: DiaryTrack.defaults,
    fromSnapshot: (snapshot) => snapshot.diaryTrack,
    persist: (store, value) => store.persistDiaryTrack(value),
  ),
  PersistedSetting.bind(
    provider: customDiaryCategoriesProvider,
    notifier: customDiaryCategoriesProvider.notifier,
    untouched: const <CustomCategory>[],
    fromSnapshot: (snapshot) => snapshot.customDiaryCategories,
    persist: (store, value) => store.persistCustomCategories(value),
  ),
  PersistedSetting.bind(
    provider: onboardingCompletedProvider,
    notifier: onboardingCompletedProvider.notifier,
    untouched: false,
    fromSnapshot: (snapshot) => snapshot.onboardingCompleted,
    persist: (store, value) => store.persistOnboardingCompleted(value),
  ),
  PersistedSetting.bind(
    provider: lastExportAtProvider,
    notifier: lastExportAtProvider.notifier,
    untouched: null,
    fromSnapshot: (snapshot) => snapshot.lastExportAt,
    persist: (store, value) => store.persistLastExportAt(value),
  ),
  PersistedSetting.bind(
    provider: backupReminderIntervalProvider,
    notifier: backupReminderIntervalProvider.notifier,
    untouched: BackupReminderInterval.quarterly,
    fromSnapshot: (snapshot) => snapshot.backupReminderInterval,
    persist: (store, value) => store.persistBackupReminderInterval(value),
  ),
  PersistedSetting.bind(
    provider: backupReminderSnoozedUntilProvider,
    notifier: backupReminderSnoozedUntilProvider.notifier,
    untouched: null,
    fromSnapshot: (snapshot) => snapshot.backupReminderSnoozedUntil,
    persist: (store, value) => store.persistBackupReminderSnoozedUntil(value),
  ),
];

/// The hydration direction: applies the table's fill rule entry by entry
/// into the settings' Notifier providers. Called from main.CycleApp's
/// [persistedSettingsProvider] listener (initState) with each loaded
/// snapshot.
void hydratePersistedSettings(WidgetRef ref, PersistedSettings snapshot) {
  for (final setting in _persistedSettings) {
    setting._applyOnUntouched(ref, snapshot);
  }
}

/// The write-through direction: registers one [WidgetRef.listen] per table
/// entry, feeding each change through [sink]. Must be called synchronously
/// from the root widget's build (Riverpod binds listeners only inside the
/// build frame); a helper invocation is fine.
void registerSettingsWriteThrough(WidgetRef ref, SettingsWriteSink sink) {
  for (final setting in _persistedSettings) {
    setting._listenWriteThrough(ref, sink);
  }
}

/// Applies a successful import's merged custom category definitions to the
/// provider in-session. Only a changed list is applied — an identical merge
/// must not rebuild the provider's listeners.
void applyImportedCustomCategories(WidgetRef ref, ImportSummary summary) {
  if (summary.customCategoriesChanged) {
    ref
        .read(customDiaryCategoriesProvider.notifier)
        .set(summary.customCategories);
  }
}
