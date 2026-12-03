// Characterization of the pure export-row and custom-mark decoders: the row
// gates, coercions and old-document translations the JSON import path applies
// to foreign documents. Pure Dart — no DB instances, runs on the host VM.
import 'package:cycle_app/domain/cervix.dart';
import 'package:cycle_app/domain/custom_marks.dart';
import 'package:cycle_app/domain/export_row.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/mucus.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> validRow(Map<String, Object?> fields) => <String, Object?>{
  'date': '2026-03-01',
  ...fields,
};

void main() {
  group('tryDailyEntryFromExport: row gates', () {
    test('a missing or malformed day is not a row', () {
      for (final row in const <Map<String, Object?>>[
        {},
        {'date': 42},
        {'date': null},
        {'date': 'not-a-day'},
        {'date': '2026-3-1'},
        {'date': '2026-02-30'},
      ]) {
        expect(
          tryDailyEntryFromExport(row),
          isNull,
          reason: 'row $row has no usable calendar day',
        );
      }
    });

    test('an unknown or out-of-range bleeding value is not a row', () {
      for (final bleeding in const <Object?>[
        'heavy',
        'medium',
        '',
        6,
        -1,
        true,
        36.6,
      ]) {
        expect(
          tryDailyEntryFromExport({'date': '2026-03-01', 'bleeding': bleeding}),
          isNull,
          reason: 'bleeding $bleeding is not part of the vocabulary',
        );
      }
    });

    test('a date-only row is the fully neutral domain day', () {
      expect(
        tryDailyEntryFromExport(const {'date': '2026-03-01'}),
        equals(DailyEntry(date: DateTime.utc(2026, 3, 1))),
      );
    });

    test('a populated row maps every field', () {
      final entry = tryDailyEntryFromExport(const <String, Object?>{
        'date': '2026-03-04',
        'bbt_c': 36.65,
        'measured_at_minutes': 405,
        'bleeding': 4,
        'temp_disturbances': 15,
        'mucus_sign': 's',
        'mucus_quality': 'ew',
        'cervix_position': 'low',
        'cervix_opening': 'open',
        'cervix_firmness': 'soft',
        'pain_breast': true,
        'pain_mittelschmerz': true,
        'sex_timings': 5,
        'custom_marks': {
          'Sport': ['Joggen'],
        },
        'notes': 'Notiz',
      });

      expect(entry, isNotNull);
      expect(entry!.date, DateTime.utc(2026, 3, 4));
      expect(entry.bbtC, 36.65);
      expect(entry.measuredAtMinutes, 405);
      expect(entry.bleeding, Bleeding.heavy);
      expect(entry.tempDisturbances, 15);
      expect(entry.mucusSign, MucusSign.s);
      expect(entry.mucusQuality, MucusQuality.ew);
      expect(entry.cervixPosition, CervixPosition.low);
      expect(entry.cervixOpening, CervixOpening.open);
      expect(entry.cervixFirmness, CervixFirmness.soft);
      expect(entry.painBreast, isTrue);
      expect(entry.painMittelschmerz, isTrue);
      expect(entry.sexTimings, 5);
      expect(entry.customMarks, {
        'Sport': ['Joggen'],
      });
      expect(entry.notes, 'Notiz');
    });
  });

  group('tryDailyEntryFromExport: coercible fields', () {
    test('a non-numeric temperature is nulled, never row-killing', () {
      expect(
        tryDailyEntryFromExport(validRow({'bbt_c': '36.6'}))!.bbtC,
        isNull,
      );
      expect(tryDailyEntryFromExport(validRow({'bbt_c': true}))!.bbtC, isNull);
      expect(tryDailyEntryFromExport(validRow({'bbt_c': 36.6}))!.bbtC, 36.6);
    });

    test('a measurement time needs its temperature and the valid range', () {
      expect(
        tryDailyEntryFromExport(
          validRow({'bbt_c': 36.5, 'measured_at_minutes': 405}),
        )!.measuredAtMinutes,
        405,
      );
      expect(
        tryDailyEntryFromExport(
          validRow({'measured_at_minutes': 405}),
        )!.measuredAtMinutes,
        isNull,
        reason: 'a time without a temperature has no measurement to belong to',
      );
      for (final bad in const <Object?>[9999, -1, 36.5, true, '06:45']) {
        expect(
          tryDailyEntryFromExport(
            validRow({'bbt_c': 36.5, 'measured_at_minutes': bad}),
          )!.measuredAtMinutes,
          isNull,
          reason: 'time $bad is outside the accepted vocabulary',
        );
      }
      expect(
        tryDailyEntryFromExport(
          validRow({'bbt_c': 36.5, 'measured_at_minutes': '405'}),
        )!.measuredAtMinutes,
        405,
      );
    });

    test('unknown mucus tokens are nulled, the row stays valid', () {
      final entry = tryDailyEntryFromExport(
        validRow({'mucus_sign': 'zzz', 'mucus_quality': 'qqq'}),
      );
      expect(entry, isNotNull);
      expect(entry!.mucusSign, isNull);
      expect(entry.mucusQuality, isNull);

      final qualityWithoutS = tryDailyEntryFromExport(
        validRow({'mucus_sign': 'f', 'mucus_quality': 'w'}),
      );
      expect(qualityWithoutS!.mucusSign, MucusSign.f);
      expect(
        qualityWithoutS.mucusQuality,
        isNull,
        reason: 'only the S sign may carry a quality',
      );

      final sWithQuality = tryDailyEntryFromExport(
        validRow({'mucus_sign': 's', 'mucus_quality': 'ew'}),
      );
      expect(sWithQuality!.mucusQuality, MucusQuality.ew);
    });

    test('unknown cervix tokens are nulled, the row stays valid', () {
      final entry = tryDailyEntryFromExport(
        validRow({
          'cervix_position': 'zzz',
          'cervix_opening': 'zzz',
          'cervix_firmness': 'zzz',
        }),
      );
      expect(entry, isNotNull);
      expect(entry!.cervixPosition, isNull);
      expect(entry.cervixOpening, isNull);
      expect(entry.cervixFirmness, isNull);
    });

    test('out-of-range masks collapse to zero, the row stays valid', () {
      for (final bad in const <Object?>[8, -1, 999, '3', null]) {
        final entry = tryDailyEntryFromExport(validRow({'sex_timings': bad}));
        expect(entry, isNotNull, reason: 'sex_timings $bad is coercible');
        expect(entry!.sexTimings, 0);
      }
      for (final bad in const <Object?>[16, -1, '3', null, true]) {
        final entry = tryDailyEntryFromExport(
          validRow({'temp_disturbances': bad}),
        );
        expect(entry, isNotNull, reason: 'temp_disturbances $bad is coercible');
        expect(entry!.tempDisturbances, 0);
      }
    });

    test('the legacy generic pain flag is dropped without killing the row', () {
      final entry = tryDailyEntryFromExport(validRow({'pain': true}));
      expect(entry, isNotNull);
      expect(entry!.painBreast, isFalse);
      expect(entry.painMittelschmerz, isFalse);
    });

    test('a non-string note is dropped without killing the row', () {
      final entry = tryDailyEntryFromExport(validRow({'notes': 42}));
      expect(entry, isNotNull);
      expect(entry!.notes, isNull);
    });

    test('malformed custom marks collapse to empty, the row stays valid', () {
      final entry = tryDailyEntryFromExport(
        validRow({
          'custom_marks': {
            'Sport': [1],
          },
        }),
      );
      expect(entry, isNotNull);
      expect(entry!.customMarks, isEmpty);
    });
  });

  group('tryDailyEntryFromExport: old-document exclude translation', () {
    test('illness and alcohol contribute their mask bits', () {
      expect(
        tryDailyEntryFromExport(
          validRow({'exclude_illness': true}),
        )!.tempDisturbances,
        TempDisturbance.kr.bit,
      );
      expect(
        tryDailyEntryFromExport(
          validRow({'exclude_alcohol': true}),
        )!.tempDisturbances,
        TempDisturbance.alk.bit,
      );
      expect(
        tryDailyEntryFromExport(
          validRow({'exclude_illness': true, 'exclude_alcohol': true}),
        )!.tempDisturbances,
        TempDisturbance.kr.bit | TempDisturbance.alk.bit,
      );
    });

    test('the old flags OR onto a v5 temp_disturbances mask', () {
      expect(
        tryDailyEntryFromExport(
          validRow({'temp_disturbances': 1, 'exclude_alcohol': true}),
        )!.tempDisturbances,
        1 | TempDisturbance.alk.bit,
      );
    });

    test('travel and other leave no mask bit but keep the row valid', () {
      for (final key in const ['exclude_travel', 'exclude_other']) {
        final entry = tryDailyEntryFromExport(validRow({key: true}));
        expect(entry, isNotNull, reason: '$key must not be a row killer');
        expect(entry!.tempDisturbances, 0);
      }
    });

    test('only a literal true triggers the translation', () {
      expect(
        tryDailyEntryFromExport(
          validRow({'exclude_illness': 1}),
        )!.tempDisturbances,
        0,
      );
      expect(
        tryDailyEntryFromExport(
          validRow({'exclude_illness': 'true'}),
        )!.tempDisturbances,
        0,
      );
    });
  });

  group('customMarksFromDecoded: decoded JSON shapes', () {
    test('a label-keyed map of string lists decodes verbatim', () {
      expect(
        customMarksFromDecoded(const {
          'Sport': ['Joggen', 'Kraft'],
          'Medikamente': ['Ibuprofen'],
        }),
        {
          'Sport': ['Joggen', 'Kraft'],
          'Medikamente': ['Ibuprofen'],
        },
      );
    });

    test('an entry-less category survives as an empty list', () {
      expect(customMarksFromDecoded(const {'Sport': <Object?>[]}), {
        'Sport': <String>[],
      });
    });

    test('every malformed shape decodes to the empty map', () {
      for (final bad in const <Object?>[
        null,
        '{"Sport": ["Joggen"]}',
        42,
        <Object?>['Sport'],
        {'Sport': 'Joggen'},
        {
          'Sport': [1, 2],
        },
        {
          'Sport': [null],
        },
        {
          'Sport': ['Joggen'],
          'Störung': [true],
        },
        {
          42: ['Joggen'],
        },
      ]) {
        expect(
          customMarksFromDecoded(bad),
          isEmpty,
          reason: 'malformed value $bad renders nothing',
        );
      }
    });
  });

  group('tryParseCustomMarks: stored-column strings', () {
    test('null, empty and undecodable input decode to the empty map', () {
      for (final raw in const <String?>[
        null,
        '',
        'kein JSON',
        '[1, 2, 3]',
        '42',
        '"ein String"',
        '{"Sport": "Joggen"}',
        '{"Sport": [1, 2]}',
      ]) {
        expect(
          tryParseCustomMarks(raw),
          isEmpty,
          reason: "input '$raw' renders nothing",
        );
      }
    });

    test('the stored JSON object decodes verbatim', () {
      expect(tryParseCustomMarks('{"Sport":["Joggen","Kraft"]}'), {
        'Sport': ['Joggen', 'Kraft'],
      });
      expect(tryParseCustomMarks('{"Sport":[]}'), {'Sport': <String>[]});
    });
  });
}
