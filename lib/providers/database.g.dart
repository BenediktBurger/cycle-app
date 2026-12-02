// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The one open database for the app lifetime, kept alive for its whole
/// lifetime (no autoDispose). Disposing the ProviderScope closes it. UI
/// screens wait on it via the splash gate in main.dart, so everything
/// downstream can `ref.read(databaseProvider.future)`.
///
/// Opening is async since the native path first resolves the encryption
/// key from the platform's secure storage (and fails loudly if that is
/// impossible — lib/db/db_key.dart); the splash gate surfaces the error.

@ProviderFor(database)
final databaseProvider = DatabaseProvider._();

/// The one open database for the app lifetime, kept alive for its whole
/// lifetime (no autoDispose). Disposing the ProviderScope closes it. UI
/// screens wait on it via the splash gate in main.dart, so everything
/// downstream can `ref.read(databaseProvider.future)`.
///
/// Opening is async since the native path first resolves the encryption
/// key from the platform's secure storage (and fails loudly if that is
/// impossible — lib/db/db_key.dart); the splash gate surfaces the error.

final class DatabaseProvider
    extends
        $FunctionalProvider<
          AsyncValue<CycleDatabase>,
          CycleDatabase,
          FutureOr<CycleDatabase>
        >
    with $FutureModifier<CycleDatabase>, $FutureProvider<CycleDatabase> {
  /// The one open database for the app lifetime, kept alive for its whole
  /// lifetime (no autoDispose). Disposing the ProviderScope closes it. UI
  /// screens wait on it via the splash gate in main.dart, so everything
  /// downstream can `ref.read(databaseProvider.future)`.
  ///
  /// Opening is async since the native path first resolves the encryption
  /// key from the platform's secure storage (and fails loudly if that is
  /// impossible — lib/db/db_key.dart); the splash gate surfaces the error.
  DatabaseProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'databaseProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$databaseHash();

  @$internal
  @override
  $FutureProviderElement<CycleDatabase> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<CycleDatabase> create(Ref ref) {
    return database(ref);
  }
}

String _$databaseHash() => r'46df7e08ad82e867daf057545fe3f5e33c3c2487';

/// The storage implementation drift chose when opening the web database.
/// Null until the opener reports it, and permanently null on native. Kept in
/// memory only: it describes this process's backend, not a user setting.

@ProviderFor(WebStorageBackendNotifier)
final webStorageBackendProvider = WebStorageBackendNotifierProvider._();

/// The storage implementation drift chose when opening the web database.
/// Null until the opener reports it, and permanently null on native. Kept in
/// memory only: it describes this process's backend, not a user setting.
final class WebStorageBackendNotifierProvider
    extends $NotifierProvider<WebStorageBackendNotifier, WebStorageBackend?> {
  /// The storage implementation drift chose when opening the web database.
  /// Null until the opener reports it, and permanently null on native. Kept in
  /// memory only: it describes this process's backend, not a user setting.
  WebStorageBackendNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'webStorageBackendProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$webStorageBackendNotifierHash();

  @$internal
  @override
  WebStorageBackendNotifier create() => WebStorageBackendNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WebStorageBackend? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WebStorageBackend?>(value),
    );
  }
}

String _$webStorageBackendNotifierHash() =>
    r'bfd8ed4041f42f78c51013b5d0585d587ab40a8b';

/// The storage implementation drift chose when opening the web database.
/// Null until the opener reports it, and permanently null on native. Kept in
/// memory only: it describes this process's backend, not a user setting.

abstract class _$WebStorageBackendNotifier
    extends $Notifier<WebStorageBackend?> {
  WebStorageBackend? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<WebStorageBackend?, WebStorageBackend?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<WebStorageBackend?, WebStorageBackend?>,
              WebStorageBackend?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The browser's answer to an explicit persistence request, in memory only and
/// null until the user asks; [webStorageReportProvider] merges it so the status
/// reflects the answer even where `persisted()` is unavailable.

@ProviderFor(WebStoragePersistenceNotifier)
final webStoragePersistenceProvider = WebStoragePersistenceNotifierProvider._();

/// The browser's answer to an explicit persistence request, in memory only and
/// null until the user asks; [webStorageReportProvider] merges it so the status
/// reflects the answer even where `persisted()` is unavailable.
final class WebStoragePersistenceNotifierProvider
    extends $NotifierProvider<WebStoragePersistenceNotifier, bool?> {
  /// The browser's answer to an explicit persistence request, in memory only and
  /// null until the user asks; [webStorageReportProvider] merges it so the status
  /// reflects the answer even where `persisted()` is unavailable.
  WebStoragePersistenceNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'webStoragePersistenceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$webStoragePersistenceNotifierHash();

  @$internal
  @override
  WebStoragePersistenceNotifier create() => WebStoragePersistenceNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool?>(value),
    );
  }
}

String _$webStoragePersistenceNotifierHash() =>
    r'4030e21c0ba80113cc5b5178785f9ed5ff08430e';

/// The browser's answer to an explicit persistence request, in memory only and
/// null until the user asks; [webStorageReportProvider] merges it so the status
/// reflects the answer even where `persisted()` is unavailable.

abstract class _$WebStoragePersistenceNotifier extends $Notifier<bool?> {
  bool? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool?, bool?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool?, bool?>,
              bool?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The merged browser storage status, null off the web and until the opening
/// database has recorded its backend.

@ProviderFor(webStorageReport)
final webStorageReportProvider = WebStorageReportProvider._();

/// The merged browser storage status, null off the web and until the opening
/// database has recorded its backend.

final class WebStorageReportProvider
    extends
        $FunctionalProvider<
          AsyncValue<WebStorageStatus?>,
          WebStorageStatus?,
          FutureOr<WebStorageStatus?>
        >
    with
        $FutureModifier<WebStorageStatus?>,
        $FutureProvider<WebStorageStatus?> {
  /// The merged browser storage status, null off the web and until the opening
  /// database has recorded its backend.
  WebStorageReportProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'webStorageReportProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$webStorageReportHash();

  @$internal
  @override
  $FutureProviderElement<WebStorageStatus?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<WebStorageStatus?> create(Ref ref) {
    return webStorageReport(ref);
  }
}

String _$webStorageReportHash() => r'6588dc2ce6741ad93c6ff4463a9a666457df9295';
