// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'infertile_start.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Persists effective-dated infertile-start entries. A save that changes an
/// entry's effective date deletes the old day and upserts the target day
/// inside one database transaction, so a failed target write rolls the
/// deletion back.

@ProviderFor(infertileStartWriter)
final infertileStartWriterProvider = InfertileStartWriterProvider._();

/// Persists effective-dated infertile-start entries. A save that changes an
/// entry's effective date deletes the old day and upserts the target day
/// inside one database transaction, so a failed target write rolls the
/// deletion back.

final class InfertileStartWriterProvider
    extends
        $FunctionalProvider<
          InfertileStartWriter,
          InfertileStartWriter,
          InfertileStartWriter
        >
    with $Provider<InfertileStartWriter> {
  /// Persists effective-dated infertile-start entries. A save that changes an
  /// entry's effective date deletes the old day and upserts the target day
  /// inside one database transaction, so a failed target write rolls the
  /// deletion back.
  InfertileStartWriterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'infertileStartWriterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$infertileStartWriterHash();

  @$internal
  @override
  $ProviderElement<InfertileStartWriter> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  InfertileStartWriter create(Ref ref) {
    return infertileStartWriter(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(InfertileStartWriter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<InfertileStartWriter>(value),
    );
  }
}

String _$infertileStartWriterHash() =>
    r'050eeb9703bd3aecb46d97d953dd48d698444128';
