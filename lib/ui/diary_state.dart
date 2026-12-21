import 'package:material_ui/material_ui.dart';

import '../domain/cervix.dart';
import '../domain/custom_categories.dart';
import '../domain/date_only.dart';
import '../domain/models.dart';
import '../domain/mucus.dart';

/// Mutable state owned by the diary screen widget.
final class DiaryState {
  Bleeding _bleeding = Bleeding.none;
  int _tempDisturbances = 0;
  bool _excludeTemperature = false;
  bool _cycleStartMarked = false;
  TimeOfDay? _measuredAt;
  MucusSign? _mucusSign;
  MucusQuality? _mucusQuality;

  /// The selected day's own temperature; a suggestion never lands here.
  double? _bbtC;

  /// The most recent earlier day's temperature, proposed while [_bbtC] is
  /// absent. Display only.
  double? _suggestion;

  CervixPosition? _cervixPosition;
  CervixOpening? _cervixOpening;
  bool _painBreast = false;
  bool _painMittelschmerz = false;
  int _sexTimings = 0;
  int _sexContraceptionTimings = 0;
  CervixFirmness? _cervixFirmness;

  /// The loaded day's custom marks, keyed by category label; the form's
  /// chips toggle them.
  Map<String, List<String>> _customMarks = const {};

  /// The set of normalized cycle starts whose day list is expanded; survives
  /// the list's data-driven rebuilds but not leaving the screen.
  final Set<DateTime> _expandedCycleStarts = <DateTime>{};

  Bleeding get bleeding => _bleeding;
  int get tempDisturbances => _tempDisturbances;
  bool get excludeTemperature => _excludeTemperature;
  bool get cycleStartMarked => _cycleStartMarked;
  TimeOfDay? get measuredAt => _measuredAt;
  MucusSign? get mucusSign => _mucusSign;
  MucusQuality? get mucusQuality => _mucusQuality;
  double? get bbtC => _bbtC;
  double? get suggestion => _suggestion;
  CervixPosition? get cervixPosition => _cervixPosition;
  CervixOpening? get cervixOpening => _cervixOpening;
  bool get painBreast => _painBreast;
  bool get painMittelschmerz => _painMittelschmerz;
  int get sexTimings => _sexTimings;
  int get sexContraceptionTimings => _sexContraceptionTimings;
  CervixFirmness? get cervixFirmness => _cervixFirmness;
  Map<String, List<String>> get customMarks => _customMarks;

  void hydrate({
    DailyEntry? entry,
    double? suggestion,
    required bool excludeMarked,
    required bool cycleStartMarked,
  }) {
    _bleeding = entry?.bleeding ?? Bleeding.none;
    _tempDisturbances = entry?.tempDisturbances ?? 0;
    _excludeTemperature = excludeMarked;
    _cycleStartMarked = cycleStartMarked;
    _measuredAt = timeForMinutes(entry?.measuredAtMinutes);
    // DailyEntry already enforces quality-only-with-S (constructor assert),
    // so the form state mirrors the loaded pair untouched.
    _mucusSign = entry?.mucusSign;
    _mucusQuality = entry?.mucusQuality;
    _cervixPosition = entry?.cervixPosition;
    _cervixOpening = entry?.cervixOpening;
    _cervixFirmness = entry?.cervixFirmness;
    _painBreast = entry?.painBreast ?? false;
    _painMittelschmerz = entry?.painMittelschmerz ?? false;
    _sexTimings = entry?.sexTimings ?? 0;
    // Hydrated even while the row is hidden: a save must write the stored
    // mask back unchanged.
    _sexContraceptionTimings = entry?.sexContraceptionTimings ?? 0;
    _customMarks = entry?.customMarks ?? const {};
    // The stored value passes through untouched: an off-grid reading
    // displays at its nearest wheel step but is only ever replaced by an
    // actual wheel commit.
    _bbtC = entry?.bbtC;
    _suggestion = suggestion;
  }

  /// A wheel commit is an entry event, so on today without a recorded time
  /// it stamps the current time; hydration never routes through here. Only
  /// on-grid wheel values arrive, so the value needs no range check.
  void commitBbt(
    double value, {
    required DateTime now,
    required DateTime selected,
  }) {
    _bbtC = value;
    if (_measuredAt != null || !DateOnly.sameDay(selected, now)) return;
    _measuredAt = TimeOfDay.fromDateTime(now);
  }

  /// The measured time is metadata of the temperature and goes with it.
  void clearBbt() {
    _bbtC = null;
    _measuredAt = null;
  }

  void setMeasuredTime(TimeOfDay? value) => _measuredAt = value;

  void selectBleeding(Bleeding bleeding, bool selected) {
    _bleeding = selected ? bleeding : Bleeding.none;
  }

  void toggleDisturbance(TempDisturbance disturbance, bool selected) {
    _tempDisturbances = selected
        ? _tempDisturbances | disturbance.bit
        : _tempDisturbances & ~disturbance.bit;
  }

  void setExcludeTemperature(bool value) => _excludeTemperature = value;

  void setCycleStartMarked(bool value) => _cycleStartMarked = value;

