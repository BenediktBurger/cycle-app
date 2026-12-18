// Add/edit dialog for "Unfruchtbare Zeit am Zyklusanfang": default date,
// governed-cycle preview, calculated suggestion, note and validation. Writes
// go through the provider CRUD seam; warnings never rewrite or clip a value.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../domain/date_only.dart';
import '../domain/infertile_start.dart';
import '../domain/infertile_start_rule.dart';
import '../domain/statistics.dart';
import '../l10n/app_localizations.dart';
import '../providers.dart';

String infertileStartRuleName(
  AppLocalizations l10n,
  InfertileStartRuleKind kind,
) {
  return switch (kind) {
    InfertileStartRuleKind.doring => l10n.settingsInfertileStartRuleDoring,
    InfertileStartRuleKind.minus20 => l10n.settingsInfertileStartRuleMinus20,
    InfertileStartRuleKind.sixDay => l10n.settingsInfertileStartRuleSixDay,
    InfertileStartRuleKind.notEstablished =>
      l10n.settingsInfertileStartRuleNotEstablished,
  };
}

String describeInfertileStartRule(
  AppLocalizations l10n,
  InfertileStartRuleKind kind,
  int? bound,
) {
  final name = infertileStartRuleName(l10n, kind);
  if (kind == InfertileStartRuleKind.notEstablished || bound == null) {
    return name;
  }
  return '$name — ${l10n.settingsInfertileStartRuleBound(bound)}';
}

Future<void> showInfertileStartDialog(
  BuildContext context, {
  InfertileStartEntry? entry,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => InfertileStartDialog(entry: entry),
  );
}

final class InfertileStartDialog extends ConsumerStatefulWidget {
  const InfertileStartDialog({super.key, this.entry});

  final InfertileStartEntry? entry;

  @override
  ConsumerState<InfertileStartDialog> createState() =>
      _InfertileStartDialogState();
}

