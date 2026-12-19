// Contract tests for drip's rescued structured tokens as generated custom
// categories: definitions, per-day marks, native-field precedence, note
// lines, data accounting, fixture output and ADR-0013 collision behavior.

import 'dart:convert';
import 'dart:io' show File;

import 'package:cycle_app/domain/custom_categories.dart';
import 'package:cycle_app/domain/drip_import.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

final String _dripExportSampleCsv = File(
  'examples/drip-export-sample.csv',
).readAsStringSync();

const List<String> _moodItems = [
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

const List<String> _painItems = [
  'cramps',
  'headache',
  'backache',
  'nausea',
  'migraine',
  'other',
];

const List<String> _sexItems = [
  'solo',
  'partner',
  'condom',
  'pill',
  'iud',
  'patch',
  'ring',
  'implant',
  'diaphragm',
  'other',
];

const List<String> _fullHeader = [
  'date',
  'temperature.value',
  'temperature.exclude',
  'temperature.time',
  'temperature.note',
  'bleeding.value',
  'bleeding.exclude',
  'mucus.feeling',
  'mucus.texture',
  'mucus.value',
  'mucus.exclude',
  'cervix.opening',
  'cervix.firmness',
  'cervix.position',
  'cervix.exclude',
  'note.value',
  'desire.value',
  'sex.solo',
  'sex.partner',
  'sex.condom',
  'sex.pill',
  'sex.iud',
  'sex.patch',
  'sex.ring',
  'sex.implant',
  'sex.diaphragm',
  'sex.none',
  'sex.other',
  'sex.note',
  'pain.cramps',
  'pain.ovulationPain',
  'pain.headache',
  'pain.backache',
  'pain.nausea',
  'pain.tenderBreasts',
  'pain.migraine',
  'pain.other',
  'pain.note',
  'mood.happy',
  'mood.sad',
  'mood.stressed',
  'mood.balanced',
  'mood.fine',
  'mood.anxious',
  'mood.energetic',
  'mood.fatigue',
  'mood.angry',
  'mood.other',
  'mood.note',
];

String _csv(
  List<Map<String, String>> rows, {
  List<String> header = _fullHeader,
}) {
  String cell(String value) => value.contains(RegExp(r'[",\n]'))
      ? '"${value.replaceAll('"', '""')}"'
      : value;
  return [
    header.join(','),
    for (final row in rows)
      [for (final column in header) cell(row[column] ?? '')].join(','),
  ].join('\n');
}

DripCsvImport _import(
  List<Map<String, String>> rows, {
  List<String> header = _fullHeader,
}) => dripCsvToExportJson(_csv(rows, header: header));

Map<String, Object?> _doc(
  List<Map<String, String>> rows, {
  List<String> header = _fullHeader,
}) => jsonDecode(_import(rows, header: header).json) as Map<String, Object?>;

Map<String, Object?> _docFor(
  Map<String, String> row, {
  List<String> header = _fullHeader,
}) => _doc([row], header: header);

List<Map<String, Object?>> _entriesOf(Map<String, Object?> doc) =>
    (doc['entries']! as List).cast<Map<String, Object?>>();

Map<String, Object?> _entryFor(Map<String, Object?> doc, [String? date]) {
  final entries = _entriesOf(doc);
  return date == null
      ? entries.single
      : entries.singleWhere((entry) => entry['date'] == date);
}

List<Map<String, Object?>> _definitionsOf(Map<String, Object?> doc) =>
    (doc['customCategories']! as List).cast<Map<String, Object?>>();

Map<String, Object?> _definition(String name, List<String> items) => {
  'name': name,
  'visible': true,
  'items': items,
};

void main() {
  group('generated category definitions', () {
    test('emits observed families with full vocabulary, visible, in '
        'catalog order', () {
      final doc = _doc([
        {'date': '2026-01-01', 'mood.sad': 'true'},
        {'date': '2026-01-02', 'pain.cramps': 'true'},
        {'date': '2026-01-03', 'sex.solo': 'true'},
      ]);

      expect(_definitionsOf(doc), [
        _definition('Mood', _moodItems),
        _definition('Pain kinds', _painItems),
        _definition('Sex details', _sexItems),
      ]);
    });

    test('emits only the observed family for a single-family CSV', () {
      final mood = _docFor({'date': '2026-01-01', 'mood.happy': 'true'});
      expect(_definitionsOf(mood), [_definition('Mood', _moodItems)]);

      final pain = _docFor({'date': '2026-01-01', 'pain.headache': 'true'});
      expect(_definitionsOf(pain), [_definition('Pain kinds', _painItems)]);

      final sex = _docFor({'date': '2026-01-01', 'sex.condom': 'true'});
      expect(_definitionsOf(sex), [_definition('Sex details', _sexItems)]);
    });

    test('omits customCategories when no rescued mark was emitted', () {
      for (final row in [
        <String, String>{'date': '2026-01-01', 'bleeding.value': '2'},
        <String, String>{'date': '2026-01-01', 'pain.tenderBreasts': 'true'},
        <String, String>{'date': '2026-01-01', 'pain.ovulationPain': 'true'},
        <String, String>{'date': '2026-01-01', 'sex.partner': 'true'},
        <String, String>{
          'date': '2026-01-01',
          'bleeding.value': '1',
          'mood.sad': 'false',
          'pain.cramps': 'false',
          'sex.condom': 'false',
        },
      ]) {
        final doc = _docFor(row);
        expect(
          doc.containsKey('customCategories'),
          isFalse,
          reason: 'row $row emits no rescued mark',
        );
        for (final entry in _entriesOf(doc)) {
          expect(entry.containsKey('custom_marks'), isFalse);
        }
      }
    });

    test('day custom_marks keys and labels follow catalog order', () {
      final doc = _docFor({
        'date': '2026-01-01',
        'mood.sad': 'true',
        'mood.happy': 'true',
        'mood.fatigue': 'true',
        'pain.migraine': 'true',
        'pain.cramps': 'true',
        'pain.backache': 'true',
        'sex.condom': 'true',
        'sex.partner': 'true',
        'sex.solo': 'true',
        'sex.pill': 'true',
      });
      final marks = _entryFor(doc)['custom_marks'] as Map<String, Object?>;

      expect(marks.keys.toList(), ['Mood', 'Pain kinds', 'Sex details']);
      expect(marks, {
        'Mood': ['happy', 'sad', 'fatigue'],
        'Pain kinds': ['cramps', 'backache', 'migraine'],
        'Sex details': ['solo', 'partner', 'condom', 'pill'],
      });
    });

    test('catalog order ignores CSV column order', () {
      const header = [
        'date',
        'mood.other',
        'mood.happy',
        'pain.other',
        'pain.cramps',
        'sex.other',
        'sex.solo',
      ];
      final doc = _doc([
        {
          'date': '2026-01-01',
          'mood.other': 'true',
          'mood.happy': 'true',
          'pain.other': 'true',
          'pain.cramps': 'true',
          'sex.other': 'true',
          'sex.solo': 'true',
        },
      ], header: header);
      final marks = _entryFor(doc)['custom_marks'] as Map<String, Object?>;

      expect(marks.keys.toList(), ['Mood', 'Pain kinds', 'Sex details']);
      expect(marks, {
        'Mood': ['happy', 'other'],
        'Pain kinds': ['cramps', 'other'],
        'Sex details': ['solo', 'other'],
      });
      expect(_definitionsOf(doc).map((d) => d['name']).toList(), [
        'Mood',
        'Pain kinds',
        'Sex details',
      ]);
    });

    test('a discarded duplicate-date row without marks emits no category', () {
      final doc = _doc([
        {'date': '2026-01-01', 'bleeding.value': '2', 'note.value': 'first'},
        {'date': '2026-01-01', 'mood.sad': 'true'},
      ]);

      expect(doc.containsKey('customCategories'), isFalse);
      expect(_entriesOf(doc).first.containsKey('custom_marks'), isFalse);
    });

    test('a discarded duplicate-date row with marks adds none of its '
        'families', () {
      final doc = _doc([
        {'date': '2026-01-01', 'mood.sad': 'true'},
        {'date': '2026-01-01', 'pain.cramps': 'true'},
      ]);

      expect(_definitionsOf(doc), [_definition('Mood', _moodItems)]);
      expect(_entriesOf(doc).first['custom_marks'], {
        'Mood': ['sad'],
      });
    });

    test('distinct dates keep their marks while duplicate dates keep only the '
        'first row', () {
      final doc = _doc([
        {'date': '2026-01-01', 'mood.sad': 'true'},
        {'date': '2026-01-01', 'pain.cramps': 'true'},
        {'date': '2026-01-02', 'sex.solo': 'true'},
      ]);

      expect(_definitionsOf(doc), [
        _definition('Mood', _moodItems),
        _definition('Sex details', _sexItems),
      ]);
      expect(_entryFor(doc, '2026-01-02')['custom_marks'], {
        'Sex details': ['solo'],
      });
    });

    test('an empty duplicate-date row does not consume the date', () {
      final doc = _doc([
        {'date': '2026-01-01'},
        {'date': '2026-01-01', 'mood.sad': 'true'},
      ]);

      expect(_definitionsOf(doc), [_definition('Mood', _moodItems)]);
      expect(_entryFor(doc)['custom_marks'], {
        'Mood': ['sad'],
      });
    });
  });

  group('native fields and rescued sex/pain rules', () {
    test('native pain flags stay native and never enter Pain kinds', () {
      final doc = _docFor({
        'date': '2026-01-01',
        'pain.tenderBreasts': 'true',
        'pain.ovulationPain': 'true',
        'pain.cramps': 'true',
      });
      final entry = _entryFor(doc);

      expect(entry['pain_breast'], true);
      expect(entry['pain_mittelschmerz'], true);
      expect(entry['custom_marks'], {
        'Pain kinds': ['cramps'],
      });
      expect(_definitionsOf(doc), [_definition('Pain kinds', _painItems)]);
    });

    test(
      'native partner sex keeps sex_timings and never duplicates partner',
      () {
        for (final row in [
          <String, String>{'date': '2026-01-01', 'sex.partner': 'true'},
          <String, String>{
            'date': '2026-01-01',
            'sex.partner': 'true',
            'sex.none': 'true',
          },
        ]) {
          final doc = _docFor(row);
          final entry = _entryFor(doc);
          expect(
            entry['sex_timings'],
            SexTiming.midday.bit,
            reason: 'row $row is native partner sex',
          );
          expect(entry.containsKey('custom_marks'), isFalse);
          expect(entry['notes'], isNull);
          expect(doc.containsKey('customCategories'), isFalse);
        }
      },
    );

    test('solo, method-only and partner+method choices become Sex details', () {
      final soloDoc = _docFor({'date': '2026-01-01', 'sex.solo': 'true'});
      final solo = _entryFor(soloDoc);
      expect(solo['sex_timings'], 0);
      expect(solo['custom_marks'], {
        'Sex details': ['solo'],
      });
      expect(solo['notes'], isNull);

      final methodDoc = _docFor({'date': '2026-01-01', 'sex.condom': 'true'});
      final method = _entryFor(methodDoc);
      expect(method['sex_timings'], 0);
      expect(method['custom_marks'], {
        'Sex details': ['condom'],
      });
      expect(_definitionsOf(methodDoc), [
        _definition('Sex details', _sexItems),
      ]);

      final partnerWithMethodDoc = _docFor({
        'date': '2026-01-01',
        'sex.solo': 'true',
        'sex.partner': 'true',
        'sex.condom': 'true',
      });
      final partnerWithMethod = _entryFor(partnerWithMethodDoc);
      expect(partnerWithMethod['sex_timings'], 0);
      expect(partnerWithMethod['custom_marks'], {
        'Sex details': ['solo', 'partner', 'condom'],
      });
    });

    test('sex.none is ignored and never renders', () {
      final result = _import([
        {'date': '2026-01-01', 'sex.none': 'true'},
      ]);
      expect(result.stats.rowsImported, 0);
      expect(result.stats.rowsSkippedEmpty, 1);
      final emptyDoc = jsonDecode(result.json) as Map<String, Object?>;
      expect(_entriesOf(emptyDoc), isEmpty);
      expect(emptyDoc.containsKey('customCategories'), isFalse);

      final soloDoc = _docFor({
        'date': '2026-01-01',
        'sex.solo': 'true',
        'sex.none': 'true',
      });
      expect(_entryFor(soloDoc)['custom_marks'], {
        'Sex details': ['solo'],
      });
    });

    test('desire stays a [desire] note line and gets no category', () {
      final desireOnly = _docFor({'date': '2026-01-01', 'desire.value': '3'});
      expect(_entryFor(desireOnly)['notes'], '[desire] 3');
      expect(desireOnly.containsKey('customCategories'), isFalse);

      final withMood = _docFor({
        'date': '2026-01-01',
        'desire.value': '2',
        'mood.happy': 'true',
      });
      expect(_entryFor(withMood)['notes'], '[desire] 2');
      expect(_entryFor(withMood)['custom_marks'], {
        'Mood': ['happy'],
      });
      expect(_definitionsOf(withMood), [_definition('Mood', _moodItems)]);
    });

    test('free notes stay in [pain]/[sex]/[mood] lines without structured '
        'tokens', () {
      final withFlags = _docFor({
        'date': '2026-01-01',
        'pain.cramps': 'true',
        'pain.note': 'hurt',
        'sex.partner': 'true',
        'sex.condom': 'true',
        'sex.note': 'used condom',
        'mood.sad': 'true',
        'mood.note': 'rough',
      });
      final entry = _entryFor(withFlags);
      expect(entry['notes'], '[pain] hurt\n[sex] used condom\n[mood] rough');
      expect(entry['custom_marks'], {
        'Mood': ['sad'],
        'Pain kinds': ['cramps'],
        'Sex details': ['partner', 'condom'],
      });

      final noteOnly = _docFor({
        'date': '2026-01-01',
        'pain.note': 'hurt',
        'sex.note': 'with partner',
        'mood.note': 'rough',
      });
      expect(
        _entryFor(noteOnly)['notes'],
        '[pain] hurt\n[sex] with partner\n[mood] rough',
      );
      expect(noteOnly.containsKey('customCategories'), isFalse);
    });

    test('rescued marks count as data while lone false or sex.none skip', () {
      for (final row in [
        <String, String>{'date': '2026-01-01', 'mood.sad': 'true'},
        <String, String>{'date': '2026-01-01', 'pain.cramps': 'true'},
        <String, String>{'date': '2026-01-01', 'sex.solo': 'true'},
        <String, String>{'date': '2026-01-01', 'sex.condom': 'true'},
        <String, String>{
          'date': '2026-01-01',
          'sex.partner': 'true',
          'sex.condom': 'true',
        },
      ]) {
        final result = _import([row]);
        expect(result.stats.rowsImported, 1, reason: 'row $row has marks');
        expect(result.stats.rowsSkippedEmpty, 0);
        final doc = jsonDecode(result.json) as Map<String, Object?>;
        expect(
          (_entryFor(doc)['custom_marks'] as Map).isNotEmpty,
          isTrue,
          reason: 'row $row carries rescued marks',
        );
      }

      for (final row in [
        <String, String>{'date': '2026-01-01', 'mood.sad': 'false'},
        <String, String>{'date': '2026-01-01', 'pain.cramps': 'false'},
        <String, String>{'date': '2026-01-01', 'sex.partner': 'false'},
        <String, String>{'date': '2026-01-01', 'sex.condom': 'false'},
        <String, String>{'date': '2026-01-01', 'sex.none': 'true'},
      ]) {
        final result = _import([row]);
        expect(result.stats.rowsImported, 0, reason: 'row $row is no data');
        expect(result.stats.rowsSkippedEmpty, 1);
      }
    });

    test('note lines keep their deterministic order', () {
      final doc = _docFor({
        'date': '2026-01-01',
        'note.value': 'day note',
        'temperature.note': 'temp note',
        'bleeding.value': '2',
        'bleeding.exclude': 'true',
        'mucus.feeling': '2',
        'cervix.opening': '7',
        'desire.value': '1',
        'pain.cramps': 'true',
        'pain.note': 'pain note',
        'sex.solo': 'true',
        'sex.note': 'sex note',
        'mood.sad': 'true',
        'mood.note': 'mood note',
      });
      expect(
        _entryFor(doc)['notes'],
        [
          'day note',
          '[temp] temp note',
          '[bleedingExclude] exclude',
          '[mucus] feeling 2',
          '[cervix] opening 7 (unmapped)',
          '[desire] 1',
          '[pain] pain note',
          '[sex] sex note',
          '[mood] mood note',
        ].join('\n'),
      );
    });
  });

  group('ADR-0013 collision merge', () {
    test('keeps stored position and labels, applies imported visibility, '
        'appends new categories in catalog order', () {
      final result = _import([
        {'date': '2026-01-01', 'mood.sad': 'true'},
        {'date': '2026-01-02', 'pain.cramps': 'true'},
        {'date': '2026-01-03', 'sex.solo': 'true'},
      ]);
      final blob = parseExportJson(result.json);
      expect(blob.customCategories, hasLength(3));

      final stored = [
        const CustomCategory(name: 'Other', items: ['x']),
        const CustomCategory(
          name: 'Mood',
          visible: false,
          items: ['custom label', 'happy'],
        ),
      ];
      final summary = planMerge(
        blob,
        existingEntryKeys: const {},
        existingMarkKeys: const {},
        existingMethodKeys: const {},
        existingInfertileStartKeys: const {},
        existingCustomCategories: stored,
      );

      expect(summary.customCategories, [
        const CustomCategory(name: 'Other', items: ['x']),
        const CustomCategory(
          name: 'Mood',
          items: [
            'custom label',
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
          ],
        ),
        const CustomCategory(name: 'Pain kinds', items: _painItems),
        const CustomCategory(name: 'Sex details', items: _sexItems),
      ]);
      expect(summary.customCategoriesChanged, isTrue);
      expect(summary.customCategoriesAdded, 2);
      expect(summary.customCategoryVisibilityShown, ['Mood']);
      expect(summary.customCategoryVisibilityHidden, isEmpty);
      expect(summary.customCategoriesInvalid, 0);
      expect(summary.duplicateCustomCategoryRows, 0);

      final repeat = planMerge(
        blob,
        existingEntryKeys: const {},
        existingMarkKeys: const {},
        existingMethodKeys: const {},
        existingInfertileStartKeys: const {},
        existingCustomCategories: summary.customCategories,
      );
      expect(repeat.customCategories, summary.customCategories);
      expect(repeat.customCategoriesChanged, isFalse);
      expect(repeat.customCategoriesAdded, 0);
    });
  });

  group('specimen fixture', () {
    test('emits all three definitions and the rescued specimen marks', () {
      final doc =
          jsonDecode(dripCsvToExportJson(_dripExportSampleCsv).json)
              as Map<String, Object?>;

      expect(_definitionsOf(doc), [
        _definition('Mood', _moodItems),
        _definition('Pain kinds', _painItems),
        _definition('Sex details', _sexItems),
      ]);

      final definitionByName = {
        for (final definition in _definitionsOf(doc))
          definition['name']: definition['items'] as List,
      };
      for (final entry in _entriesOf(doc)) {
        final marks =
            entry['custom_marks'] as Map<String, Object?>? ?? const {};
        for (final MapEntry(key: category, value: labels) in marks.entries) {
          final items = definitionByName[category] as List;
          for (final label in labels as List) {
            expect(
              items,
              contains(label),
              reason: '$label must belong to $category',
            );
          }
        }
      }

      final mood = _entryFor(doc, '2026-07-05');
      expect(mood['custom_marks'], {
        'Mood': ['fine'],
      });
      expect(mood['notes'], '[temp] measured right after waking up');

      final cramps = _entryFor(doc, '2026-07-06');
      expect(cramps['custom_marks'], {
        'Pain kinds': ['cramps'],
      });
      expect(cramps['notes'], '[pain] had to lie down, took ibuprofen.');

      final condom = _entryFor(doc, '2026-07-17');
      expect(condom['custom_marks'], {
        'Sex details': ['partner', 'condom'],
      });
      expect(condom['notes'], '[desire] 2\n[sex] with condom, quite good');

      final moodPair = _entryFor(doc, '2026-07-20');
      expect(moodPair['custom_marks'], {
        'Mood': ['happy', 'energetic'],
      });
      expect(
        moodPair['notes'],
        'headache in the morning, still felt good afterwards.',
      );

      final stressed = _entryFor(doc, '2026-07-28');
      expect(stressed['custom_marks'], {
        'Mood': ['stressed'],
      });
      expect(stressed['notes'], '[mood] deadline stress');

      final headache = _entryFor(doc, '2026-08-03');
      expect(headache['custom_marks'], {
        'Pain kinds': ['headache'],
      });
      expect(headache['notes'], isNull);

      final nativePartner = _entryFor(doc, '2026-08-16');
      expect(nativePartner['sex_timings'], SexTiming.midday.bit);
      expect(nativePartner.containsKey('custom_marks'), isFalse);
      expect(nativePartner['notes'], isNull);

      final rescued = _entryFor(doc, '2026-08-20');
      expect(rescued['custom_marks'], {
        'Mood': ['happy', 'energetic'],
      });
      expect(rescued['notes'], '[desire] 3');

      final tenderBreasts = _entryFor(doc, '2026-08-25');
      expect(tenderBreasts['pain_breast'], true);
      expect(tenderBreasts.containsKey('custom_marks'), isFalse);
      expect(tenderBreasts['notes'], '[pain] tender in the evening');

      final anxious = _entryFor(doc, '2026-08-31');
      expect(anxious['custom_marks'], {
        'Mood': ['anxious'],
      });
      expect(anxious['notes'], '[mood] first day jitters');

      final solo = _entryFor(doc, '2026-09-12');
      expect(solo['custom_marks'], {
        'Sex details': ['solo'],
      });
      expect(solo['notes'], '[sex] morning');
    });
  });
}
