// Add/edit dialog for "Unfruchtbare Zeit am Zyklusanfang". Warnings never
// rewrite or clip a value.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../domain/date_only.dart';
import '../domain/infertile_start.dart';
import '../domain/infertile_start_rule.dart';
import '../domain/statistics.dart';
import '../l10n/app_localizations.dart';
import '../providers.dart';
import 'stream_error.dart';

bool _hasLoadedValue<T>(AsyncValue<T> value) =>
    value.hasValue && !value.isLoading && !value.hasError;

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
  bool _busy = false;
  bool _dateTouched = false;
  bool _dateInitializedFromInputs = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    final today = DateOnly.normalize(ref.read(nowProvider)());
    if (entry != null) {
      _date = DateOnly.normalize(entry.effectiveFrom);
      _dateInitializedFromInputs = true;
    } else {
      final history = ref.read(infertileStartEntriesProvider);
      final entries = ref.read(dailyEntriesProvider);
      final marks = ref.read(marksProvider);
      if (_hasLoadedValue(history) &&
          _hasLoadedValue(entries) &&
          _hasLoadedValue(marks)) {
        final derived = deriveCycleData(
          entries.value!,
          marks.value!,
          today: today,
        );
        _date = defaultInfertileStartEffectiveDate(
          entries: history.value!,
          cycles: derived.cycles,
          today: today,
        );
        _dateInitializedFromInputs = true;
      } else {
        _date = today;
      }
    }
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
    if (_busy) return;
    final year = _date.year;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(year, _date.month, _date.day),
      firstDate: year < 2000 ? DateTime(year, 1, 1) : DateTime(2000),
      lastDate: year > 2100 ? DateTime(year, 12, 31) : DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = DateOnly.normalize(picked);
        _dateTouched = true;
      });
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
      days: parsedDays != null && isValidInfertileStartDays(parsedDays)
          ? parsedDays
          : (widget.entry?.days ?? 0),
      note: normalizeInfertileStartNote(_note.text),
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
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final days = int.tryParse(_days.text.trim());
    if (days == null || !isValidInfertileStartDays(days)) {
      setState(
        () => _daysError = l10n.settingsInfertileStartDaysError(
          maxInfertileStartDays,
        ),
      );
      return;
    }
    final history = ref.read(infertileStartEntriesProvider);
    final entriesAsync = ref.read(dailyEntriesProvider);
    final marksAsync = ref.read(marksProvider);
    if (!_hasLoadedValue(history) ||
        !_hasLoadedValue(entriesAsync) ||
        !_hasLoadedValue(marksAsync)) {
      return;
    }
    final entries = history.value!;
    final today = DateOnly.normalize(ref.read(nowProvider)());
    final derived = deriveCycleData(
      entriesAsync.value!,
      marksAsync.value!,
      today: today,
    );
    final editingOwnDate =
        widget.entry != null &&
        DateOnly.sameDay(widget.entry!.effectiveFrom, _date);
    final targetOccupied =
        !editingOwnDate &&
        entries.any((entry) => DateOnly.sameDay(entry.effectiveFrom, _date));
    setState(() {
      _daysError = null;
      _busy = true;
    });
    try {
      if (targetOccupied) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.settingsInfertileStartReplaceTitle),
            content: Text(l10n.settingsInfertileStartReplaceBody),
            actions: [
              TextButton(
                key: const ValueKey('infertileStartDialogReplaceCancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(
                  MaterialLocalizations.of(dialogContext).cancelButtonLabel,
                ),
              ),
              FilledButton(
                key: const ValueKey('infertileStartDialogReplaceConfirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.settingsInfertileStartReplaceConfirm),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
      }
      final evaluated = _evaluatePreview(
        date: _date,
        entries: entries,
        derived: derived,
        today: today,
        observedCyclesOutsideApp: ref.read(observedCyclesOutsideAppProvider),
        evaluatedCyclesOutsideApp: ref.read(evaluatedCyclesOutsideAppProvider),
        shortestCycleLengthOutsideApp: ref.read(
          shortestCycleLengthOutsideAppProvider,
        ),
        earliestFirstHigherCycleDayOutsideApp: ref.read(
          earliestFirstHigherCycleDayOutsideAppProvider,
        ),
      );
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    final entry = widget.entry;
    if (entry == null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(infertileStartWriterProvider).delete(entry.effectiveFrom);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.deleteDataFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _retryInputs() {
    if (ref.read(infertileStartEntriesProvider).hasError) {
      ref.invalidate(infertileStartEntriesProvider);
    }
    if (ref.read(dailyEntriesProvider).hasError) {
      ref.invalidate(dailyEntriesProvider);
    }
    if (ref.read(marksProvider).hasError) {
      ref.invalidate(marksProvider);
    }
  }

  List<Widget> _actions(
    BuildContext context,
    AppLocalizations l10n, {
    required bool canWrite,
  }) {
    return [
      if (widget.entry != null)
        TextButton(
          key: const ValueKey('infertileStartDialogDelete'),
          onPressed: canWrite && !_busy ? _delete : null,
          child: Text(l10n.settingsInfertileStartDelete),
        ),
      TextButton(
        key: const ValueKey('infertileStartDialogCancel'),
        onPressed: () => Navigator.of(context).pop(),
        child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
      ),
      FilledButton(
        key: const ValueKey('infertileStartDialogSave'),
        onPressed: canWrite && !_busy ? _save : null,
        child: Text(l10n.save),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entry = widget.entry;
    final title = Text(
      entry == null
          ? l10n.settingsInfertileStartAdd
          : l10n.settingsInfertileStartEdit,
    );

    final historyAsync = ref.watch(infertileStartEntriesProvider);
    final entriesAsync = ref.watch(dailyEntriesProvider);
    final marksAsync = ref.watch(marksProvider);
    final ready =
        _hasLoadedValue(historyAsync) &&
        _hasLoadedValue(entriesAsync) &&
        _hasLoadedValue(marksAsync);
    if (!ready) {
      final failedScope = historyAsync.hasError
          ? 'infertileStartEntries'
          : entriesAsync.hasError
          ? 'entries'
          : marksAsync.hasError
          ? 'marks'
          : null;
      return AlertDialog(
        title: title,
        content: failedScope != null
            ? StreamLoadError(scope: failedScope, onRetry: _retryInputs)
            : const SizedBox(
                height: 48,
                child: Center(child: CircularProgressIndicator()),
              ),
        actions: _actions(context, l10n, canWrite: false),
      );
    }

    final locale = Localizations.localeOf(context).toString();
    final bodySmall = Theme.of(context).textTheme.bodySmall;
    final errorStyle = bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.error,
    );
    final entries = historyAsync.value!;
    final today = DateOnly.normalize(ref.watch(nowProvider)());
    final derived = deriveCycleData(
      entriesAsync.value!,
      marksAsync.value!,
      today: today,
    );
    if (!_dateTouched && !_dateInitializedFromInputs) {
      _dateInitializedFromInputs = true;
      final computed = defaultInfertileStartEffectiveDate(
        entries: entries,
        cycles: derived.cycles,
        today: today,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _dateTouched) return;
        if (!DateOnly.sameDay(_date, computed)) {
          setState(() => _date = computed);
        }
      });
    }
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
        isValidInfertileStartDays(parsedDays) &&
        liveRule.warnsForDays(parsedDays);

    final previewText = governedStart != null
        ? l10n.settingsInfertileStartPreviewGoverned(
            DateFormat.yMd(locale).format(governedStart),
          )
        : !preview.hasCycleAtOrAfterEffectiveDate
        ? l10n.settingsInfertileStartPreviewNoCycleYet
        : l10n.settingsInfertileStartPreviewCovered;

    return AlertDialog(
      title: title,
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.settingsInfertileStartEffectiveFrom, style: bodySmall),
            TextButton(
              key: const ValueKey('infertileStartDialogDateButton'),
              onPressed: _busy ? null : _pickDate,
              child: Text(DateFormat.yMd(locale).format(_date)),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('infertileStartDialogDaysField'),
              controller: _days,
              enabled: !_busy,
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
              enabled: !_busy,
              maxLines: 2,
              maxLength: maxInfertileStartNoteLength,
              onChanged: (_) => setState(() {}),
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
      actions: _actions(context, l10n, canWrite: true),
    );
  }
}
