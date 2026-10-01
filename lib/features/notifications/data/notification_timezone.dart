import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

/// Initializes the tz database and pins [tz.local] to the device's IANA
/// timezone.
///
/// Safe to call more than once per process: the work runs only on the
/// first call. When the device timezone cannot be determined, [tz.local]
/// keeps whatever it had (UTC on a fresh VM, or a zone pinned by the
/// caller — e.g. tests) — schedules still fire, but wall-clock times may
/// be off until the lookup succeeds. Never throws.
///
/// Both the notifications service (plugin init) and the notification
/// scheduler call this, so scheduled wall-clock times are correct no
/// matter which runs first.
Future<void> ensureLocalTimeZone() async {
  if (_initialized) {
    return;
  }
  _initialized = true;
  // `initializeTimeZones()` resets `tz.local` to UTC, so remember the
  // current zone (a test may have pinned one via `tz.setLocalLocation`)
  // and restore it when the device lookup fails below.
  tz.Location? previous;
  try {
    previous = tz.local;
  } on Object {
    // tz database not initialized yet: nothing to restore.
  }
  initializeTimeZones();
  try {
    final info = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(info.identifier));
  } on Object catch (e) {
    // Best-effort lookup: it can fail on emulators, in widget tests, or
    // when the platform channel is unavailable (MissingPluginException,
    // or StateError when no Flutter binding exists). Restore the previous
    // zone — or stay on UTC when there was none — rather than breaking
    // startup or scheduling. Logged, never fatal.
    final restore = previous;
    if (restore != null) {
      tz.setLocalLocation(restore);
    }
    debugPrint('notifications: using fallback tz location: $e');
  }
}

bool _initialized = false;
