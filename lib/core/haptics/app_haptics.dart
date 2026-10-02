import 'package:flutter/services.dart';

/// Seam for haptic feedback.
///
/// Production code calls the semantic methods on [AppHaptics]; tests
/// inject [FakeHapticsPlatform] and assert on [FakeHapticsPlatform.calls].
abstract interface class HapticsPlatform {
  /// Light impact (selection and toggle taps).
  Future<void> lightImpact();

  /// Medium impact (completed saves).
  Future<void> mediumImpact();

  /// Heavy impact (destructive confirmations).
  Future<void> heavyImpact();

  /// Selection click (alternative light tap).
  Future<void> selectionClick();
}

/// [HapticsPlatform] backed by Flutter's built-in [HapticFeedback].
///
/// No new dependency: the platform-channel calls are enough for the
/// light/medium/heavy vocabulary this app needs. Every call is
/// best-effort — a missing platform channel (widget tests, desktop
/// builds) is swallowed so haptics can never break the app.
class SystemHapticsPlatform implements HapticsPlatform {
  /// Creates the system-backed platform.
  const new();

  Future<void> _guard(Future<void> Function() call) async {
    try {
      await call();
    } on Exception {
      // Best-effort: ignore MissingPluginException and friends.
    }
  }

  @override
  Future<void> lightImpact() => _guard(HapticFeedback.lightImpact);

  @override
  Future<void> mediumImpact() => _guard(HapticFeedback.mediumImpact);

  @override
  Future<void> heavyImpact() => _guard(HapticFeedback.heavyImpact);

  @override
  Future<void> selectionClick() => _guard(HapticFeedback.selectionClick);
}

/// In-memory [HapticsPlatform] that records every call, for tests.
class FakeHapticsPlatform implements HapticsPlatform {
  /// Recorded method names in call order.
  final List<String> calls = <String>[];

  @override
  Future<void> lightImpact() async {
    calls.add('lightImpact');
  }

  @override
  Future<void> mediumImpact() async {
    calls.add('mediumImpact');
  }

  @override
  Future<void> heavyImpact() async {
    calls.add('heavyImpact');
  }

  @override
  Future<void> selectionClick() async {
    calls.add('selectionClick');
  }
}

/// Centralized, mockable haptic feedback with a user kill switch.
///
/// UI code calls the semantic methods ([selection], [success],
/// [destructive]) instead of [HapticFeedback] directly; every call is a
/// no-op while the haptics setting is off. Obtain the shared instance
/// via `appHapticsProvider` and never cache the enabled flag — it is
/// consulted on every call so toggling the setting takes effect
/// immediately.
class AppHaptics {
  /// Creates the helper, consulting the enabled callback on every call.
  const new({required this._platform, required this._isEnabled});

  final HapticsPlatform _platform;
  final bool Function() _isEnabled;

  /// Light feedback for selection and toggle taps
  /// (bottom nav, chips, period picker).
  Future<void> selection() async {
    if (!_isEnabled()) return;
    await _platform.selectionClick();
  }

  /// Medium feedback when an action completes successfully
  /// (quick-add save, budget save, mark-paid).
  Future<void> success() async {
    if (!_isEnabled()) return;
    await _platform.mediumImpact();
  }

  /// Heavy feedback when a destructive action is confirmed (delete).
  Future<void> destructive() async {
    if (!_isEnabled()) return;
    await _platform.heavyImpact();
  }
}
