/// In-memory-only view state that must not outlive the process.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/date_only.dart';
import 'settable_setting.dart';

part 'session.g.dart';

/// Whether this app run has already shown the in-memory test-mode dialog;
/// in-memory only, because persisting it would silence the next run's
/// storage failure.
@Riverpod(keepAlive: true)
class InMemoryWarningShownNotifier extends _$InMemoryWarningShownNotifier
    implements SettableSetting<bool> {
  @override
  bool build() => false;
  @override
  void set(bool value) => state = value;
}

/// Whether the iOS install hint was dismissed in this app run; in-memory
/// only, because the dismissal is a session choice, not a setting.
@Riverpod(keepAlive: true)
class InstallHintDismissedNotifier extends _$InstallHintDismissedNotifier
    implements SettableSetting<bool> {
  @override
  bool build() => false;
  @override
  void set(bool value) => state = value;
}

/// Tab index of the bottom navigation shell. Screens (e.g. a chart tap on
/// the Zyklus screen) can jump the shell to the Tagebuch tab by writing
/// here.
@Riverpod(keepAlive: true)
class TabIndexNotifier extends _$TabIndexNotifier
    implements SettableSetting<int> {
  @override
  int build() => 0;
  @override
  void set(int value) => state = value;
}

/// The day currently pre-selected in the entry form (Tagebuch). Chart taps
/// on the Zyklus screen write here; the entry form reloads its fields when
/// it changes. Normalized to UTC midnight on read/write (DateOnly).
@Riverpod(keepAlive: true)
class SelectedDateNotifier extends _$SelectedDateNotifier
    implements SettableSetting<DateTime> {
  @override
  DateTime build() => DateOnly.normalize(DateTime.now());
  @override
  void set(DateTime value) => state = value;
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
@Riverpod(keepAlive: true)
class LastForegroundDayNotifier extends _$LastForegroundDayNotifier
    implements SettableSetting<DateTime?> {
  @override
  DateTime? build() => null;
  @override
  void set(DateTime? value) => state = value;
}
