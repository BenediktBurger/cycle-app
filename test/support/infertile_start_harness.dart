// Shared harness for the infertile-start card and dialog widget tests: the
// settings screen over the in-memory database, key-based finders, fixed-date
// helpers and cycle-entry seeding.
import 'package:cycle_app/db/cycle_database.dart';
import 'package:cycle_app/domain/date_only.dart';
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'database.dart';
import 'viewport.dart';

final deL10n = lookupAppLocalizations(const Locale('de'));
final enL10n = lookupAppLocalizations(const Locale('en'));

Finder card() => find.byKey(const ValueKey('infertileStartCard'));
Finder infoButton() => find.byKey(const ValueKey('infertileStartInfo'));
Finder safetyHint() => find.byKey(const ValueKey('infertileStartSafetyHint'));
Finder currentValue() =>
    find.byKey(const ValueKey('infertileStartCurrentValue'));
Finder validSince() => find.byKey(const ValueKey('infertileStartValidSince'));
Finder cardLiveCheck() =>
    find.byKey(const ValueKey('infertileStartLiveRuleCheck'));
Finder liveWarning() => find.byKey(const ValueKey('infertileStartLiveWarning'));
Finder addButton() => find.byKey(const ValueKey('infertileStartAddButton'));
Finder row(String iso) => find.byKey(ValueKey('infertileStartRow-$iso'));
Finder rowDate(String iso) =>
    find.byKey(ValueKey('infertileStartRowDate-$iso'));
Finder rowDays(String iso) =>
    find.byKey(ValueKey('infertileStartRowDays-$iso'));
Finder rowNote(String iso) =>
    find.byKey(ValueKey('infertileStartRowNote-$iso'));
Finder rowRule(String iso) =>
    find.byKey(ValueKey('infertileStartRowRule-$iso'));
Finder editButton(String iso) =>
    find.byKey(ValueKey('infertileStartRowEdit-$iso'));
Finder deleteButton(String iso) =>
    find.byKey(ValueKey('infertileStartRowDelete-$iso'));

Finder inCard(Finder finder) => find.descendant(of: card(), matching: finder);
Finder loading() => inCard(find.byType(CircularProgressIndicator));
Finder streamLoadError(String scope) =>
    inCard(find.byKey(ValueKey('${scope}StreamLoadError')));
Finder streamRetryButton(String scope) =>
    inCard(find.byKey(ValueKey('${scope}StreamRetryButton')));

Finder dialog() => find.byType(AlertDialog);
Finder inDialog(Key key) =>
    find.descendant(of: dialog(), matching: find.byKey(key));
Finder dateButton() =>
    find.byKey(const ValueKey('infertileStartDialogDateButton'));
Finder daysField() =>
    find.byKey(const ValueKey('infertileStartDialogDaysField'));
Finder noteField() =>
    find.byKey(const ValueKey('infertileStartDialogNoteField'));
Finder daysError() =>
    find.byKey(const ValueKey('infertileStartDialogDaysError'));
Finder saveButton() => find.byKey(const ValueKey('infertileStartDialogSave'));
Finder deleteDialogButton() =>
    find.byKey(const ValueKey('infertileStartDialogDelete'));
Finder preview() => find.byKey(const ValueKey('infertileStartDialogPreview'));
Finder pastWarning() =>
    find.byKey(const ValueKey('infertileStartDialogPastWarning'));
Finder dialogLiveCheck() =>
    find.byKey(const ValueKey('infertileStartDialogLiveRuleCheck'));
Finder warning() => find.byKey(const ValueKey('infertileStartDialogWarning'));
Finder ruleHelper() =>
    find.byKey(const ValueKey('infertileStartDialogRuleHelper'));
Finder replaceConfirmButton() =>
    find.byKey(const ValueKey('infertileStartDialogReplaceConfirm'));
Finder replaceCancelButton() =>
    find.byKey(const ValueKey('infertileStartDialogReplaceCancel'));

String iso(DateTime date) => formatIsoDate(date);
String dateText(DateTime date) => DateFormat.yMd('de').format(date);
String? textOf(WidgetTester tester, Finder finder) {
  final text = tester.widget<Text>(finder);
  return text.data ?? text.textSpan?.toPlainText();
}

String? dateButtonText(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: dateButton(), matching: find.byType(Text)),
    )
    .data;

String ruleText(String name, int? bound, {AppLocalizations? l10n}) {
  final strings = l10n ?? deL10n;
  return bound == null
      ? name
      : '$name — ${strings.settingsInfertileStartRuleBound(bound)}';
}

RuleSnapshot storedSnapshot({
  InfertileStartRuleKind kind = InfertileStartRuleKind.doring,
  int? bound = 5,
}) => RuleSnapshot(
  kind: kind,
  bound: bound,
  evaluatedCycles: 14,
  inAppCompletedCycles: 16,
  observedCyclesOutsideApp: 3,
  shortestCycle: 27,
  earliestFirstHigherDay: 13,
);

Future<void> seedCycleStart(CycleDatabase db, DateTime start) async {
  await db.marksDao.addMark(start, CycleMarkTypes.cycleStart);
}

Future<CycleDatabase> openCard(
  WidgetTester tester, {
  Locale locale = const Locale('de'),
  Future<void> Function(CycleDatabase db)? seed,
  DateTime Function()? now,
  int? observedCyclesOutsideApp,
  int? evaluatedCyclesOutsideApp,
  int? shortestCycleLengthOutsideApp,
  int? earliestFirstHigherCycleDayOutsideApp,
  CycleDatabase Function()? builder,
  List<Override> overrides = const [],
  Size? viewport,
  bool settle = true,
}) async {
  if (viewport != null) {
    useViewportSize(tester, viewport);
  } else {
    useTallSurface(tester, width: 900, height: 4200);
  }
  late CycleDatabase db;
  await tester.pumpWidget(
    KeyedSubtree(
      key: UniqueKey(),
      child: settingsHarness(
        locale: locale,
        seed: (database) async {
          db = database;
          await seed?.call(database);
        },
        builder: builder,
        now: now,
        observedCyclesOutsideApp: observedCyclesOutsideApp,
        evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
        shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
        earliestFirstHigherCycleDayOutsideApp:
            earliestFirstHigherCycleDayOutsideApp,
        overrides: overrides,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
    await scrollSettingsCardIntoView(tester, card());
  } else {
    await tester.pump();
  }
  return db;
}
