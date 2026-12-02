/// The PDF export's settings and its injectable document builder.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/pdf_export_model.dart';
import '../pdf/cycle_pdf.dart';
import 'settable_setting.dart';

part 'pdf_export.g.dart';

/// The user's NAME for the PDF export header (settings card "PDF-Export");
/// null means "not given". The per-export "anonymize" toggle NEVER writes
/// through this provider — it only changes what the generated document
/// shows. Persisted exactly as [localeProvider] (registrar-table
/// entry in settings.dart).
@Riverpod(keepAlive: true)
class PdfExportNameNotifier extends _$PdfExportNameNotifier
    implements SettableSetting<String?> {
  @override
  String? build() => null;
  @override
  void set(String? value) => state = value;
}

/// The user's BIRTH DATE for the PDF export header (date-only normalized);
/// null means "not given". Hidden by the per-export anonymize toggle like
/// [pdfExportNameProvider]. Persisted exactly as [localeProvider]
/// (registrar-table entry in settings.dart).
@Riverpod(keepAlive: true)
class PdfExportBirthDateNotifier extends _$PdfExportBirthDateNotifier
    implements SettableSetting<DateTime?> {
  @override
  DateTime? build() => null;
  @override
  void set(DateTime? value) => state = value;
}

/// The PDF export's document factory: turns model + per-export options
/// (+ the bundled font's bytes) into the PDF byte stream. A Provider of a
/// function keeps the export card pure UI — the widget tests override
/// this to stub generation and capture the input (model / options),
/// exactly like the file transfer's pick/save seams for the platform
/// side.
typedef PdfExportDocumentBuilder =
    Future<List<int>> Function(
      PdfExportModel model,
      PdfExportOptions options,
      List<int> fontBytes,
    );

@Riverpod(keepAlive: true)
PdfExportDocumentBuilder pdfDocumentBuilder(Ref ref) {
  return (model, options, fontBytes) {
    return generatePdfBytes(
      model: model,
      fontBytes: fontBytes,
      options: options,
    );
  };
}
