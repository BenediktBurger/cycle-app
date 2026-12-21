// Settings persistence end-to-end: the three general settings (language,
// theme mode, temperature range) survive an app restart. The tests pump the
// REAL CycleApp against the in-memory drift database override (appScope): a
// seeded app_settings table must be hydrated into the UI after the database
// opens, a live choice must never be clobbered by hydration, and
// settings-screen choices must be written back through to that table.
//
// The platform locale is simulated through the test binding's dispatcher
// (same pattern as locale_test.dart), so hydration and write-through both
// act on deliberate choices rather than on the system default. The
// provider-level unit behavior of the store itself is pinned in
// test/db/settings_store_test.dart.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/db/settings_store.dart';
import 'package:cycle_app/domain/backup_reminder.dart';
import 'package:cycle_app/domain/custom_categories.dart';
import 'package:cycle_app/domain/temperature_range.dart';
import 'package:cycle_app/main.dart';
import 'package:cycle_app/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';
import 'support/finders.dart';
import 'support/range_slider.dart';
import 'support/viewport.dart';

/// The current slider values of the temperature-range card.
RangeValues _sliderValues(WidgetTester tester) => tester
    .widget<RangeSlider>(find.byKey(const ValueKey('temperatureRangeSlider')))
    .values;

/// One validated text field's write-through fixtures: the keyed field and
/// error line, the storage key a valid entry writes to, and the
/// valid → rejected → corrected input cycle.
class _ValidatedField {
  final String title;
  final String fieldKey;

  /// The keyed error line the field surfaces for rejected entries — null
  /// when the field validates nothing (then no error is ever shown).
  final String? errorKey;
  final String storageKey;
  final String validInput;
  final Object validStored;
  final String validReason;
  final List<({String input, String reason})> rejectedInputs;
  final String correctedInput;
  final Object correctedStored;
  final String correctedReason;

  const _ValidatedField(
    this.title, {
    required this.fieldKey,
    required this.errorKey,
    required this.storageKey,
    required this.validInput,
    required this.validStored,
    required this.validReason,
    required this.rejectedInputs,
    required this.correctedInput,
    required this.correctedStored,
    required this.correctedReason,
  });
}

const _observedCyclesField = _ValidatedField(
  'entering a count writes through as an integer row; an invalid entry does '
  'not (validation 0 <= n)',
  fieldKey: 'observedCyclesOutsideAppField',
  errorKey: 'observedCyclesOutsideAppFieldError',
  storageKey: SettingKeys.observedCyclesOutsideApp,
  validInput: '3',
  validStored: 3,
  validReason:
      'a valid non-negative integer is written through to '
      'app_settings as a JSON integer',
  rejectedInputs: [
    (input: '-2', reason: 'a negative entry is rejected and never written'),
    (input: '2.5', reason: 'a non-integer entry is rejected and never written'),
  ],
  correctedInput: '9',
  correctedStored: 9,
  correctedReason: 'a corrected entry writes through again',
);

const _paperShortestField = _ValidatedField(
  'a valid shortest-cycle entry writes through; an entry below 1 is rejected '
  'with the error line and never written',
  fieldKey: 'paperShortestCycleLengthField',
  errorKey: 'paperShortestCycleLengthFieldError',
  storageKey: SettingKeys.shortestCycleLengthOutsideApp,
  validInput: '24',
  validStored: 24,
  validReason: 'a valid paper shortest cycle writes through as a JSON integer',
  rejectedInputs: [
    (input: '0', reason: 'an entry below 1 is rejected and never written'),
  ],
  correctedInput: '26',
  correctedStored: 26,
  correctedReason: 'a corrected entry writes through again',
);

const _paperEarliestField = _ValidatedField(
  'a valid earliest-first-higher entry writes through; a non-integer is '
  'rejected with the error line and never written',
  fieldKey: 'paperEarliestFirstHigherCycleDayField',
  errorKey: 'paperEarliestFirstHigherCycleDayFieldError',
  storageKey: SettingKeys.earliestFirstHigherCycleDayOutsideApp,
  validInput: '12',
  validStored: 12,
  validReason:
      'a valid paper earliest first higher writes through as a '
      'JSON integer',
  rejectedInputs: [
    (input: '2.5', reason: 'a non-integer entry is rejected and never written'),
  ],
  correctedInput: '15',
  correctedStored: 15,
  correctedReason: 'a corrected entry writes through again',
);

