// Per-cycle infertile-start facts of the PDF export model: the parallel list
// resolves each exported cycle's governing effective-dated entry at its start.
import 'package:cycle_app/domain/infertile_start.dart';
import 'package:cycle_app/domain/marks.dart';
import 'package:cycle_app/domain/models.dart';
import 'package:cycle_app/domain/pdf_export_model.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _d(int month, int day) => DateTime.utc(2026, month, day);

InfertileStartEntry _entry(DateTime day, int days, {String? note}) =>
    InfertileStartEntry(effectiveFrom: day, days: days, note: note);

// Three mark-opened cycles starting Mar 1, Mar 29 and Apr 26.
List<DailyEntry> _entries() => [
  DailyEntry(date: _d(3, 1), bbtC: 36.4),
  DailyEntry(date: _d(3, 29), bbtC: 36.4),
  DailyEntry(date: _d(4, 26), bbtC: 36.4),
];

List<CycleMark> _marks() => [
  CycleMark(date: _d(3, 1), type: CycleMarkTypes.cycleStart),
  CycleMark(date: _d(3, 29), type: CycleMarkTypes.cycleStart),
  CycleMark(date: _d(4, 26), type: CycleMarkTypes.cycleStart),
];

PdfExportModel _model({
  List<InfertileStartEntry> infertileStarts = const [],
  DateTime? exportStartsUpTo,
  Set<DateTime>? selectedStartDates,
}) => buildPdfExportModel(
  entries: _entries(),
  marks: _marks(),
  infertileStartEntries: infertileStarts,
  exportStartsUpTo: exportStartsUpTo,
  selectedStartDates: selectedStartDates,
);

void main() {
  group('PdfExportModel.infertileStarts', () {
    test('is parallel to the exported cycles and carries null without '
        'entries', () {
      final model = _model();
      expect(model.infertileStarts, hasLength(model.cycles.length));
      expect(model.infertileStarts, everyElement(isNull));
    });

    test('resolves each cycle at its start date; a mid-cycle entry governs '
        'the next cycle', () {
      final model = _model(
        infertileStarts: [_entry(DateTime(2026, 3, 10), 8, note: 'mid')],
      );
      expect(model.infertileStarts, [
        null,
        (days: 8, note: 'mid'),
        (days: 8, note: 'mid'),
      ]);
    });

    test('zero days and a note stay distinct from no entry', () {
      final model = _model(
        infertileStarts: [
          _entry(DateTime(2026, 3, 1), 0),
          _entry(DateTime(2026, 3, 29), 6, note: 'Postpill'),
        ],
      );
      expect(model.infertileStarts, [
        (days: 0, note: null),
        (days: 6, note: 'Postpill'),
        (days: 6, note: 'Postpill'),
      ]);
    });

    test('later entries do not alter earlier cycles', () {
      final model = _model(
        infertileStarts: [
          _entry(DateTime(2026, 3, 1), 8, note: 'A'),
          _entry(DateTime(2026, 4, 20), 5, note: 'B'),
        ],
      );
      expect(model.infertileStarts, [
        (days: 8, note: 'A'),
        (days: 8, note: 'A'),
        (days: 5, note: 'B'),
      ]);
    });

    test('subset and time-filtered exports preserve per-cycle resolution', () {
      final starts = [
        _entry(DateTime(2026, 3, 1), 8),
        _entry(DateTime(2026, 3, 20), 4),
      ];
      final subset = _model(
        selectedStartDates: {_d(3, 1), _d(4, 26)},
        infertileStarts: starts,
      );
      expect(subset.cycles, hasLength(2));
      expect(subset.infertileStarts, [
        (days: 8, note: null),
        (days: 4, note: null),
      ]);

      final upTo = _model(exportStartsUpTo: _d(3, 29), infertileStarts: starts);
      expect(upTo.infertileStarts, [
        (days: 8, note: null),
        (days: 4, note: null),
      ]);
    });

    test('editing a past entry changes past cycle facts', () {
      final before = _model(
        infertileStarts: [_entry(DateTime(2026, 3, 1), 8, note: 'alt')],
      );
      final after = _model(
        infertileStarts: [_entry(DateTime(2026, 3, 1), 4, note: 'neu')],
      );
      expect(before.infertileStarts.first, (days: 8, note: 'alt'));
      expect(after.infertileStarts.first, (days: 4, note: 'neu'));
    });
  });
}