  void selectMucusSign(MucusSign sign, bool selected) {
    _mucusSign = selected ? sign : null;
    if (_mucusSign != MucusSign.s) _mucusQuality = null;
  }

  void clearMucus() {
    _mucusSign = null;
    _mucusQuality = null;
  }

  void selectMucusQuality(MucusQuality quality, bool selected) {
    _mucusQuality = selected ? quality : null;
  }

  void selectCervixPosition(CervixPosition position, bool selected) {
    _cervixPosition = selected ? position : null;
  }

  void clearCervixPosition() => _cervixPosition = null;

  void selectCervixOpening(CervixOpening opening, bool selected) {
    _cervixOpening = selected ? opening : null;
  }

  void clearCervixOpening() => _cervixOpening = null;

  void selectCervixFirmness(CervixFirmness firmness, bool selected) {
    _cervixFirmness = selected ? firmness : null;
  }

  void clearCervixFirmness() => _cervixFirmness = null;

  void toggleSexTiming(SexTiming timing, bool selected) {
    _sexTimings = selected
        ? _sexTimings | timing.bit
        : _sexTimings & ~timing.bit;
  }

  void toggleSexContraceptionTiming(SexTiming timing, bool selected) {
    _sexContraceptionTimings = selected
        ? _sexContraceptionTimings | timing.bit
        : _sexContraceptionTimings & ~timing.bit;
  }

  void setPainBreast(bool value) => _painBreast = value;

  void setPainMittelschmerz(bool value) => _painMittelschmerz = value;

  void toggleCustomEntry(String category, String entry, bool selected) {
    final items = [...?_customMarks[category]];
    if (selected) {
      items.add(entry);
    } else {
      items.remove(entry);
    }
    _customMarks = {..._customMarks, category: items};
  }

  void toggleCustomCategory(String category, bool selected) {
    // An if/else, not a ternary: a cascade in the else branch would bind
    // to the whole conditional expression and strip the just-set key.
    if (selected) {
      _customMarks = {..._customMarks, category: const []};
    } else {
      _customMarks = Map.of(_customMarks)..remove(category);
    }
  }

  /// Projects the form's working state onto the stored day for [date].
  DailyEntry toEntry({
    required DateTime date,
    required List<CustomCategory> categories,
    required String notes,
  }) {
    // The constructor assert and the SQL CHECK both forbid a quality without
    // sign S, so the form pair is sanitized once more here.
    final (:sign, :quality) = sanitizeMucusPair(
      sign: _mucusSign,
      quality: _mucusQuality,
    );
    final trimmedNotes = notes.trim();
    return DailyEntry(
      date: date,
      bbtC: _bbtC,
      // The domain model drops a time that arrives without a temperature.
      measuredAtMinutes: _measuredAt == null
          ? null
          : minutesForTime(_measuredAt!),
      bleeding: _bleeding,
      tempDisturbances: _tempDisturbances,
      mucusSign: sign,
      mucusQuality: quality,
      cervixPosition: _cervixPosition,
      cervixOpening: _cervixOpening,
      cervixFirmness: _cervixFirmness,
      painBreast: _painBreast,
      painMittelschmerz: _painMittelschmerz,
      // 0..7 by construction (each chip toggles one bit); the constructor
      // assert is the single guard.
      sexTimings: _sexTimings,
      sexContraceptionTimings: _sexContraceptionTimings,
      customMarks: _mergedCustomMarks(categories),
      notes: trimmedNotes.isEmpty ? null : trimmedNotes,
    );
  }

  /// Saves only what the rendered chips control: a visible category keeps its
  /// ticked items (an entry-less one its bare key), while an invisible or
  /// unknown category keeps its stored items verbatim — rewriting those would
  /// destroy history.
  Map<String, List<String>> _mergedCustomMarks(
    List<CustomCategory> categories,
  ) {
    final merged = <String, List<String>>{};
    for (final category in categories) {
      final stored = _customMarks[category.name];
      if (stored == null) continue;
      if (!category.visible) {
        merged[category.name] = stored;
      } else if (category.items.isEmpty) {
        merged[category.name] = const [];
      } else {
        final ticked = [
          for (final item in category.items)
            if (stored.contains(item)) item,
        ];
        if (ticked.isNotEmpty) merged[category.name] = ticked;
      }
    }
    for (final entry in _customMarks.entries) {
      if (!categories.any((category) => category.name == entry.key)) {
        merged[entry.key] = entry.value;
      }
    }
    return merged;
  }

  bool isExpanded(DateTime cycleStart) =>
      _expandedCycleStarts.contains(DateOnly.normalize(cycleStart));

  void setExpanded(DateTime cycleStart, bool expanded) {
    final start = DateOnly.normalize(cycleStart);
    if (expanded) {
      _expandedCycleStarts.add(start);
    } else {
      _expandedCycleStarts.remove(start);
    }
  }

  /// Minutes-since-midnight ↔ [TimeOfDay] helper
  /// ([DailyEntry.measuredAtMinutes] vocabulary).
  static TimeOfDay? timeForMinutes(int? minutes) => minutes == null
      ? null
      : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

  static int minutesForTime(TimeOfDay t) => t.hour * 60 + t.minute;
}