final class _InfertileStartDialogState
    extends ConsumerState<InfertileStartDialog> {
  late final TextEditingController _days;
  late final TextEditingController _note;
  late DateTime _date;
  String? _daysError;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _date = entry == null
        ? defaultInfertileStartEffectiveDate(
            entries:
                ref.read(infertileStartEntriesProvider).value ??
                const <InfertileStartEntry>[],
            cycles: ref.read(derivedCycleDataProvider).cycles,
            today: DateOnly.normalize(ref.read(nowProvider)()),
          )
        : DateOnly.normalize(entry.effectiveFrom);
    _days = TextEditingController(text: entry == null ? '' : '${entry.days}');
    _note = TextEditingController(text: entry?.note ?? '');
  }

  @override
  void dispose() {
    _days.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _date = DateOnly.normalize(picked));
    }
  }

  ({InfertileStartPreview preview, InfertileStartRuleResult? rule})
  _evaluatePreview({
    required DateTime date,
    required List<InfertileStartEntry> entries,
    required DerivedCycleData derived,
    required DateTime today,
    required int observedCyclesOutsideApp,
    required int evaluatedCyclesOutsideApp,
    required int? shortestCycleLengthOutsideApp,
    required int? earliestFirstHigherCycleDayOutsideApp,
  }) {
    final parsedDays = int.tryParse(_days.text.trim());
    final candidate = InfertileStartEntry(
      effectiveFrom: date,
      days: parsedDays != null && parsedDays >= 0
          ? parsedDays
          : (widget.entry?.days ?? 0),
    );
    final preview = previewInfertileStartCandidate(
      existingEntries: entries,
      candidate: candidate,
      replacingEffectiveFrom: widget.entry?.effectiveFrom,
      cycles: derived.cycles,
      today: today,
    );
    final governedStart = preview.firstGovernedCycleStart;
    final rule = governedStart == null
        ? null
        : evaluateInfertileStartRule(
            evaluations: derived.evaluations,
            governedCycleStart: governedStart,
            observedCyclesOutsideApp: observedCyclesOutsideApp,
            shortestCycleLengthOutsideApp: shortestCycleLengthOutsideApp,
            evaluatedCyclesOutsideApp: evaluatedCyclesOutsideApp,
            earliestFirstHigherCycleDayOutsideApp:
                earliestFirstHigherCycleDayOutsideApp,
          );
    return (preview: preview, rule: rule);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final days = int.tryParse(_days.text.trim());
    if (days == null || days < 0) {
      setState(() => _daysError = l10n.settingsInfertileStartDaysError);
      return;
    }
    setState(() => _daysError = null);
    final entries =
        ref.read(infertileStartEntriesProvider).value ??
        const <InfertileStartEntry>[];
    final evaluated = _evaluatePreview(
      date: _date,
      entries: entries,
      derived: ref.read(derivedCycleDataProvider),
      today: DateOnly.normalize(ref.read(nowProvider)()),
      observedCyclesOutsideApp: ref.read(observedCyclesOutsideAppProvider),
      evaluatedCyclesOutsideApp: ref.read(evaluatedCyclesOutsideAppProvider),
      shortestCycleLengthOutsideApp: ref.read(
        shortestCycleLengthOutsideAppProvider,
      ),
      earliestFirstHigherCycleDayOutsideApp: ref.read(
        earliestFirstHigherCycleDayOutsideAppProvider,
      ),
    );
    try {
      await ref
          .read(infertileStartWriterProvider)
          .save(
            effectiveFrom: _date,
            days: days,
            note: normalizeInfertileStartNote(_note.text),
            ruleAtEntry: evaluated.rule?.toSnapshot(),
            replacingEffectiveFrom: widget.entry?.effectiveFrom,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.saveFailed)));
    }
  }

  Future<void> _delete() async {
    final entry = widget.entry;
    if (entry == null) return;
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(infertileStartWriterProvider).delete(entry.effectiveFrom);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.deleteDataFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final entry = widget.entry;
    final bodySmall = Theme.of(context).textTheme.bodySmall;
    final errorStyle = bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.error,
    );

    final entries =
        ref.watch(infertileStartEntriesProvider).value ??
        const <InfertileStartEntry>[];
    final derived = ref.watch(derivedCycleDataProvider);
    final today = DateOnly.normalize(ref.watch(nowProvider)());
    final observedOutside = ref.watch(observedCyclesOutsideAppProvider);
    final evaluatedOutside = ref.watch(evaluatedCyclesOutsideAppProvider);
    final shortestOutside = ref.watch(shortestCycleLengthOutsideAppProvider);
    final earliestOutside = ref.watch(
      earliestFirstHigherCycleDayOutsideAppProvider,
    );
    final evaluated = _evaluatePreview(
      date: _date,
      entries: entries,
      derived: derived,
      today: today,
      observedCyclesOutsideApp: observedOutside,
      evaluatedCyclesOutsideApp: evaluatedOutside,
      shortestCycleLengthOutsideApp: shortestOutside,
      earliestFirstHigherCycleDayOutsideApp: earliestOutside,
    );
    final preview = evaluated.preview;
    final liveRule = evaluated.rule;
    final governedStart = preview.firstGovernedCycleStart;
    final parsedDays = int.tryParse(_days.text.trim());
    final warns =
        liveRule != null &&
        parsedDays != null &&
        parsedDays >= 0 &&
        liveRule.warnsForDays(parsedDays);

    final previewText = governedStart != null
        ? l10n.settingsInfertileStartPreviewGoverned(
            DateFormat.yMd(locale).format(governedStart),
          )
        : !preview.hasCycleAtOrAfterEffectiveDate
        ? l10n.settingsInfertileStartPreviewNoCycleYet
        : l10n.settingsInfertileStartPreviewCovered;

    return AlertDialog(
      title: Text(
        entry == null
            ? l10n.settingsInfertileStartAdd
            : l10n.settingsInfertileStartEdit,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.settingsInfertileStartEffectiveFrom, style: bodySmall),
            TextButton(
              key: const ValueKey('infertileStartDialogDateButton'),
              onPressed: _pickDate,
              child: Text(DateFormat.yMd(locale).format(_date)),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('infertileStartDialogDaysField'),
              controller: _days,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.settingsInfertileStartDaysLabel,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _daysError = null),
            ),
            if (_daysError != null)
              Text(
                _daysError!,
                key: const ValueKey('infertileStartDialogDaysError'),
                style: errorStyle,
              ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('infertileStartDialogNoteField'),
              controller: _note,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: l10n.settingsInfertileStartNoteLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.settingsInfertileStartRuleHelper,
              key: const ValueKey('infertileStartDialogRuleHelper'),
              style: bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              previewText,
              key: const ValueKey('infertileStartDialogPreview'),
              style: bodySmall,
            ),
            if (preview.governsPastCycles)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.settingsInfertileStartPreviewPastWarning,
                  key: const ValueKey('infertileStartDialogPastWarning'),
                  style: errorStyle,
                ),
              ),
            if (liveRule != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.settingsInfertileStartLiveRuleCheck(
                    describeInfertileStartRule(
                      l10n,
                      liveRule.kind,
                      liveRule.bound,
                    ),
                  ),
                  key: const ValueKey('infertileStartDialogLiveRuleCheck'),
                  style: bodySmall,
                ),
              ),
            if (warns)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.settingsInfertileStartDialogWarning(
                    l10n.settingsInfertileStartDays(parsedDays),
                    describeInfertileStartRule(
                      l10n,
                      liveRule.kind,
                      liveRule.bound,
                    ),
                  ),
                  key: const ValueKey('infertileStartDialogWarning'),
                  style: errorStyle,
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (entry != null)
          TextButton(
            key: const ValueKey('infertileStartDialogDelete'),
            onPressed: _delete,
            child: Text(l10n.settingsInfertileStartDelete),
          ),
        TextButton(
          key: const ValueKey('infertileStartDialogCancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          key: const ValueKey('infertileStartDialogSave'),
          onPressed: _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
