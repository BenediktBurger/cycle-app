// Generated custom-category vocabulary for drip's rescued structured tokens.
// Pure domain: no Flutter, db, ui or platform imports.

import 'custom_categories.dart';

/// One generated category definition and the entry labels it offers.
final class DripCustomCategorySpec {
  const DripCustomCategorySpec({required this.name, required this.items});

  final String name;
  final List<String> items;
}

const _moodCategory = 'Mood';
const _painCategory = 'Pain kinds';
const _sexCategory = 'Sex details';

const _moodItems = [
  'happy',
  'sad',
  'stressed',
  'balanced',
  'fine',
  'anxious',
  'energetic',
  'fatigue',
  'angry',
  'other',
];

const _painItems = [
  'cramps',
  'headache',
  'backache',
  'nausea',
  'migraine',
  'other',
];

const _sexMethodTokens = [
  'condom',
  'pill',
  'iud',
  'patch',
  'ring',
  'implant',
  'diaphragm',
  'other',
];

const _sexItems = ['solo', 'partner', ..._sexMethodTokens];

/// The generated category catalog in fixed order; definitions and per-day
/// marks always follow this order.
const List<DripCustomCategorySpec> dripCustomCategoryCatalog = [
  DripCustomCategorySpec(name: _moodCategory, items: _moodItems),
  DripCustomCategorySpec(name: _painCategory, items: _painItems),
  DripCustomCategorySpec(name: _sexCategory, items: _sexItems),
];

/// Whether any drip contraceptive-method flag is set (`sex.none` is not a
/// method).
bool dripSexHasContraception(bool Function(String column) isFlag) =>
    _sexMethodTokens.any((method) => isFlag('sex.$method'));

/// Assembles one day's custom marks from the boolean CSV cell reader
/// [isFlag], in catalog order. Keys exist only for families with at least one
/// emitted label; empty when the day has no rescued marks.
Map<String, List<String>> dripCustomMarksForDay(
  bool Function(String column) isFlag,
) {
  List<String> flagged(String prefix, List<String> items) => [
    for (final item in items)
      if (isFlag('$prefix$item')) item,
  ];

  final marks = <String, List<String>>{};
  final mood = flagged('mood.', _moodItems);
  if (mood.isNotEmpty) marks[_moodCategory] = mood;
  final pain = flagged('pain.', _painItems);
  if (pain.isNotEmpty) marks[_painCategory] = pain;

  final hasContraception = dripSexHasContraception(isFlag);
  final sex = [
    if (isFlag('sex.solo')) 'solo',
    if (isFlag('sex.partner') && hasContraception) 'partner',
    for (final method in _sexMethodTokens)
      if (isFlag('sex.$method')) method,
  ];
  if (sex.isNotEmpty) marks[_sexCategory] = sex;
  return marks;
}

/// The definition row maps (settings-store JSON shape) for the families
/// present in [daysMarks], in fixed catalog order. Empty when no day carries
/// rescued marks.
List<Map<String, Object?>> dripCustomCategoryDefinitions(
  Iterable<Map<String, List<String>>> daysMarks,
) {
  final observed = <String>{for (final marks in daysMarks) ...marks.keys};
  return [
    for (final spec in dripCustomCategoryCatalog)
      if (observed.contains(spec.name))
        CustomCategory(
          name: spec.name,
          visible: true,
          items: spec.items,
        ).toJson(),
  ];
}
