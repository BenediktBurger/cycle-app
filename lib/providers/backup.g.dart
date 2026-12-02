// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backup.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// How often [backupReminderDue] re-evaluates while the app stays open, so a
/// long session crosses the due boundary without a restart. A provider so
/// tests can shrink the tick instead of waiting a minute.

@ProviderFor(backupReminderRefreshInterval)
final backupReminderRefreshIntervalProvider =
    BackupReminderRefreshIntervalProvider._();

/// How often [backupReminderDue] re-evaluates while the app stays open, so a
/// long session crosses the due boundary without a restart. A provider so
/// tests can shrink the tick instead of waiting a minute.

final class BackupReminderRefreshIntervalProvider
    extends $FunctionalProvider<Duration, Duration, Duration>
    with $Provider<Duration> {
  /// How often [backupReminderDue] re-evaluates while the app stays open, so a
  /// long session crosses the due boundary without a restart. A provider so
  /// tests can shrink the tick instead of waiting a minute.
  BackupReminderRefreshIntervalProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupReminderRefreshIntervalProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backupReminderRefreshIntervalHash();

  @$internal
  @override
  $ProviderElement<Duration> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Duration create(Ref ref) {
    return backupReminderRefreshInterval(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Duration value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Duration>(value),
    );
  }
}

String _$backupReminderRefreshIntervalHash() =>
    r'23e37f23d01aa174907545a00295217d8f1c8b9d';

/// Whether the backup banner should show: the pure predicate decides on data
/// and interval, while an unresolved or in-memory storage report suppresses
/// it. The periodic refresh keeps an open app current as time passes.

@ProviderFor(backupReminderDue)
final backupReminderDueProvider = BackupReminderDueProvider._();

/// Whether the backup banner should show: the pure predicate decides on data
/// and interval, while an unresolved or in-memory storage report suppresses
/// it. The periodic refresh keeps an open app current as time passes.

final class BackupReminderDueProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the backup banner should show: the pure predicate decides on data
  /// and interval, while an unresolved or in-memory storage report suppresses
  /// it. The periodic refresh keeps an open app current as time passes.
  BackupReminderDueProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupReminderDueProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backupReminderDueHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return backupReminderDue(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$backupReminderDueHash() => r'cebedfbb30cbd4c4b6f02a034189e9cf1690e578';

/// When the last successful JSON export was saved or shared, UTC; null means
/// "never exported". Only a save or share that actually succeeded advances
/// it — a cancelled sheet, the copy action and PDF exports leave it alone.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).

@ProviderFor(LastExportAtNotifier)
final lastExportAtProvider = LastExportAtNotifierProvider._();

/// When the last successful JSON export was saved or shared, UTC; null means
/// "never exported". Only a save or share that actually succeeded advances
/// it — a cancelled sheet, the copy action and PDF exports leave it alone.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).
final class LastExportAtNotifierProvider
    extends $NotifierProvider<LastExportAtNotifier, DateTime?> {
  /// When the last successful JSON export was saved or shared, UTC; null means
  /// "never exported". Only a save or share that actually succeeded advances
  /// it — a cancelled sheet, the copy action and PDF exports leave it alone.
  ///
  /// Persisted exactly as `localeProvider` (registrar-table
  /// entry in settings.dart).
  LastExportAtNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lastExportAtProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lastExportAtNotifierHash();

  @$internal
  @override
  LastExportAtNotifier create() => LastExportAtNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime?>(value),
    );
  }
}

String _$lastExportAtNotifierHash() =>
    r'7beb34b68f126510a3cf53f1d118cccfeb3fedfa';

/// When the last successful JSON export was saved or shared, UTC; null means
/// "never exported". Only a save or share that actually succeeded advances
/// it — a cancelled sheet, the copy action and PDF exports leave it alone.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).

abstract class _$LastExportAtNotifier extends $Notifier<DateTime?> {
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

/// The backup-reminder preset chosen in Settings; quarterly until the user
/// picks another one. `off` is a deliberate choice and persists like any
/// other preset.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).

@ProviderFor(BackupReminderIntervalNotifier)
final backupReminderIntervalProvider =
    BackupReminderIntervalNotifierProvider._();

/// The backup-reminder preset chosen in Settings; quarterly until the user
/// picks another one. `off` is a deliberate choice and persists like any
/// other preset.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).
final class BackupReminderIntervalNotifierProvider
    extends
        $NotifierProvider<
          BackupReminderIntervalNotifier,
          BackupReminderInterval
        > {
  /// The backup-reminder preset chosen in Settings; quarterly until the user
  /// picks another one. `off` is a deliberate choice and persists like any
  /// other preset.
  ///
  /// Persisted exactly as `localeProvider` (registrar-table
  /// entry in settings.dart).
  BackupReminderIntervalNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupReminderIntervalProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backupReminderIntervalNotifierHash();

  @$internal
  @override
  BackupReminderIntervalNotifier create() => BackupReminderIntervalNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackupReminderInterval value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackupReminderInterval>(value),
    );
  }
}

String _$backupReminderIntervalNotifierHash() =>
    r'6f44faa44ef1e78843efa469b4a6d2fac3bf5168';

/// The backup-reminder preset chosen in Settings; quarterly until the user
/// picks another one. `off` is a deliberate choice and persists like any
/// other preset.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).

abstract class _$BackupReminderIntervalNotifier
    extends $Notifier<BackupReminderInterval> {
  BackupReminderInterval build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<BackupReminderInterval, BackupReminderInterval>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BackupReminderInterval, BackupReminderInterval>,
              BackupReminderInterval,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Until when the backup-reminder banner is snoozed, UTC; null means not
/// snoozed. An expired snooze simply stops hiding the banner — it never
/// restarts the reminder interval.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).

@ProviderFor(BackupReminderSnoozedUntilNotifier)
final backupReminderSnoozedUntilProvider =
    BackupReminderSnoozedUntilNotifierProvider._();

/// Until when the backup-reminder banner is snoozed, UTC; null means not
/// snoozed. An expired snooze simply stops hiding the banner — it never
/// restarts the reminder interval.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).
final class BackupReminderSnoozedUntilNotifierProvider
    extends $NotifierProvider<BackupReminderSnoozedUntilNotifier, DateTime?> {
  /// Until when the backup-reminder banner is snoozed, UTC; null means not
  /// snoozed. An expired snooze simply stops hiding the banner — it never
  /// restarts the reminder interval.
  ///
  /// Persisted exactly as `localeProvider` (registrar-table
  /// entry in settings.dart).
  BackupReminderSnoozedUntilNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupReminderSnoozedUntilProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$backupReminderSnoozedUntilNotifierHash();

  @$internal
  @override
  BackupReminderSnoozedUntilNotifier create() =>
      BackupReminderSnoozedUntilNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime?>(value),
    );
  }
}

String _$backupReminderSnoozedUntilNotifierHash() =>
    r'289357ec4f6cc15279328760b09162debad195a3';

/// Until when the backup-reminder banner is snoozed, UTC; null means not
/// snoozed. An expired snooze simply stops hiding the banner — it never
/// restarts the reminder interval.
///
/// Persisted exactly as `localeProvider` (registrar-table
/// entry in settings.dart).

abstract class _$BackupReminderSnoozedUntilNotifier
    extends $Notifier<DateTime?> {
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
