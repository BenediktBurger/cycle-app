// The JSON import summary reports the additive infertile-start slice
// instead of treating an infertile-starts-only document as empty.
import 'package:cycle_app/domain/export_import.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/database.dart';
import 'support/finders.dart';

void main() {
  testWidgets('an infertile-starts-only import reports the written entry', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(settingsHarness());
    await tester.pumpAndSettle();
    await scrollSettingsCardIntoView(tester, settingsImportJsonButton());
    await tester.tap(settingsImportJsonButton());
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    final field = find.descendant(of: dialog, matching: find.byType(TextField));
    await tester.enterText(
      field,
      buildExportJson(
        ExportBlob(
          entries: const [],
          marks: const [],
          infertileStarts: const [
            {'effective_from': '2026-03-01', 'days': 6},
          ],
          exportedAt: DateTime.utc(2026, 9, 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: dialog, matching: find.byType(FilledButton)),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('1 Eintrag zur unfruchtbaren Zeit neu'),
      findsOneWidget,
      reason: 'the summary reports the written infertile-start entry',
    );
    expect(
      find.textContaining('nichts zu ändern'),
      findsNothing,
      reason: 'an infertile-starts-only document is not an empty import',
    );
  });

  testWidgets('invalid infertile-start rows are reported instead of "nothing '
      'to change"', (WidgetTester tester) async {
    await tester.pumpWidget(settingsHarness());
    await tester.pumpAndSettle();
    await scrollSettingsCardIntoView(tester, settingsImportJsonButton());
    await tester.tap(settingsImportJsonButton());
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    final field = find.descendant(of: dialog, matching: find.byType(TextField));
    await tester.enterText(
      field,
      buildExportJson(
        ExportBlob(
          entries: const [],
          marks: const [],
          infertileStarts: const [
            {'effective_from': '2026-02-30', 'days': 6},
          ],
          exportedAt: DateTime.utc(2026, 9, 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: dialog, matching: find.byType(FilledButton)),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('1 ungültiger Eintrag zur unfruchtbaren Zeit'),
      findsOneWidget,
    );
    expect(find.textContaining('nichts zu ändern'), findsNothing);
  });

  testWidgets('duplicate infertile-start rows ride the summary alongside '
      'written rows', (WidgetTester tester) async {
    await tester.pumpWidget(settingsHarness());
    await tester.pumpAndSettle();
    await scrollSettingsCardIntoView(tester, settingsImportJsonButton());
    await tester.tap(settingsImportJsonButton());
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    final field = find.descendant(of: dialog, matching: find.byType(TextField));
    await tester.enterText(
      field,
      buildExportJson(
        ExportBlob(
          entries: const [],
          marks: const [],
          infertileStarts: const [
            {'effective_from': '2026-03-01', 'days': 6},
            {'effective_from': '2026-03-01', 'days': 4},
          ],
          exportedAt: DateTime.utc(2026, 9, 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: dialog, matching: find.byType(FilledButton)),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('1 Eintrag zur unfruchtbaren Zeit neu'),
      findsOneWidget,
    );
    expect(
      find.textContaining('1 doppelter Eintrag zur unfruchtbaren Zeit'),
      findsOneWidget,
    );
  });
}
