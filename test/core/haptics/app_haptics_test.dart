import 'package:budgetwise/core/haptics/app_haptics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppHaptics', () {
    test('selection fires selectionClick when enabled', () async {
      final platform = FakeHapticsPlatform();
      final haptics = AppHaptics(platform: platform, isEnabled: () => true);
      await haptics.selection();
      expect(platform.calls, ['selectionClick']);
    });

    test('success fires mediumImpact when enabled', () async {
      final platform = FakeHapticsPlatform();
      final haptics = AppHaptics(platform: platform, isEnabled: () => true);
      await haptics.success();
      expect(platform.calls, ['mediumImpact']);
    });

    test('destructive fires heavyImpact when enabled', () async {
      final platform = FakeHapticsPlatform();
      final haptics = AppHaptics(platform: platform, isEnabled: () => true);
      await haptics.destructive();
      expect(platform.calls, ['heavyImpact']);
    });

    test('no platform calls while disabled', () async {
      final platform = FakeHapticsPlatform();
      final haptics = AppHaptics(platform: platform, isEnabled: () => false);
      await haptics.selection();
      await haptics.success();
      await haptics.destructive();
      expect(platform.calls, isEmpty);
    });

    test('the enabled flag is consulted on every call', () async {
      var enabled = true;
      final platform = FakeHapticsPlatform();
      final haptics = AppHaptics(platform: platform, isEnabled: () => enabled);
      await haptics.success();
      enabled = false;
      await haptics.success();
      expect(platform.calls, ['mediumImpact']);
    });
  });

  group('SystemHapticsPlatform', () {
    test('calls are best-effort and never throw in tests', () async {
      // Widget/unit tests have no platform channel for HapticFeedback;
      // the guard must swallow the MissingPluginException. The binding
      // is initialized first so the channel lookup itself can run, just
      // like inside testWidgets.
      TestWidgetsFlutterBinding.ensureInitialized();
      const platform = SystemHapticsPlatform();
      await platform.lightImpact();
      await platform.mediumImpact();
      await platform.heavyImpact();
      await platform.selectionClick();
    });
  });
}
