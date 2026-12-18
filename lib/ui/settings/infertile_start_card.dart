import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/cycle_grouping.dart';
import '../../domain/date_only.dart';
import '../../domain/infertile_start.dart';
import '../../domain/infertile_start_rule.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../infertile_start_dialog.dart';

Cycle? _currentMarkOpenedCycle(List<Cycle> cycles, DateTime today) {
  Cycle? current;
  for (final cycle in cycles) {
    if (!cycle.startsAtMark) continue;
    final start = DateOnly.normalize(cycle.startDate);
    if (start.isAfter(today)) continue;
    if (current == null ||
        start.isAfter(DateOnly.normalize(current.startDate))) {
      current = cycle;
    }
  }
  return current;
}

final class InfertileStartCard extends ConsumerWidget {
  const InfertileStartCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final entries =
        ref.watch(infertileStartEntriesProvider).value ??
        const <InfertileStartEntry>[];
    final derived = ref.watch(derivedCycleDataProvider);
    final today = DateOnly.normalize(ref.watch(nowProvider)());
    final currentCycle = _currentMarkOpenedCycle(derived.cycles, today);
    final currentEntry = currentCycle == null
        ? null
        : effectiveInfertileStartEntry(entries, currentCycle.startDate);
    final observedOutside = ref.watch(observedCyclesOutsideAppProvider);
    final shortestOutside = ref.watch(shortestCycleLengthOutsideAppProvider);
    final memoryBasis = ref.watch(cycleMemoryBasisProvider);
    final liveRule = currentCycle == null
        ? null
        : evaluateInfertileStartRule(
            evaluations: derived.evaluations,
            governedCycleStart: currentCycle.startDate,
            observedCyclesOutsideApp: observedOutside,
            shortestCycleLengthOutsideApp: shortestOutside,
            memoryBasis: memoryBasis,
          );
    final warns =
        currentEntry != null &&
        liveRule != null &&
        liveRule.warnsForDays(currentEntry.days);

    return Card(
      key: const ValueKey('infertileStartCard'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.settingsInfertileStartTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Tooltip(
                  message: l10n.settingsInfertileStartRuleHelper,
                  child: const Icon(Icons.info_outline, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.settingsInfertileStartRuleHelper,
              key: const ValueKey('infertileStartRuleHelper'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.settingsInfertileStartCurrentValue,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (currentCycle == null)
              Text(
                l10n.settingsInfertileStartNoCurrentCycle,
                key: const ValueKey('infertileStartCurrentValue'),
                style: Theme.of(context).textTheme.bodySmall,
              )
            else if (currentEntry == null)
              Text(
                l10n.settingsInfertileStartNoEntry,
                key: const ValueKey('infertileStartCurrentValue'),
              )
            else ...[
              Text(
                l10n.settingsInfertileStartDays(currentEntry.days),
                key: const ValueKey('infertileStartCurrentValue'),
              ),
              if (currentEntry.note case final note?)
                Text(
                  note,
                  key: const ValueKey('infertileStartCurrentNote'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
            if (liveRule != null)
              Text(
                l10n.settingsInfertileStartLiveRuleCheck(
                  describeInfertileStartRule(
                    l10n,
                    liveRule.kind,
                    liveRule.bound,
                  ),
                ),
                key: const ValueKey('infertileStartLiveRuleCheck'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (warns)
              Text(
                l10n.settingsInfertileStartWarning(
                  l10n.settingsInfertileStartDays(currentEntry.days),
                  describeInfertileStartRule(
                    l10n,
                    liveRule.kind,
                    liveRule.bound,
                  ),
                ),
                key: const ValueKey('infertileStartLiveWarning'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            const SizedBox(height: 12),
            Text(
              l10n.settingsInfertileStartMemoryLabel,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<CycleMemoryBasis>(
                key: const ValueKey('infertileStartMemoryBasisSelector'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: CycleMemoryBasis.notGiven,
                    label: Text(l10n.settingsInfertileStartMemoryNotGiven),
                  ),
                  ButtonSegment(
                    value: CycleMemoryBasis.aboutFourWeeks,
                    label: Text(l10n.settingsInfertileStartMemoryFourWeeks),
                  ),
                  ButtonSegment(
                    value: CycleMemoryBasis.aboutThreeWeeks,
                    label: Text(l10n.settingsInfertileStartMemoryThreeWeeks),
                  ),
                ],
                selected: {memoryBasis},
                onSelectionChanged: (selected) => ref
                    .read(cycleMemoryBasisProvider.notifier)
                    .set(selected.first),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.settingsInfertileStartMemoryHelper,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.settingsInfertileStartPaperHistoryNote,
              key: const ValueKey('infertileStartPaperHistoryNote'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  l10n.settingsInfertileStartHistoryTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                TextButton.icon(
                  key: const ValueKey('infertileStartAddButton'),
                  onPressed: () => showInfertileStartDialog(context),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.settingsInfertileStartAdd),
                ),
              ],
            ),
            if (entries.isEmpty)
              Text(
                l10n.settingsInfertileStartHistoryEmpty,
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              for (final entry in entries)
                _HistoryRow(
                  entry: entry,
                  dateLabel: DateFormat.yMd(
                    locale,
                  ).format(DateOnly.normalize(entry.effectiveFrom)),
                  onEdit: () => showInfertileStartDialog(context, entry: entry),
                  onDelete: () => _delete(context, ref, entry),
                ),
          ],
        ),
      ),
    );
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
          ),
          IconButton(
            key: ValueKey('infertileStartRowDelete-$isoDay'),
            tooltip: l10n.settingsInfertileStartDelete,
            icon: const Icon(Icons.delete_outline),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