const _pdfExportNameField = _ValidatedField(
  'a name writes through (the field validates nothing — no entry to reject)',
  fieldKey: 'pdfExportNameField',
  errorKey: null,
  storageKey: SettingKeys.pdfExportName,
  validInput: 'Ada',
  validStored: 'Ada',
  validReason: 'a valid name writes through to app_settings as a JSON string',
  rejectedInputs: [],
  correctedInput: 'Ada Lovelace',
  correctedStored: 'Ada Lovelace',
  correctedReason: 'a second valid entry writes through as well',
);

const _pdfExportBirthDateField = _ValidatedField(
  'a valid birth date writes through; an invalid date stays local (error '
  'line, no row write)',
  fieldKey: 'pdfExportBirthDateField',
  errorKey: 'pdfExportBirthDateFieldError',
  storageKey: SettingKeys.pdfExportBirthDate,
  validInput: '1990-01-02',
  validStored: '1990-01-02',
  validReason: 'a valid birth date writes through as the ISO date string',
  rejectedInputs: [
    (
      input: '1990-02-30',
      reason: 'an invalid date entry is rejected and never written',
    ),
  ],
  correctedInput: '2001-03-15',
  correctedStored: '2001-03-15',
  correctedReason: 'a corrected entry writes through again',
);

/// The write-through cycle of one validated field: a valid entry writes
/// through to the storage key, every rejected entry leaves the stored value
/// standing, and a corrected entry writes again (clearing the keyed error
/// line where the field has one).
Future<void> _validatedWriteThroughCycle(
  WidgetTester tester,
  _ValidatedField field,
) async {
  useTallSurface(tester, width: 900);
  useDeviceLocales(tester, const [Locale('de')]);

  CycleDatabase? db;
  await tester.pumpWidget(appScope(onCreated: (created) => db = created));
  await tester.pumpAndSettle();

  await tester.tap(navLabel('Einstellungen'));
  await tester.pumpAndSettle();

  final fieldUnderTest = find.byKey(ValueKey<String>(field.fieldKey));
  final errorLine = field.errorKey == null
      ? null
      : find.byKey(ValueKey<String>(field.errorKey!));
  final store = SettingsStore(db!.settingsDao);

  await tester.enterText(fieldUnderTest, field.validInput);
  await tester.pumpAndSettle();
  expect(
    await store.readSetting(field.storageKey),
    field.validStored,
    reason: field.validReason,
  );

  for (final rejected in field.rejectedInputs) {
    await tester.enterText(fieldUnderTest, rejected.input);
    await tester.pumpAndSettle();
    expect(
      await store.readSetting(field.storageKey),
      field.validStored,
      reason: rejected.reason,
    );
  }
  if (errorLine != null) {
    expect(
      errorLine,
      findsOneWidget,
      reason: 'the validation error is visible for the rejected entry',
    );
  }

  await tester.enterText(fieldUnderTest, field.correctedInput);
  await tester.pumpAndSettle();
  expect(
    await store.readSetting(field.storageKey),
    field.correctedStored,
    reason: field.correctedReason,
  );
  if (errorLine != null) {
    expect(
      errorLine,
      findsNothing,
      reason: 'the error clears once the entry is valid again',
    );
  }
}

