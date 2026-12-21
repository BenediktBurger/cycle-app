import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/provider_fixtures.dart';
import 'support/statistics_harness.dart';

void main() {
  group('stream error retry surfaces', () {
    testWidgets('a marks stream error shows the retry surface instead of '
        'the statistics cards, and retry restores them', (tester) async {
      final marksRetry = StreamRetryFixture(screenMarks());
      await pumpStats(
        tester,
        entries: screenEntries(),
        marks: screenMarks(),
        marksStreamFactory: marksRetry.stream,
      );
      await tester.pumpAndSettle();

      // NOT the statistics cards computed with silently-empty marks.
      expect(countCard(), findsNothing);
      expect(find.text('Loading failed'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('marksStreamRetryButton')),
        findsOneWidget,
        reason: 'the error branch carries a retry affordance',
      );

      await tester.tap(find.byKey(const ValueKey('marksStreamRetryButton')));
      await tester.pumpAndSettle();

      expect(
        countCard(),
        findsOneWidget,
        reason:
            'the retry re-subscribed '
            'the provider and the real content rendered',
      );
      expect(
        marksRetry.attempts,
        2,
        reason: 'the retry re-invoked the stream factory',
      );
    });

    testWidgets('an entries stream error gains the retry affordance, and '
        'retry restores the cards', (tester) async {
      final entriesRetry = StreamRetryFixture(screenEntries());
      await pumpStats(
        tester,
        entries: screenEntries(),
        marks: screenMarks(),
        entriesStreamFactory: entriesRetry.stream,
      );
      await tester.pumpAndSettle();

      expect(countCard(), findsNothing);
      expect(find.text('Loading failed'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('entriesStreamRetryButton')),
        findsOneWidget,
        reason: 'the error branch carries a retry affordance',
      );

      await tester.tap(find.byKey(const ValueKey('entriesStreamRetryButton')));
      await tester.pumpAndSettle();

      expect(countCard(), findsOneWidget);
      expect(entriesRetry.attempts, 2);
    });
  });
}
