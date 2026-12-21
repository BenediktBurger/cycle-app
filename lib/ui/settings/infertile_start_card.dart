import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/cycle_grouping.dart';
import '../../domain/date_only.dart';
import '../../domain/infertile_start.dart';
import '../../domain/infertile_start_rule.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../infertile_start_dialog.dart';
import '../section_header.dart';
import '../stream_error.dart';

bool _hasLoadedValue<T>(AsyncValue<T> value) =>
    value.hasValue && !value.isLoading && !value.hasError;

String _currentValueLabel(
  AppLocalizations l10n,
  Cycle? currentCycle,
  InfertileStartEntry? currentEntry,
) {
  if (currentCycle == null) return l10n.settingsInfertileStartCurrentNoCycle;
  if (currentEntry == null) {
    return l10n.settingsInfertileStartCurrentNoEntry;
  }
  return l10n.settingsInfertileStartCurrentValue(
    l10n.settingsInfertileStartDays(currentEntry.days),
  );
}

final class InfertileStartCard extends ConsumerWidget {
  const InfertileStartCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final historyAsync = ref.watch(infertileStartEntriesProvider);
    final entriesAsync = ref.watch(dailyEntriesProvider);
    final marksAsync = ref.watch(marksProvider);
    final historyReady = _hasLoadedValue(historyAsync);
    final inputsReady =
        _hasLoadedValue(entriesAsync) && _hasLoadedValue(marksAsync);
    final failedInputScope = entriesAsync.hasError
        ? 'entries'
        : marksAsync.hasError
        ? 'marks'
        : null;
    final addButton = FilledButton.icon(
      key: const ValueKey('infertileStartAddButton'),
      onPressed: () => showInfertileStartDialog(context),
      icon: const Icon(Icons.add),
      label: Text(l10n.settingsInfertileStartAddNew),
    );