void main() {
  group('observed cycles outside the app', () {
    testWidgets('a persisted outside-app count hydrates into the settings '
        'field on start', (WidgetTester tester) async {
      useTallSurface(tester, width: 900);

      Future<void> seed(CycleDatabase db) =>
          SettingsStore(db.settingsDao).persistObservedCyclesOutsideApp(5);

      await tester.pumpWidget(appScope(locale: const Locale('de'), seed: seed));
      await tester.pumpAndSettle();

      await tester.tap(navLabel('Einstellungen'));
      await tester.pumpAndSettle();

      final field = find.byKey(const ValueKey('observedCyclesOutsideAppField'));
      expect(
        field,
        findsOneWidget,
        reason: 'the outside-app cycles card renders an integer field',
      );
      final textField = tester.widget<TextField>(field);
      expect(
        textField.controller!.text,
        '5',
        reason:
            'the stored count of 5 must appear in the field after the '
            'database opens',
      );
    });

    testWidgets(
      _observedCyclesField.title,
      (tester) => _validatedWriteThroughCycle(tester, _observedCyclesField),
    );

    testWidgets(
      'an external value change resyncs the untouched field and stops '
      'resyncing once the user has typed',
      (WidgetTester tester) async {
        useTallSurface(tester, width: 900);

        await tester.pumpWidget(appScope(locale: const Locale('de')));
        await tester.pumpAndSettle();

        await tester.tap(navLabel('Einstellungen'));
        await tester.pumpAndSettle();

        final field = find.byKey(
          const ValueKey('observedCyclesOutsideAppField'),
        );
        final container = ProviderScope.containerOf(tester.element(field));
        expect(
          tester.widget<TextField>(field).controller!.text,
          '0',
          reason: 'the field starts at the provider default',
        );

        // A write from outside the field itself changes the provider state
        // while the field has not been touched: the visible text follows.
        container.read(observedCyclesOutsideAppProvider.notifier).state = 7;
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(field).controller!.text,
          '7',
          reason: 'an external change must appear in the untouched field',
        );

        // After the user types, the visible text belongs to the user: an
        // external change must not clobber mid-entry.
        await tester.enterText(field, '3');
        await tester.pumpAndSettle();
        container.read(observedCyclesOutsideAppProvider.notifier).state = 11;
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(field).controller!.text,
          '3',
          reason: 'an external change must not overwrite an edited field',
        );
      },
    );
  });

  group('evaluated cycles outside the app', () {
    testWidgets(
      'a persisted evaluated-cycles count hydrates into the provider on start',
      (WidgetTester tester) async {
        Future<void> seed(CycleDatabase db) =>
            SettingsStore(db.settingsDao).persistEvaluatedCyclesOutsideApp(4);

        await tester.pumpWidget(
          appScope(locale: const Locale('de'), seed: seed),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(CycleApp)),
        );
        expect(
          container.read(evaluatedCyclesOutsideAppProvider),
          4,
          reason: 'the stored evaluated-cycles count must fill the provider',
        );
      },
    );

    testWidgets('provider changes write through and an explicit 0 row is '
        'kept', (WidgetTester tester) async {
      CycleDatabase? db;
      await tester.pumpWidget(
        appScope(
          locale: const Locale('de'),
          onCreated: (created) => db = created,
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CycleApp)),
      );
      final store = SettingsStore(db!.settingsDao);

      container.read(evaluatedCyclesOutsideAppProvider.notifier).set(3);
      await tester.pumpAndSettle();
      expect(
        await store.readSetting(SettingKeys.evaluatedCyclesOutsideApp),
        3,
        reason: 'a provider change must write through as a JSON integer row',
      );

      container.read(evaluatedCyclesOutsideAppProvider.notifier).set(0);
      await tester.pumpAndSettle();
      expect(
        await db!.settingsDao.readValue(SettingKeys.evaluatedCyclesOutsideApp),
        '0',
        reason: 'a deliberate zeroing keeps the explicit 0 row',
      );
    });

    testWidgets('a live explicit count is not clobbered by hydration', (
      WidgetTester tester,
    ) async {
      Future<void> seed(CycleDatabase db) =>
          SettingsStore(db.settingsDao).persistEvaluatedCyclesOutsideApp(4);

      await tester.pumpWidget(
        appScope(
          locale: const Locale('de'),
          evaluatedCyclesOutsideApp: 2,
          seed: seed,
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CycleApp)),
      );
      expect(
        container.read(evaluatedCyclesOutsideAppProvider),
        2,
        reason:
            'an already-set count must never be overwritten by the hydrated '
            'snapshot',
      );
    });
  });

  group('paper history outside the app (shortest cycle & earliest first '
      'higher)', () {
    testWidgets('persisted paper values hydrate into the settings fields '
        'on start', (WidgetTester tester) async {
      useTallSurface(tester, width: 900);

      Future<void> seed(CycleDatabase db) async {
        final store = SettingsStore(db.settingsDao);
        await store.persistShortestCycleLengthOutsideApp(21);
        await store.persistEarliestFirstHigherCycleDayOutsideApp(14);
      }

      await tester.pumpWidget(appScope(locale: const Locale('de'), seed: seed));
      await tester.pumpAndSettle();

      await tester.tap(navLabel('Einstellungen'));
      await tester.pumpAndSettle();

      final shortest = find.byKey(
        const ValueKey('paperShortestCycleLengthField'),
      );
      expect(
        shortest,
        findsOneWidget,
        reason: 'the paper-history card renders the shortest-cycle field',
      );
      expect(
        tester.widget<TextField>(shortest).controller!.text,
        '21',
        reason: 'the stored paper shortest cycle must appear in the field',
      );

      final earliest = find.byKey(
        const ValueKey('paperEarliestFirstHigherCycleDayField'),
      );
      expect(
        tester.widget<TextField>(earliest).controller!.text,
        '14',
        reason: 'the stored paper earliest first higher must appear too',
      );
    });

    for (final field in [_paperShortestField, _paperEarliestField]) {
      testWidgets(
        field.title,
        (tester) => _validatedWriteThroughCycle(tester, field),
      );
    }
  });

  group('hydration', () {
    testWidgets('persisted choices are restored into the UI on start', (
      WidgetTester tester,
    ) async {
      // The switchers/pickers sit below the pane's top cards.
      useTallSurface(tester, width: 900);
      // An English device on purpose: the stored non-default choices must
      // beat the device defaults, not merely repeat them.
      useDeviceLocales(tester, const [Locale('en')]);

      Future<void> seed(CycleDatabase db) async {
        final store = SettingsStore(db.settingsDao);
        await store.persistLocale(const Locale('de'));
        await store.persistThemeMode(ThemeMode.dark);
        await store.persistTemperatureRange(
          const TemperatureRange(min: 35.0, max: 39.0),
        );
      }

      await tester.pumpWidget(appScope(seed: seed));
      await tester.pumpAndSettle();

      expect(
        find.text('Tagebuch'),
        findsWidgets,
        reason:
            'the stored German choice must apply over the English '
            'device locale',
      );
      expect(find.text('Diary'), findsNothing);
      expect(
        materializedBrightness(tester),
        Brightness.dark,
        reason:
            'the stored dark choice must apply over the light test '
            'surface',
      );

      await tester.tap(navLabel('Einstellungen'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<SegmentedButton<String>>(settingsLanguageSwitcher())
            .selected,
        const {'de'},
        reason: 'the stored language choice must appear in the switcher',
      );
      expect(
        tester
            .widget<SegmentedButton<ThemeMode>>(settingsThemeSwitcher())
            .selected,
        {ThemeMode.dark},
        reason: 'the stored theme choice must appear in the switcher',
      );
      expect(
        _sliderValues(tester),
        const RangeValues(35.0, 39.0),
        reason: 'the stored range must show in the slider',
      );
    });

    testWidgets('a live explicit choice is not clobbered by hydration', (
      WidgetTester tester,
    ) async {
      Future<void> seed(CycleDatabase db) =>
          SettingsStore(db.settingsDao).persistLocale(const Locale('de'));

      // The appScope override stands for an (older) live choice: English
      // was applied while the stored snapshot says German — the stored
      // snapshot must not overwrite it.
      await tester.pumpWidget(appScope(locale: const Locale('en'), seed: seed));
      await tester.pumpAndSettle();

      expect(
        find.text('Diary'),
        findsWidgets,
        reason:
            'an already-set choice must never be overwritten by the '
            'hydrated snapshot',
      );
      expect(find.text('Tagebuch'), findsNothing);
    });
  });

  group('write-through', () {
    testWidgets('settings-screen choices land in app_settings as JSON rows', (
      WidgetTester tester,
    ) async {
      // The switchers/pickers sit below the pane's top cards.
      useTallSurface(tester, width: 900);
      // A German device on purpose: switching to English is then a real
      // change away from the system default (and the starting UI is
      // German, which decides the labels used below).
      useDeviceLocales(tester, const [Locale('de')]);

      CycleDatabase? db;
      await tester.pumpWidget(appScope(onCreated: (created) => db = created));
      await tester.pumpAndSettle();

      await tester.tap(navLabel('Einstellungen'));
      await tester.pumpAndSettle();

      // Switch language to English (the UI rebuilds under our fingers —
      // the subsequent lookups use the English labels).
      await tester.tap(settingsLanguageSegment('en'));
      await tester.pumpAndSettle();

      // Theme to Dark.
      await tester.tap(settingsThemeSegment('dark'));
      await tester.pumpAndSettle();

      // Range to 35–39 °C: lower thumb left, upper thumb right (the
      // slider values prove the write-through read the same way the
      // provider write does in temperature_range_setting_test.dart).
      await dragRangeThumbToValue(tester, lower: true, value: 35.0);
      await dragRangeThumbToValue(tester, lower: false, value: 39.0);

      // The moment the rows get written is not the UI's business: read
      // back through the typed store on the very handle the app opened.
      final store = SettingsStore(db!.settingsDao);
      expect(
        await store.readSetting(SettingKeys.locale),
        'en',
        reason:
            'the language choice must persist as a JSON-encoded '
            'language code',
      );
      expect(
        await store.readSetting(SettingKeys.themeMode),
        'dark',
        reason: 'the theme choice must persist as the enum-name token',
      );
      expect(await store.readSetting(SettingKeys.temperatureRange), {
        'min': 35.0,
        'max': 39.0,
      }, reason: 'the range choice must persist as its JSON map');
    });
  });

  group('custom diary categories (definitions)', () {
    testWidgets('a persisted definitions row hydrates into the provider', (
      WidgetTester tester,
    ) async {
      Future<void> seed(CycleDatabase db) =>
          SettingsStore(db.settingsDao).persistCustomCategories(const [
            CustomCategory(name: 'Sport', items: ['Joggen', 'Kraft']),
            CustomCategory(name: 'Medikamente', visible: false),
          ]);

      await tester.pumpWidget(appScope(locale: const Locale('de'), seed: seed));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CycleApp)),
      );
      expect(container.read(customDiaryCategoriesProvider), const [
        CustomCategory(name: 'Sport', items: ['Joggen', 'Kraft']),
        CustomCategory(name: 'Medikamente', visible: false),
      ], reason: 'the stored definitions must fill the untouched provider');
    });

    testWidgets('provider changes write through to the definitions row', (
      WidgetTester tester,
    ) async {
      CycleDatabase? db;
      await tester.pumpWidget(
        appScope(
          locale: const Locale('de'),
          onCreated: (created) => db = created,
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(CycleApp)),
      );
      expect(
        container.read(customDiaryCategoriesProvider),
        isEmpty,
        reason: 'the untouched sentinel is the empty list',
      );

      container.read(customDiaryCategoriesProvider.notifier).set(const [
        CustomCategory(name: 'Medikamente', items: ['Eisen']),
      ]);
      await tester.pumpAndSettle();

      expect(
        await SettingsStore(
          db!.settingsDao,
        ).readSetting(SettingKeys.customDiaryCategories),
        [
          {
            'name': 'Medikamente',
            'visible': true,
            'items': ['Eisen'],
          },
        ],
        reason: 'a provider change must land in app_settings as its JSON list',
      );
    });
  });

  group('backup reminder notifiers', () {
    test('defaults follow the store defaults and set writes the state', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(lastExportAtProvider), isNull);
      expect(
        container.read(backupReminderIntervalProvider),
        BackupReminderInterval.quarterly,
        reason: 'quarterly is the default without an explicit row',
      );
      expect(container.read(backupReminderSnoozedUntilProvider), isNull);

      final exportedAt = DateTime.utc(2026, 1, 15, 10, 30);
      final snoozedUntil = DateTime.utc(2026, 2, 1);
      container.read(lastExportAtProvider.notifier).set(exportedAt);
      container
          .read(backupReminderIntervalProvider.notifier)
          .set(BackupReminderInterval.monthly);
      container
          .read(backupReminderSnoozedUntilProvider.notifier)
          .set(snoozedUntil);

      expect(container.read(lastExportAtProvider), exportedAt);
      expect(
        container.read(backupReminderIntervalProvider),
        BackupReminderInterval.monthly,
      );
      expect(container.read(backupReminderSnoozedUntilProvider), snoozedUntil);

      container
          .read(backupReminderIntervalProvider.notifier)
          .set(BackupReminderInterval.off);
      expect(
        container.read(backupReminderIntervalProvider),
        BackupReminderInterval.off,
        reason: 'off is an explicit choice, not the absence of a choice',
      );
    });
  });

  group('PDF export identifying values (name & birth date)', () {
    testWidgets('a persisted name and birth date hydrate into the '
        'PDF-export card on start', (WidgetTester tester) async {
      useTallSurface(tester, width: 900);

      Future<void> seed(CycleDatabase db) async {
        final store = SettingsStore(db.settingsDao);
        await store.persistPdfExportName('Ada Lovelace');
        await store.persistPdfExportBirthDate(DateTime(1990, 1, 2));
      }

      await tester.pumpWidget(appScope(locale: const Locale('de'), seed: seed));
      await tester.pumpAndSettle();

      await tester.tap(navLabel('Einstellungen'));
      await tester.pumpAndSettle();

      final nameField = find.byKey(const ValueKey('pdfExportNameField'));
      expect(
        nameField,
        findsOneWidget,
        reason: 'the PDF-export card renders the name field',
      );
      expect(
        tester.widget<TextField>(nameField).controller!.text,
        'Ada Lovelace',
        reason:
            'the stored name must appear in the field after the '
            'database opens',
      );

      final dateField = find.byKey(const ValueKey('pdfExportBirthDateField'));
      expect(
        tester.widget<TextField>(dateField).controller!.text,
        '1990-01-02',
        reason:
            'the stored birth date appears as the ISO date string the '
            'field exchanges',
      );
    });

    for (final field in [_pdfExportNameField, _pdfExportBirthDateField]) {
      testWidgets(
        field.title,
        (tester) => _validatedWriteThroughCycle(tester, field),
      );
    }
  });

  group('backup reminder (interval & last export)', () {
    Finder reminderDropdown() =>
        find.byKey(const ValueKey('backupReminderIntervalDropdown'));

    DropdownButton<BackupReminderInterval> dropdown(WidgetTester tester) =>
        tester.widget<DropdownButton<BackupReminderInterval>>(
          reminderDropdown(),
        );

    testWidgets('a persisted interval and export instant appear in the export '
        'card on start', (WidgetTester tester) async {
      useTallSurface(tester, width: 900);

      Future<void> seed(CycleDatabase db) async {
        final store = SettingsStore(db.settingsDao);
        await store.persistBackupReminderInterval(
          BackupReminderInterval.monthly,
        );
        await store.persistLastExportAt(DateTime(2026, 5, 4, 12));
      }

      await tester.pumpWidget(appScope(locale: const Locale('de'), seed: seed));
      await tester.pumpAndSettle();

      await openSettingsTab(tester);
      await scrollSettingsCardIntoView(tester, reminderDropdown());

      expect(
        dropdown(tester).value,
        BackupReminderInterval.monthly,
        reason: 'the stored preset must appear in the dropdown after start',
      );
      expect(
        find.text('Letzter Export: 2026-05-04'),
        findsOneWidget,
        reason: 'the stored export instant must appear as its local day',
      );
    });

    testWidgets('changing the dropdown writes the interval row', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester, width: 900);

      CycleDatabase? db;
      await tester.pumpWidget(
        appScope(
          locale: const Locale('de'),
          onCreated: (created) => db = created,
        ),
      );
      await tester.pumpAndSettle();

      await openSettingsTab(tester);
      await scrollSettingsCardIntoView(tester, reminderDropdown());

      await tester.tap(reminderDropdown());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Halbjährlich'));
      await tester.pumpAndSettle();

      expect(
        await SettingsStore(
          db!.settingsDao,
        ).readSetting(SettingKeys.backupReminderInterval),
        'halfYearly',
        reason: 'a preset choice must land in app_settings as its token',
      );
    });

    testWidgets('a live interval choice is not clobbered by hydration', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester, width: 900);

      Future<void> seed(CycleDatabase db) => SettingsStore(
        db.settingsDao,
      ).persistBackupReminderInterval(BackupReminderInterval.halfYearly);

      // The pin stands for a live choice made before the stored snapshot
      // arrived; the hydrated half-yearly row must not overwrite it.
      await tester.pumpWidget(
        appScope(
          locale: const Locale('de'),
          backupReminderInterval: BackupReminderInterval.monthly,
          seed: seed,
        ),
      );
      await tester.pumpAndSettle();

      await openSettingsTab(tester);
      await scrollSettingsCardIntoView(tester, reminderDropdown());

      expect(dropdown(tester).value, BackupReminderInterval.monthly);
    });
  });
}
