// Browser entrypoint: wires the static page to the pure domain converters and
// hands the bytes to a local download.

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:cycle_app/domain/converter/analysis_export.dart';
import 'package:cycle_app/domain/converter/onboarding.dart';
import 'package:cycle_app/domain/converter/schema_contract.dart';
import 'package:cycle_app/domain/converter/zip_writer.dart';
import 'package:cycle_app/domain/export_import.dart';
import 'package:web/web.dart' as web;

void main() {
  final maxSchemaHint = Uri.base.queryParameters['maxSchema'];
  _wireTabs();
  _OnboardingPanel(maxSchemaHint).wire();
  _OffboardingPanel().wire();
}

final class _Panel {
  _Panel(String idPrefix)
    : input = _typedElement<web.HTMLInputElement>('$idPrefix-file'),
      status = _element('$idPrefix-status'),
      error = _element('$idPrefix-error'),
      summary = _element('$idPrefix-summary'),
      summaryText = _element('$idPrefix-summary-text'),
      download = _typedElement<web.HTMLButtonElement>('$idPrefix-download');

  final web.HTMLInputElement input;
  final web.Element status;
  final web.Element error;
  final web.Element summary;
  final web.Element summaryText;
  final web.HTMLButtonElement download;

  void onFile(Future<void> Function() convert) {
    input.addEventListener(
      'change',
      ((web.Event _) => unawaited(convert())).toJS,
    );
  }

  void onDownload(void Function() action) {
    download.addEventListener('click', ((web.Event _) => action()).toJS);
  }

  void beginFile() {
    reset();
    status.textContent = 'Datei wird im Browser gelesen …';
  }

  void showSummary(String text, String doneStatus) {
    summaryText.textContent = text;
    summary.removeAttribute('hidden');
    status.textContent = doneStatus;
    download.disabled = false;
  }

  void showError(String message) {
    reset();
    error.textContent = message;
    error.removeAttribute('hidden');
  }

  void reset() {
    download.disabled = true;
    summary.setAttribute('hidden', '');
    summaryText.textContent = '';
    error.setAttribute('hidden', '');
    error.textContent = '';
    status.textContent = '';
  }
}

final class _OnboardingPanel {
  _OnboardingPanel(this.maxSchemaHint) : _panel = _Panel('onboarding');

  final String? maxSchemaHint;
  final _Panel _panel;
  String? _document;
  int _generation = 0;

  void wire() {
    _panel.onFile(_convert);
    _panel.onDownload(_downloadDocument);

    try {
      _panel.status.textContent =
          'Ausgabeschema: '
          '${resolveEmitSchemaVersion(maxSchemaHint)}.';
    } on SchemaFloorViolation catch (error) {
      _showError(_updateAppMessage(error));
    }
  }

  Future<void> _convert() async {
    final generation = ++_generation;
    _document = null;
    final file = _selectedFile(_panel.input);
    if (file == null) {
      _panel.reset();
      return;
    }

    _panel.beginFile();
    try {
      final raw = (await file.text().toDart).toDart;
      if (generation != _generation) return;
      final conversion = convertForeignExport(
        dripConverter,
        raw,
        maxSchemaHint: maxSchemaHint,
      );
      _document = conversion.document;
      _panel.showSummary(
        _onboardingSummaryText(conversion),
        'Fertig. Die Datei bleibt auf diesem Gerät; nichts wurde '
        'hochgeladen.',
      );
    } on SchemaFloorViolation catch (error) {
      if (generation != _generation) return;
      _showError(_updateAppMessage(error));
    } on FormatException catch (error) {
      if (generation != _generation) return;
      _showError(
        'Die Datei ist kein lesbarer Drip-CSV-Export. ${error.message}',
      );
    } catch (_) {
      if (generation != _generation) return;
      _showError(
        'Die Datei konnte nicht verarbeitet werden. Bitte prüfen Sie das '
        'Format und versuchen Sie es erneut.',
      );
    }
  }

  void _downloadDocument() {
    final document = _document;
    if (document == null) return;
    _downloadBytes(
      Uint8List.fromList(utf8.encode(document)),
      _downloadName('import', 'json'),
      'application/json',
    );
  }

  void _showError(String message) {
    _document = null;
    _panel.showError(message);
  }
}

final class _OffboardingPanel {
  _OffboardingPanel() : _panel = _Panel('offboarding');

  final _Panel _panel;
  Uint8List? _zip;
  int _generation = 0;

  void wire() {
    _panel.onFile(_convert);
    _panel.onDownload(_downloadZip);
  }

  Future<void> _convert() async {
    final generation = ++_generation;
    _zip = null;
    final file = _selectedFile(_panel.input);
    if (file == null) {
      _panel.reset();
      return;
    }

    _panel.beginFile();
    try {
      final raw = (await file.text().toDart).toDart;
      if (generation != _generation) return;
      final export = buildAnalysisExport(raw);
      _zip = buildAnalysisZip(export);
      _panel.showSummary(
        _analysisSummaryText(export.stats),
        'Fertig. Die ZIP-Datei bleibt auf diesem Gerät; nichts wurde '
        'hochgeladen.',
      );
    } on FormatException catch (error) {
      if (generation != _generation) return;
      _showError(_offboardingFormatMessage(error));
    } catch (_) {
      if (generation != _generation) return;
      _showError(
        'Die Datei konnte nicht verarbeitet werden. Bitte prüfen Sie, ob es '
        'sich um einen JSON-Export dieser App handelt.',
      );
    }
  }

