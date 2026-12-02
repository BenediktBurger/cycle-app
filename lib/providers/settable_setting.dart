/// The external-write contract shared by the settings notifiers and their
/// registrar.
library;

/// One table entry of the hydration registrar: a persisted setting bound
/// to its in-memory [ProviderBase], its untouched sentinel and the typed
/// store write. The generic [PersistedSetting.bind] keeps the heterogeneous
/// value types out of the drivers — both iterate the registrar's plain
/// entries without knowing `T`.
///
/// The write contract every mutable settings notifier exposes — the
/// sanctioned external write (`ref.read(xProvider.notifier).set(v)`),
/// because riverpod annotates the Notifier `state` setter `@protected`.
/// Implemented by the persisted-settings notifiers; the registrar's
/// [PersistedSetting.bind] is generic over it.
mixin SettableSetting<T> {
  /// The sanctioned external write for the provider this notifier backs.
  void set(T value);
}
