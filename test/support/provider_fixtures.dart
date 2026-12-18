// Writable provider fixtures for the widget tests.
//
// riverpod 3's `overrideWithValue` pins are inert: a provider they back
// throws (`_SyncValueProviderElement ... is not a subtype of type
// $ClassProviderElement`) the moment anything reaches its notifier —
// and the pumped UI does write back through some pinned providers.
// Anything pinned AND writable from the pumped surface goes through
// these fixtures instead: a subclass of the production notifier whose
// `build()` returns the seeded value.
// The fixture factories' `Override` return type ships from the misc entry.
import 'package:cycle_app/domain/backup_reminder.dart';
import 'package:cycle_app/domain/custom_categories.dart';
import 'package:cycle_app/domain/diary_track.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/temperature_range.dart';
import 'package:cycle_app/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';

/// The attempt-counter stream factory behind the retry-surface tests: the
/// provider override wires [stream] in as the stream factory, which fails
/// the FIRST subscription attempt with an error and delivers [data] on
/// every later (re-)subscription. [attempts] counts the invocations —
/// after a successful retry tap the tests pin it at 2 ("the retry
/// re-invoked the stream factory").
class StreamRetryFixture<T> {
  StreamRetryFixture(List<T> data) : _data = data;

  final List<T> _data;

  int attempts = 0;

  Stream<List<T>> stream() {
    attempts++;
    return attempts == 1
        ? Stream<List<T>>.error(StateError('injected error'))
        : Stream.value(_data);
  }
}

Override localePin(Locale? value) =>
    localeProvider.overrideWith(() => _FixedLocale(value));

class _FixedLocale extends LocaleNotifier {
  _FixedLocale(this.seed);

  final Locale? seed;

  @override
  Locale? build() => seed;
}

Override themeModePin(ThemeMode value) =>
    themeModeProvider.overrideWith(() => _FixedThemeMode(value));

class _FixedThemeMode extends ThemeModeNotifier {
  _FixedThemeMode(this.seed);

  final ThemeMode seed;

  @override
  ThemeMode build() => seed;
}

Override onboardingPin(bool value) =>
    onboardingCompletedProvider.overrideWith(() => _FixedOnboarding(value));

class _FixedOnboarding extends OnboardingCompletedNotifier {
  _FixedOnboarding(this.seed);

  final bool seed;

  @override
  bool build() => seed;
}

Override selectedDatePin(DateTime value) =>
    selectedDateProvider.overrideWith(() => _FixedSelectedDate(value));

class _FixedSelectedDate extends SelectedDateNotifier {
  _FixedSelectedDate(this.seed);

  final DateTime seed;

  @override
  DateTime build() => seed;
}

Override tabIndexPin(int value) =>
    tabIndexProvider.overrideWith(() => _FixedTabIndex(value));

class _FixedTabIndex extends TabIndexNotifier {
  _FixedTabIndex(this.seed);

  final int seed;

  @override
  int build() => seed;
}

Override temperatureRangePin(TemperatureRange value) =>
    temperatureRangeProvider.overrideWith(() => _FixedRange(value));

class _FixedRange extends TemperatureRangeNotifier {
  _FixedRange(this.seed);

  final TemperatureRange seed;

  @override
  TemperatureRange build() => seed;
}

Override observedCyclesPin(int value) =>
    observedCyclesOutsideAppProvider.overrideWith(() => _FixedObserved(value));

class _FixedObserved extends ObservedCyclesOutsideAppNotifier {
  _FixedObserved(this.seed);

  final int seed;

  @override
  int build() => seed;
}

Override paperShortestPin(int? value) => shortestCycleLengthOutsideAppProvider
    .overrideWith(() => _FixedShortest(value));

class _FixedShortest extends ShortestCycleLengthOutsideAppNotifier {
  _FixedShortest(this.seed);

  final int? seed;

  @override
  int? build() => seed;
}

Override paperEarliestPin(int? value) =>
    earliestFirstHigherCycleDayOutsideAppProvider.overrideWith(
      () => _FixedEarliest(value),
    );

class _FixedEarliest extends EarliestFirstHigherCycleDayOutsideAppNotifier {
  _FixedEarliest(this.seed);

  final int? seed;

  @override
  int? build() => seed;
}

Override cycleMemoryBasisPin(CycleMemoryBasis value) =>
    cycleMemoryBasisProvider.overrideWith(() => _FixedMemoryBasis(value));

class _FixedMemoryBasis extends CycleMemoryBasisNotifier {
  _FixedMemoryBasis(this.seed);

  final CycleMemoryBasis seed;

  @override
  CycleMemoryBasis build() => seed;
}

Override pdfExportNamePin(String? value) =>
    pdfExportNameProvider.overrideWith(() => _FixedPdfName(value));

class _FixedPdfName extends PdfExportNameNotifier {
  _FixedPdfName(this.seed);

  final String? seed;

  @override
  String? build() => seed;
}

Override pdfExportBirthDatePin(DateTime? value) =>
    pdfExportBirthDateProvider.overrideWith(() => _FixedPdfBirth(value));

class _FixedPdfBirth extends PdfExportBirthDateNotifier {
  _FixedPdfBirth(this.seed);

  final DateTime? seed;

  @override
  DateTime? build() => seed;
}

Override diaryTrackPin(DiaryTrack value) =>
    diaryTrackProvider.overrideWith(() => _FixedDiaryTrack(value));

class _FixedDiaryTrack extends DiaryTrackNotifier {
  _FixedDiaryTrack(this.seed);

  final DiaryTrack seed;

  @override
  DiaryTrack build() => seed;
}

Override customDiaryCategoriesPin(List<CustomCategory> value) =>
    customDiaryCategoriesProvider.overrideWith(() => _FixedCategories(value));

class _FixedCategories extends CustomDiaryCategoriesNotifier {
  _FixedCategories(this.seed);

  final List<CustomCategory> seed;

  @override
  List<CustomCategory> build() => seed;
}

Override lastExportAtPin(DateTime? value) =>
    lastExportAtProvider.overrideWith(() => _FixedLastExportAt(value));

class _FixedLastExportAt extends LastExportAtNotifier {
  _FixedLastExportAt(this.seed);

  final DateTime? seed;

  @override
  DateTime? build() => seed;
}

Override backupReminderIntervalPin(BackupReminderInterval value) =>
    backupReminderIntervalProvider.overrideWith(
      () => _FixedBackupReminderInterval(value),
    );

class _FixedBackupReminderInterval extends BackupReminderIntervalNotifier {
  _FixedBackupReminderInterval(this.seed);

  final BackupReminderInterval seed;

  @override
  BackupReminderInterval build() => seed;
}

Override backupReminderSnoozedUntilPin(DateTime? value) =>
    backupReminderSnoozedUntilProvider.overrideWith(
      () => _FixedBackupReminderSnooze(value),
    );

class _FixedBackupReminderSnooze extends BackupReminderSnoozedUntilNotifier {
  _FixedBackupReminderSnooze(this.seed);

  final DateTime? seed;

  @override
  DateTime? build() => seed;
}
