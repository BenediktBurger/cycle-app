/// The external-write contract shared by the persisted-settings notifiers and
/// the in-memory view-state notifiers.
library;

/// The write contract every mutable notifier exposes — the
/// sanctioned external write (`ref.read(xProvider.notifier).set(v)`),
/// because riverpod annotates the Notifier `state` setter `@protected`.
/// Implemented by the persisted-settings and view-state notifiers; the
/// registrar's `PersistedSetting.bind` (in settings.dart) is generic over it.
mixin SettableSetting<T> {
  /// The sanctioned external write for the provider this notifier backs.
  void set(T value);
}
