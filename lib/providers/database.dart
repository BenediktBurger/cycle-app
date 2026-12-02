/// The one open database and the web-storage reporting around it.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../db/cycle_database.dart';
import '../db/database_opener.dart';
import '../platform/browser_storage.dart';
import '../platform/web_storage_status.dart';
import 'settable_setting.dart';

part 'database.g.dart';

/// The one open database for the app lifetime, kept alive for its whole
/// lifetime (no autoDispose). Disposing the ProviderScope closes it. UI
/// screens wait on it via the splash gate in main.dart, so everything
/// downstream can `ref.read(databaseProvider.future)`.
///
/// Opening is async since the native path first resolves the encryption
/// key from the platform's secure storage (and fails loudly if that is
/// impossible — lib/db/db_key.dart); the splash gate surfaces the error.
@Riverpod(keepAlive: true)
Future<CycleDatabase> database(Ref ref) async {
  final db = await openCycleDatabase(
    onWebStorageResult: (backend) =>
        ref.read(webStorageBackendProvider.notifier).set(backend),
  );
  ref.onDispose(db.close);
  return db;
}

/// The storage implementation drift chose when opening the web database.
/// Null until the opener reports it, and permanently null on native. Kept in
/// memory only: it describes this process's backend, not a user setting.
@Riverpod(keepAlive: true)
class WebStorageBackendNotifier extends _$WebStorageBackendNotifier
    implements SettableSetting<WebStorageBackend?> {
  @override
  WebStorageBackend? build() => null;
  @override
  void set(WebStorageBackend? value) => state = value;
}

/// The browser's answer to an explicit persistence request, in memory only and
/// null until the user asks; [webStorageReportProvider] merges it so the status
/// reflects the answer even where `persisted()` is unavailable.
@Riverpod(keepAlive: true)
class WebStoragePersistenceNotifier extends _$WebStoragePersistenceNotifier
    implements SettableSetting<bool?> {
  @override
  bool? build() => null;
  @override
  void set(bool? value) => state = value;
}

/// The merged browser storage status, null off the web and until the opening
/// database has recorded its backend.
@Riverpod(keepAlive: true)
Future<WebStorageStatus?> webStorageReport(Ref ref) async {
  await ref.watch(databaseProvider.future);
  if (!kIsWeb) return null;
  final backend = ref.read(webStorageBackendProvider);
  if (backend == null) return null;
  final status = composeWebStorageStatus(backend, await probeBrowserStorage());
  final persisted = ref.read(webStoragePersistenceProvider);
  return persisted == null ? status : status.withPersistentResult(persisted);
}

/// Requests persistent browser storage for an explicit user action, returning
/// whether the browser granted it and refreshing [webStorageReportProvider].
Future<bool> persistWebStorage(WidgetRef ref) async {
  if (!kIsWeb) return false;
  final granted = await requestPersistentStorage();
  ref.read(webStoragePersistenceProvider.notifier).set(granted);
  ref.invalidate(webStorageReportProvider);
  return granted;
}
