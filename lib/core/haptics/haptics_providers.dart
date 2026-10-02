import 'package:budgetwise/core/haptics/app_haptics.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The shared haptic-feedback helper: system platform, gated by the
/// settings toggle (default on).
///
/// UI code calls `ref.read(appHapticsProvider)` at the interaction site
/// (`selection()` on taps, `success()` on completed saves, `destructive()`
/// on destructive confirmations) and never touches the platform haptics
/// API directly. Tests override this provider with an [AppHaptics] built on
/// [FakeHapticsPlatform].
final Provider<AppHaptics> appHapticsProvider = Provider<AppHaptics>((ref) {
  final enabled = ref.watch(hapticsEnabledProvider).value ?? true;
  return AppHaptics(
    platform: const SystemHapticsPlatform(),
    isEnabled: () => enabled,
  );
});