  void _downloadZip() {
    final zip = _zip;
    if (zip == null) return;
    _downloadBytes(zip, _downloadName('analysis', 'zip'), 'application/zip');
  }

  void _showError(String message) {
    _zip = null;
    _panel.showError(message);
  }
}

String _onboardingSummaryText(OnboardingConversion conversion) {
  final lost = conversion.lostFields.map((field) => '- $field').join('\n');
  return [
    'Gelesene Zeilen: ${conversion.rowsTotal}',
    'Übernommene Tage: ${conversion.rowsImported}',
    'Leere Zeilen übersprungen: ${conversion.rowsSkippedEmpty}',
    'Ungültige Zeilen: ${conversion.rowsInvalid}',
    'Abgeleitete Markierungen: Zyklusstart '
        '${conversion.cycleStartMarks}, Temperatur-Ausschluss '
        '${conversion.ignoreTemperatureMarks}',
    '',
    'Nicht übertragbar:',
    lost,
  ].join('\n');
}

String _analysisSummaryText(AnalysisExportStats stats) => [
  'Einträge: ${stats.entries} (ungültig übersprungen: '
      '${stats.entriesInvalid}, doppelt: ${stats.entriesDuplicate})',
  'Markierungen: ${stats.marks} (ungültig übersprungen: '
      '${stats.marksInvalid}, doppelt: ${stats.marksDuplicate})',
  'Eigene Markierungen: ${stats.customMarkRows}',
  'Messmethoden: ${stats.methods} (ungültig übersprungen: '
      '${stats.methodsInvalid}, doppelt: ${stats.methodsDuplicate})',
  '',
  'Die ZIP-Datei enthält entries.csv, marks.csv, custom-marks.csv, '
      'methods.csv und README.md.',
].join('\n');

String _updateAppMessage(SchemaFloorViolation violation) =>
    'Ihre App kann App-Exporte nur bis Schema ${violation.maxSchema} lesen. '
    'Bitte aktualisieren Sie die App, um diese Datei zu importieren '
    '(mindestens Schema $converterSchemaFloor nötig).';

final RegExp _unsupportedSchemaVersion = RegExp(
  r'^unsupported schema_version: (\d+)$',
);

String _offboardingFormatMessage(FormatException error) {
  final version = int.tryParse(
    _unsupportedSchemaVersion.firstMatch(error.message)?.group(1) ?? '',
  );
  if (version != null && version > exportSchemaVersion) {
    return 'Diese Datei stammt aus einer neueren Version der App '
        '(Schema $version); diese Konverterseite ist noch nicht auf dem '
        'neuesten Stand. Bitte laden Sie diese Seite neu. / This file '
        'comes from a newer app version (schema $version); this converter '
        'page is not up to date yet. Please reload this page.';
  }
  return 'Die Datei ist kein lesbarer App-JSON-Export. ${error.message}';
}

void _wireTabs() {
  final onboardingTab = _typedElement<web.HTMLButtonElement>('tab-onboarding');
  final offboardingTab = _typedElement<web.HTMLButtonElement>(
    'tab-offboarding',
  );
  final onboardingPanel = _element('panel-onboarding');
  final offboardingPanel = _element('panel-offboarding');

  void select({required bool onboarding}) {
    _select(onboardingTab, onboarding);
    _select(offboardingTab, !onboarding);
    _setHidden(onboardingPanel, !onboarding);
    _setHidden(offboardingPanel, onboarding);
  }

  onboardingTab.addEventListener(
    'click',
    ((web.Event _) => select(onboarding: true)).toJS,
  );
  offboardingTab.addEventListener(
    'click',
    ((web.Event _) => select(onboarding: false)).toJS,
  );
}

void _select(web.HTMLButtonElement tab, bool selected) {
  tab.classList.toggle('is-active', selected);
  tab.setAttribute('aria-selected', selected ? 'true' : 'false');
}

void _setHidden(web.Element element, bool hidden) {
  if (hidden) {
    element.setAttribute('hidden', '');
  } else {
    element.removeAttribute('hidden');
  }
}

web.File? _selectedFile(web.HTMLInputElement input) {
  final files = input.files;
  if (files == null || files.length == 0) return null;
  return files.item(0);
}

void _downloadBytes(Uint8List bytes, String fileName, String mimeType) {
  final blob = web.Blob(
    <web.BlobPart>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  // Revoking synchronously can abort the download in some browsers.
  web.window.setTimeout((() => web.URL.revokeObjectURL(url)).toJS, null, 0);
}

String _downloadName(String direction, String extension) {
  final now = DateTime.now();
  final year = now.year.toString().padLeft(4, '0');
  final month = now.month.toString().padLeft(2, '0');
  final day = now.day.toString().padLeft(2, '0');
  return 'cycle-app-$direction-$year-$month-$day.$extension';
}

web.Element _element(String id) => _typedElement<web.Element>(id);

T _typedElement<T extends web.Element>(String id) {
  final element = web.document.getElementById(id);
  if (element == null) throw StateError('missing element #$id');
  return element as T;
}
