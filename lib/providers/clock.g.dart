// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clock.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The current wall-clock time, injectable: the Tagebuch entry form stamps
/// the time-of-measurement with this value when a valid temperature is
/// entered on a fresh today-day. Widget tests override it with a fixed
/// clock (`() => fixedNow`) so "the form shows the current time" is
/// deterministic (no race against the real minute boundary).

@ProviderFor(now)
final nowProvider = NowProvider._();

/// The current wall-clock time, injectable: the Tagebuch entry form stamps
/// the time-of-measurement with this value when a valid temperature is
/// entered on a fresh today-day. Widget tests override it with a fixed
/// clock (`() => fixedNow`) so "the form shows the current time" is
/// deterministic (no race against the real minute boundary).

final class NowProvider
    extends
        $FunctionalProvider<
          DateTime Function(),
          DateTime Function(),
          DateTime Function()
        >
    with $Provider<DateTime Function()> {
  /// The current wall-clock time, injectable: the Tagebuch entry form stamps
  /// the time-of-measurement with this value when a valid temperature is
  /// entered on a fresh today-day. Widget tests override it with a fixed
  /// clock (`() => fixedNow`) so "the form shows the current time" is
  /// deterministic (no race against the real minute boundary).
  NowProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nowProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nowHash();

  @$internal
  @override
  $ProviderElement<DateTime Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DateTime Function() create(Ref ref) {
    return now(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime Function()>(value),
    );
  }
}

String _$nowHash() => r'a18fd0a1c525818279254bbe775974fc6f13cf60';
