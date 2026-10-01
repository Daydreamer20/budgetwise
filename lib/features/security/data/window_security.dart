import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Method channel driving the native app-switcher privacy.
///
/// The native side implements `setSecure` with a `{'secure': bool}`
/// argument map:
/// * Android (`MainActivity`): `WindowManager.LayoutParams.FLAG_SECURE` —
///   blanks the app-switcher thumbnail **and** blocks screenshots while
///   set (documented tradeoff: a lock user cannot screenshot the app).
/// * iOS (`AppDelegate`): a blur overlay is added over the window when the
///   app resigns active (before the system takes the app-switcher
///   snapshot) and removed when the app becomes active again; screenshots
///   are unaffected on iOS (no public API to block them).
///
/// The app sets the flag whenever the app lock is *enabled* (not only
/// while locked): with a grace-period auto-lock (1/5/15 min) the app can
/// be backgrounded while still unlocked, and the thumbnail is captured
/// at background time.
const String windowSecurityChannelName =
    'com.daydreamer20.budgetwise/window_security';

/// Native app-switcher privacy seam.
abstract class WindowSecurity {
  /// Enables or disables the app-switcher privacy.
  Future<void> setSecure({required bool secure});
}

/// [WindowSecurity] over the platform method channel.
class MethodChannelWindowSecurity implements WindowSecurity {
  /// Creates the channel client ([channel] is injectable for tests).
  new([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel(windowSecurityChannelName);

  final MethodChannel _channel;

  @override
  Future<void> setSecure({required bool secure}) async {
    try {
      await _channel.invokeMethod('setSecure', <String, bool>{
        'secure': secure,
      });
    } on MissingPluginException catch (e) {
      // No native side on this platform (widget tests, desktop builds):
      // app-switcher privacy is a no-op there.
      debugPrint('WindowSecurity: $e');
    }
  }
}

/// Controllable [WindowSecurity] for tests.
class FakeWindowSecurity implements WindowSecurity {
  /// The last value passed to [setSecure], or null when never called.
  bool? lastSetSecure;

  /// How many times [setSecure] was called.
  int calls = 0;

  @override
  Future<void> setSecure({required bool secure}) async {
    lastSetSecure = secure;
    calls++;
  }
}

/// The app's [WindowSecurity].
///
/// Override with [FakeWindowSecurity] in tests.
final Provider<WindowSecurity> windowSecurityProvider =
    Provider<WindowSecurity>((ref) => MethodChannelWindowSecurity());
