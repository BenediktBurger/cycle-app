// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether this app run has already shown the in-memory test-mode dialog;
/// in-memory only, because persisting it would silence the next run's
/// storage failure.

@ProviderFor(InMemoryWarningShownNotifier)
final inMemoryWarningShownProvider = InMemoryWarningShownNotifierProvider._();

/// Whether this app run has already shown the in-memory test-mode dialog;
/// in-memory only, because persisting it would silence the next run's
/// storage failure.
final class InMemoryWarningShownNotifierProvider
    extends $NotifierProvider<InMemoryWarningShownNotifier, bool> {
  /// Whether this app run has already shown the in-memory test-mode dialog;
  /// in-memory only, because persisting it would silence the next run's
  /// storage failure.
  InMemoryWarningShownNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'inMemoryWarningShownProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$inMemoryWarningShownNotifierHash();

  @$internal
  @override
  InMemoryWarningShownNotifier create() => InMemoryWarningShownNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$inMemoryWarningShownNotifierHash() =>
    r'cf9bcc132351aa4753c8b8a4ca9fa93dfc2e4dc1';

/// Whether this app run has already shown the in-memory test-mode dialog;
/// in-memory only, because persisting it would silence the next run's
/// storage failure.

abstract class _$InMemoryWarningShownNotifier extends $Notifier<bool> {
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

/// Whether the iOS install hint was dismissed in this app run; in-memory
/// only, because the dismissal is a session choice, not a setting.

@ProviderFor(InstallHintDismissedNotifier)
final installHintDismissedProvider = InstallHintDismissedNotifierProvider._();

/// Whether the iOS install hint was dismissed in this app run; in-memory
/// only, because the dismissal is a session choice, not a setting.
final class InstallHintDismissedNotifierProvider
    extends $NotifierProvider<InstallHintDismissedNotifier, bool> {
  /// Whether the iOS install hint was dismissed in this app run; in-memory
  /// only, because the dismissal is a session choice, not a setting.
  InstallHintDismissedNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'installHintDismissedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$installHintDismissedNotifierHash();

  @$internal
  @override
  InstallHintDismissedNotifier create() => InstallHintDismissedNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$installHintDismissedNotifierHash() =>
    r'ab00b4eeecfda8399e5cd717fd53f7d4d170b44c';

/// Whether the iOS install hint was dismissed in this app run; in-memory
/// only, because the dismissal is a session choice, not a setting.

abstract class _$InstallHintDismissedNotifier extends $Notifier<bool> {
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

/// Tab index of the bottom navigation shell. Screens (e.g. a chart tap on
/// the Zyklus screen) can jump the shell to the Tagebuch tab by writing
/// here.

@ProviderFor(TabIndexNotifier)
final tabIndexProvider = TabIndexNotifierProvider._();

/// Tab index of the bottom navigation shell. Screens (e.g. a chart tap on
/// the Zyklus screen) can jump the shell to the Tagebuch tab by writing
/// here.
final class TabIndexNotifierProvider
    extends $NotifierProvider<TabIndexNotifier, int> {
  /// Tab index of the bottom navigation shell. Screens (e.g. a chart tap on
  /// the Zyklus screen) can jump the shell to the Tagebuch tab by writing
  /// here.
  TabIndexNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tabIndexProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tabIndexNotifierHash();

  @$internal
  @override
  TabIndexNotifier create() => TabIndexNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$tabIndexNotifierHash() => r'd1162d68a68844337d8ee125993f984e46501077';

/// Tab index of the bottom navigation shell. Screens (e.g. a chart tap on
/// the Zyklus screen) can jump the shell to the Tagebuch tab by writing
/// here.

abstract class _$TabIndexNotifier extends $Notifier<int> {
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

/// The day currently pre-selected in the entry form (Tagebuch). Chart taps
/// on the Zyklus screen write here; the entry form reloads its fields when
/// it changes. Normalized to UTC midnight on read/write (DateOnly).

@ProviderFor(SelectedDateNotifier)
final selectedDateProvider = SelectedDateNotifierProvider._();

/// The day currently pre-selected in the entry form (Tagebuch). Chart taps
/// on the Zyklus screen write here; the entry form reloads its fields when
/// it changes. Normalized to UTC midnight on read/write (DateOnly).
final class SelectedDateNotifierProvider
    extends $NotifierProvider<SelectedDateNotifier, DateTime> {
  /// The day currently pre-selected in the entry form (Tagebuch). Chart taps
  /// on the Zyklus screen write here; the entry form reloads its fields when
  /// it changes. Normalized to UTC midnight on read/write (DateOnly).
  SelectedDateNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selectedDateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selectedDateNotifierHash();

  @$internal
  @override
  SelectedDateNotifier create() => SelectedDateNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime>(value),
    );
  }
}

String _$selectedDateNotifierHash() =>
    r'e777edb5d6f4a7dc1c66c1e842efe8d2707a2c43';

/// The day currently pre-selected in the entry form (Tagebuch). Chart taps
/// on the Zyklus screen write here; the entry form reloads its fields when
/// it changes. Normalized to UTC midnight on read/write (DateOnly).

abstract class _$SelectedDateNotifier extends $Notifier<DateTime> {
  DateTime build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DateTime, DateTime>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DateTime, DateTime>,
              DateTime,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The calendar day the app was last seen alive-and-in-foreground on: the
/// lifecycle observer in main.CycleApp records it when the app goes deeper
/// away from the foreground (inactive/hidden/paused on the way down — see
/// main.dart's direction-aware lifecycle observer; resume-path intermediates
/// can't clobber the stored day), and on the wake-up it decides between the
/// "morning jump"
/// (the first foreground of a NEW calendar day resets the shell to today's
/// entry form on the diary tab) and a plain resume that keeps everything
/// where the user left off. Null until the first backgrounding — the very
/// first foreground after launch compares against nothing and stays a
/// no-op, because the provider defaults (tab + selected date) already show
/// today's diary form on a fresh start.
///
/// In-memory only ON PURPOSE: it must survive exactly as long as the process
/// does. A killed (cold) start re-derives "today" from
/// [selectedDateProvider]'s default, so persisting or hydrating this value
/// is unnecessary — and would reintroduce exactly the cold-start jump the
/// defaults make impossible.

@ProviderFor(LastForegroundDayNotifier)
final lastForegroundDayProvider = LastForegroundDayNotifierProvider._();

/// The calendar day the app was last seen alive-and-in-foreground on: the
/// lifecycle observer in main.CycleApp records it when the app goes deeper
/// away from the foreground (inactive/hidden/paused on the way down — see
/// main.dart's direction-aware lifecycle observer; resume-path intermediates
/// can't clobber the stored day), and on the wake-up it decides between the
/// "morning jump"
/// (the first foreground of a NEW calendar day resets the shell to today's
/// entry form on the diary tab) and a plain resume that keeps everything
/// where the user left off. Null until the first backgrounding — the very
/// first foreground after launch compares against nothing and stays a
/// no-op, because the provider defaults (tab + selected date) already show
/// today's diary form on a fresh start.
///
/// In-memory only ON PURPOSE: it must survive exactly as long as the process
/// does. A killed (cold) start re-derives "today" from
/// [selectedDateProvider]'s default, so persisting or hydrating this value
/// is unnecessary — and would reintroduce exactly the cold-start jump the
/// defaults make impossible.
final class LastForegroundDayNotifierProvider
    extends $NotifierProvider<LastForegroundDayNotifier, DateTime?> {
  /// The calendar day the app was last seen alive-and-in-foreground on: the
  /// lifecycle observer in main.CycleApp records it when the app goes deeper
  /// away from the foreground (inactive/hidden/paused on the way down — see
  /// main.dart's direction-aware lifecycle observer; resume-path intermediates
  /// can't clobber the stored day), and on the wake-up it decides between the
  /// "morning jump"
  /// (the first foreground of a NEW calendar day resets the shell to today's
  /// entry form on the diary tab) and a plain resume that keeps everything
  /// where the user left off. Null until the first backgrounding — the very
  /// first foreground after launch compares against nothing and stays a
  /// no-op, because the provider defaults (tab + selected date) already show
  /// today's diary form on a fresh start.
  ///
  /// In-memory only ON PURPOSE: it must survive exactly as long as the process
  /// does. A killed (cold) start re-derives "today" from
  /// [selectedDateProvider]'s default, so persisting or hydrating this value
  /// is unnecessary — and would reintroduce exactly the cold-start jump the
  /// defaults make impossible.
  LastForegroundDayNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lastForegroundDayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lastForegroundDayNotifierHash();

  @$internal
  @override
  LastForegroundDayNotifier create() => LastForegroundDayNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime?>(value),
    );
  }
}

String _$lastForegroundDayNotifierHash() =>
    r'4efb3adb8396775817e28a7a617f08c5ee952d72';

/// The calendar day the app was last seen alive-and-in-foreground on: the
/// lifecycle observer in main.CycleApp records it when the app goes deeper
/// away from the foreground (inactive/hidden/paused on the way down — see
/// main.dart's direction-aware lifecycle observer; resume-path intermediates
/// can't clobber the stored day), and on the wake-up it decides between the
/// "morning jump"
/// (the first foreground of a NEW calendar day resets the shell to today's
/// entry form on the diary tab) and a plain resume that keeps everything
/// where the user left off. Null until the first backgrounding — the very
/// first foreground after launch compares against nothing and stays a
/// no-op, because the provider defaults (tab + selected date) already show
/// today's diary form on a fresh start.
///
/// In-memory only ON PURPOSE: it must survive exactly as long as the process
/// does. A killed (cold) start re-derives "today" from
/// [selectedDateProvider]'s default, so persisting or hydrating this value
/// is unnecessary — and would reintroduce exactly the cold-start jump the
/// defaults make impossible.

abstract class _$LastForegroundDayNotifier extends $Notifier<DateTime?> {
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
