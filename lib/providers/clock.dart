/// The injectable wall-clock seam read by the backup reminder, cycle
/// derivation and diary form.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'clock.g.dart';

/// The current wall-clock time, injectable: the Tagebuch entry form stamps
/// the time-of-measurement with this value when a valid temperature is
/// entered on a fresh today-day. Widget tests override it with a fixed
/// clock (`() => fixedNow`) so "the form shows the current time" is
/// deterministic (no race against the real minute boundary).
@Riverpod(keepAlive: true)
DateTime Function() now(Ref ref) => DateTime.now;
