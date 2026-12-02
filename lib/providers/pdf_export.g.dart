// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pdf_export.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The user's NAME for the PDF export header (settings card "PDF-Export");
/// null means "not given". The per-export "anonymize" toggle NEVER writes
/// through this provider — it only changes what the generated document
/// shows. Persisted exactly as [localeProvider] (registrar-table
/// entry in settings.dart).

@ProviderFor(PdfExportNameNotifier)
final pdfExportNameProvider = PdfExportNameNotifierProvider._();

/// The user's NAME for the PDF export header (settings card "PDF-Export");
/// null means "not given". The per-export "anonymize" toggle NEVER writes
/// through this provider — it only changes what the generated document
/// shows. Persisted exactly as [localeProvider] (registrar-table
/// entry in settings.dart).
final class PdfExportNameNotifierProvider
    extends $NotifierProvider<PdfExportNameNotifier, String?> {
  /// The user's NAME for the PDF export header (settings card "PDF-Export");
  /// null means "not given". The per-export "anonymize" toggle NEVER writes
  /// through this provider — it only changes what the generated document
  /// shows. Persisted exactly as [localeProvider] (registrar-table
  /// entry in settings.dart).
  PdfExportNameNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pdfExportNameProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pdfExportNameNotifierHash();

  @$internal
  @override
  PdfExportNameNotifier create() => PdfExportNameNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$pdfExportNameNotifierHash() =>
    r'8c34a329025580d8b6cb63df363f25a12a5b15f3';

/// The user's NAME for the PDF export header (settings card "PDF-Export");
/// null means "not given". The per-export "anonymize" toggle NEVER writes
/// through this provider — it only changes what the generated document
/// shows. Persisted exactly as [localeProvider] (registrar-table
/// entry in settings.dart).

abstract class _$PdfExportNameNotifier extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The user's BIRTH DATE for the PDF export header (date-only normalized);
/// null means "not given". Hidden by the per-export anonymize toggle like
/// [pdfExportNameProvider]. Persisted exactly as [localeProvider]
/// (registrar-table entry in settings.dart).

@ProviderFor(PdfExportBirthDateNotifier)
final pdfExportBirthDateProvider = PdfExportBirthDateNotifierProvider._();

/// The user's BIRTH DATE for the PDF export header (date-only normalized);
/// null means "not given". Hidden by the per-export anonymize toggle like
/// [pdfExportNameProvider]. Persisted exactly as [localeProvider]
/// (registrar-table entry in settings.dart).
final class PdfExportBirthDateNotifierProvider
    extends $NotifierProvider<PdfExportBirthDateNotifier, DateTime?> {
  /// The user's BIRTH DATE for the PDF export header (date-only normalized);
  /// null means "not given". Hidden by the per-export anonymize toggle like
  /// [pdfExportNameProvider]. Persisted exactly as [localeProvider]
  /// (registrar-table entry in settings.dart).
  PdfExportBirthDateNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pdfExportBirthDateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pdfExportBirthDateNotifierHash();

  @$internal
  @override
  PdfExportBirthDateNotifier create() => PdfExportBirthDateNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime?>(value),
    );
  }
}

String _$pdfExportBirthDateNotifierHash() =>
    r'f85f85aee304055e8c576b761792298e679f6d63';

/// The user's BIRTH DATE for the PDF export header (date-only normalized);
/// null means "not given". Hidden by the per-export anonymize toggle like
/// [pdfExportNameProvider]. Persisted exactly as [localeProvider]
/// (registrar-table entry in settings.dart).

abstract class _$PdfExportBirthDateNotifier extends $Notifier<DateTime?> {
  DateTime? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DateTime?, DateTime?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DateTime?, DateTime?>,
              DateTime?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(pdfDocumentBuilder)
final pdfDocumentBuilderProvider = PdfDocumentBuilderProvider._();

final class PdfDocumentBuilderProvider
    extends
        $FunctionalProvider<
          PdfExportDocumentBuilder,
          PdfExportDocumentBuilder,
          PdfExportDocumentBuilder
        >
    with $Provider<PdfExportDocumentBuilder> {
  PdfDocumentBuilderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pdfDocumentBuilderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pdfDocumentBuilderHash();

  @$internal
  @override
  $ProviderElement<PdfExportDocumentBuilder> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PdfExportDocumentBuilder create(Ref ref) {
    return pdfDocumentBuilder(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PdfExportDocumentBuilder value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PdfExportDocumentBuilder>(value),
    );
  }
}

String _$pdfDocumentBuilderHash() =>
    r'd66422a9b754b01bcdf8f75324cd551ac99349f5';
