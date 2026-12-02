/// The backup reminder's schedule, due predicate and persisted choices.
library;

import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/backup_reminder.dart';
import 'clock.dart';
import 'database.dart';
import 'entries.dart';
import 'settable_setting.dart';

part 'backup.g.dart';

/// How often [backupReminderDue] re-evaluates while the app stays open, so a
/// long session crosses the due boundary without a restart. A provider so
/// tests can shrink the tick instead of waiting a minute.
@Riverpod(keepAlive: true)
Duration backupReminderRefreshInterval(Ref ref) => const Duration(minutes: 1);

/// Whether the backup banner should show: the pure predicate decides on data
/// and interval, while an unresolved or in-memory storage report suppresses
/// it. The periodic refresh keeps an open app current as time passes.
@Riverpod(keepAlive: true)
bool backupReminderDue(Ref ref) {
  final report = ref.watch(webStorageReportProvider);
  final anchor = ref.watch(earliestTrackedDataAtProvider);
  final interval = ref.watch(backupReminderIntervalProvider);
  final lastExportAt = ref.watch(lastExportAtProvider);
  final snoozedUntil = ref.watch(backupReminderSnoozedUntilProvider);
  final now = ref.watch(nowProvider)();
  final refreshInterval = ref.watch(backupReminderRefreshIntervalProvider);
  final timer = Timer.periodic(refreshInterval, (_) => ref.invalidateSelf());
  ref.onDispose(timer.cancel);
  if (!report.hasValue || !anchor.hasValue) return false;
  if (report.value?.isInMemory ?? false) return false;
  return isBackupReminderDue(
    interval: interval,
    lastExportAt: lastExportAt,
    earliestTrackedDataAt: anchor.value,
    snoozedUntil: snoozedUntil,
    now: now,
  );
}

/// When the last successful JSON export was saved or shared, UTC; null means
/// "never exported". Only a save or share that actually succeeded advances
/// it — a cancelled sheet, the copy action and PDF exports leave it alone.
///
/// Persisted exactly as [localeProvider] (registrar-table
/// entry in settings.dart).
@Riverpod(keepAlive: true)
class LastExportAtNotifier extends _$LastExportAtNotifier
    implements SettableSetting<DateTime?> {
  @override
  DateTime? build() => null;
  @override
  void set(DateTime? value) => state = value;
}

/// The backup-reminder preset chosen in Settings; quarterly until the user
/// picks another one. `off` is a deliberate choice and persists like any
/// other preset.
///
/// Persisted exactly as [localeProvider] (registrar-table
/// entry in settings.dart).
@Riverpod(keepAlive: true)
class BackupReminderIntervalNotifier extends _$BackupReminderIntervalNotifier
    implements SettableSetting<BackupReminderInterval> {
  @override
  BackupReminderInterval build() => BackupReminderInterval.quarterly;
  @override
  void set(BackupReminderInterval value) => state = value;
}

/// Until when the backup-reminder banner is snoozed, UTC; null means not
/// snoozed. An expired snooze simply stops hiding the banner — it never
/// restarts the reminder interval.
///
/// Persisted exactly as [localeProvider] (registrar-table
/// entry in settings.dart).
@Riverpod(keepAlive: true)
class BackupReminderSnoozedUntilNotifier
    extends _$BackupReminderSnoozedUntilNotifier
    implements SettableSetting<DateTime?> {
  @override
  DateTime? build() => null;
  @override
  void set(DateTime? value) => state = value;
}