    return Card(
      key: const ValueKey('infertileStartCard'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: l10n.settingsInfertileStartTitle,
              info: l10n.settingsInfertileStartInfo,
              infoKey: const ValueKey('infertileStartInfo'),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.settingsInfertileStartSafetyHint,
              key: const ValueKey('infertileStartSafetyHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (historyAsync.hasError) ...[
              const SizedBox(height: 8),
              StreamLoadError(
                scope: 'infertileStartEntries',
                onRetry: () => ref.invalidate(infertileStartEntriesProvider),
              ),
              const SizedBox(height: 8),
              addButton,
            ] else if (!historyReady) ...[
              const SizedBox(height: 8),
              const SizedBox(
                height: 48,
                child: Center(child: CircularProgressIndicator()),
              ),
              const SizedBox(height: 8),
              addButton,
            ] else if (failedInputScope != null) ...[
              const SizedBox(height: 8),
              StreamLoadError(
                scope: failedInputScope,
                onRetry: () {
                  if (entriesAsync.hasError) {
                    ref.invalidate(dailyEntriesProvider);
                  }
                  if (marksAsync.hasError) {
                    ref.invalidate(marksProvider);
                  }
                },
              ),
              const SizedBox(height: 8),
              addButton,
            ] else if (!inputsReady) ...[
              const SizedBox(height: 8),
              const SizedBox(
                height: 48,
                child: Center(child: CircularProgressIndicator()),
              ),
              const SizedBox(height: 8),
              addButton,
            ] else
              ..._loadedContent(
                context,
                ref,
                l10n,
                historyAsync.value!,
                addButton,
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _loadedContent(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    List<InfertileStartEntry> entries,
    Widget addButton,
  ) {
    final locale = Localizations.localeOf(context).toString();
    final derived = ref.watch(derivedCycleDataProvider);
    final today = DateOnly.normalize(ref.watch(nowProvider)());
    final currentCycle = currentMarkOpenedCycle(derived.cycles, today);
    final currentEntry = currentCycle == null
        ? null
        : effectiveInfertileStartEntry(entries, currentCycle.startDate);
    final observedOutside = ref.watch(observedCyclesOutsideAppProvider);
    final evaluatedOutside = ref.watch(evaluatedCyclesOutsideAppProvider);
    final shortestOutside = ref.watch(shortestCycleLengthOutsideAppProvider);
    final earliestOutside = ref.watch(
      earliestFirstHigherCycleDayOutsideAppProvider,
    );
    final liveRule = currentCycle == null
        ? null
        : evaluateInfertileStartRule(
            evaluations: derived.evaluations,
            governedCycleStart: currentCycle.startDate,
            observedCyclesOutsideApp: observedOutside,
            shortestCycleLengthOutsideApp: shortestOutside,
            evaluatedCyclesOutsideApp: evaluatedOutside,
            earliestFirstHigherCycleDayOutsideApp: earliestOutside,
          );
    final warns =
        currentEntry != null &&
        liveRule != null &&
        liveRule.warnsForDays(currentEntry.days);
    final historyEntries = [...entries]
      ..sort((a, b) => DateOnly.daysBetween(b.effectiveFrom, a.effectiveFrom));
    final dateFormat = DateFormat.yMd(locale);

    return [
      const SizedBox(height: 8),
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: _currentValueLabel(l10n, currentCycle, currentEntry),
            ),
            if (currentEntry?.note case final note?) ...[
              const TextSpan(text: ' '),
              TextSpan(
                text: l10n.settingsInfertileStartNoteSuffix(note),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        key: const ValueKey('infertileStartCurrentValue'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      if (currentEntry != null)
        Text(
          l10n.settingsInfertileStartValidSince(
            dateFormat.format(DateOnly.normalize(currentEntry.effectiveFrom)),
          ),
          key: const ValueKey('infertileStartValidSince'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      if (liveRule != null)
        Text(
          l10n.settingsInfertileStartLiveRuleCheck(
            describeInfertileStartRule(l10n, liveRule.kind, liveRule.bound),
          ),
          key: const ValueKey('infertileStartLiveRuleCheck'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      if (warns)
        Text(
          l10n.settingsInfertileStartWarning(
            l10n.settingsInfertileStartDays(currentEntry.days),
            describeInfertileStartRule(l10n, liveRule.kind, liveRule.bound),
          ),
          key: const ValueKey('infertileStartLiveWarning'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      const SizedBox(height: 8),
      addButton,
      const SizedBox(height: 12),
      Text(
        l10n.settingsInfertileStartHistoryTitle,
        style: Theme.of(context).textTheme.titleSmall,
      ),
      if (historyEntries.isEmpty)
        Text(
          l10n.settingsInfertileStartHistoryEmpty,
          style: Theme.of(context).textTheme.bodySmall,
        )
      else
        for (final entry in historyEntries)
          _HistoryRow(
            entry: entry,
            dateLabel: dateFormat.format(
              DateOnly.normalize(entry.effectiveFrom),
            ),
            onEdit: () => showInfertileStartDialog(context, entry: entry),
            onDelete: () => _delete(context, ref, entry),
          ),
    ];
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    InfertileStartEntry entry,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(infertileStartWriterProvider).delete(entry.effectiveFrom);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.deleteDataFailed)));
    }
  }
}

final class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.entry,
    required this.dateLabel,
    required this.onEdit,
    required this.onDelete,
  });

  final InfertileStartEntry entry;
  final String dateLabel;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isoDay = formatIsoDate(entry.effectiveFrom);
    final snapshot = entry.ruleAtEntry;
    return Padding(
      key: ValueKey('infertileStartRow-$isoDay'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateLabel,
                  key: ValueKey('infertileStartRowDate-$isoDay'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  l10n.settingsInfertileStartDays(entry.days),
                  key: ValueKey('infertileStartRowDays-$isoDay'),
                ),
                if (entry.note case final note?)
                  Text(
                    note,
                    key: ValueKey('infertileStartRowNote-$isoDay'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (snapshot != null)
                  Text(
                    l10n.settingsInfertileStartHistoryStoredRule(
                      describeInfertileStartRule(
                        l10n,
                        snapshot.kind,
                        snapshot.bound,
                      ),
                    ),
                    key: ValueKey('infertileStartRowRule-$isoDay'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('infertileStartRowEdit-$isoDay'),
            tooltip: l10n.settingsInfertileStartEdit,
            icon: const Icon(Icons.edit_outlined),
            onPressed: onEdit,
            visualDensity: VisualDensity.compact,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          IconButton(
            key: ValueKey('infertileStartRowDelete-$isoDay'),
            tooltip: l10n.settingsInfertileStartDelete,
            icon: const Icon(Icons.delete_outline),
            onPressed: onDelete,
            visualDensity: VisualDensity.compact,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
