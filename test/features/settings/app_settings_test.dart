import 'dart:convert';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/core/theme/app_theme.dart';
import 'package:budgetwise/features/settings/data/app_settings.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  late AppDatabase db;
  late AppSettings settings;

  setUp(() {
    db = openTestDatabase();
    settings = AppSettings(db.settingsDao);
  });

  tearDown(() async {
    await db.close();
  });

  group('AppSettings defaults', () {
    test('fresh database defaults to system theme mode', () async {
      expect(await settings.themeMode(), ThemeMode.system);
    });

    test('fresh database defaults dynamic color to on', () async {
      expect(await settings.isDynamicColorEnabled(), isTrue);
    });

    test('fresh database defaults seed color to kSeedColor', () async {
      expect(await settings.seedColor(), kSeedColor);
    });

    test('fresh database defaults profile name to empty', () async {
      expect(await settings.profileName(), '');
    });

    test('fresh database defaults locale override to null', () async {
      expect(await settings.localeOverride(), isNull);
    });

    test('fresh database defaults number format to followLocale', () async {
      expect(
        await settings.numberFormatOption(),
        NumberFormatOption.followLocale,
      );
    });

    test('fresh database defaults color-blind-safe charts to off', () async {
      expect(await settings.isColorBlindSafeCharts(), isFalse);
    });

    test('fresh database defaults haptics to on', () async {
      expect(await settings.isHapticsEnabled(), isTrue);
    });
  });

  group('AppSettings round-trip', () {
    test('theme mode persists', () async {
      await settings.setThemeMode(ThemeMode.dark);
      expect(await settings.themeMode(), ThemeMode.dark);
      await settings.setThemeMode(ThemeMode.light);
      expect(await settings.themeMode(), ThemeMode.light);
    });

    test('dynamic color toggle persists', () async {
      await settings.setDynamicColorEnabled(enabled: false);
      expect(await settings.isDynamicColorEnabled(), isFalse);
      await settings.setDynamicColorEnabled(enabled: true);
      expect(await settings.isDynamicColorEnabled(), isTrue);
    });

    test('seed color persists', () async {
      const color = Color(0xFF1565C0);
      await settings.setSeedColor(color);
      expect(await settings.seedColor(), color);
    });

    test('profile name persists trimmed', () async {
      await settings.setProfileName('  Hekki  ');
      expect(await settings.profileName(), 'Hekki');
    });

    test('locale override persists and clears', () async {
      await settings.setLocaleOverride('en');
      expect(await settings.localeOverride(), 'en');
      await settings.setLocaleOverride(null);
      expect(await settings.localeOverride(), isNull);
    });

    test('number format option persists', () async {
      await settings.setNumberFormatOption(NumberFormatOption.europeanStyle);
      expect(
        await settings.numberFormatOption(),
        NumberFormatOption.europeanStyle,
      );
    });

    test('color-blind-safe charts toggle persists', () async {
      await settings.setColorBlindSafeCharts(enabled: true);
      expect(await settings.isColorBlindSafeCharts(), isTrue);
      await settings.setColorBlindSafeCharts(enabled: false);
      expect(await settings.isColorBlindSafeCharts(), isFalse);
    });

    test('haptics toggle persists', () async {
      await settings.setHapticsEnabled(enabled: false);
      expect(await settings.isHapticsEnabled(), isFalse);
      await settings.setHapticsEnabled(enabled: true);
      expect(await settings.isHapticsEnabled(), isTrue);
    });
  });

  group('AppSettings corrupt-value fallbacks', () {
    Future<void> writeRaw(String key, String raw) {
      return db.settingsDao.setValue(key, raw);
    }

    test('invalid theme mode falls back to system', () async {
      await writeRaw(AppSettingKeys.themeMode, jsonEncode('neon'));
      expect(await settings.themeMode(), ThemeMode.system);
      await writeRaw(AppSettingKeys.themeMode, 'not json');
      expect(await settings.themeMode(), ThemeMode.system);
    });

    test('non-bool dynamic color falls back to true', () async {
      await writeRaw(AppSettingKeys.dynamicColorEnabled, jsonEncode('yes'));
      expect(await settings.isDynamicColorEnabled(), isTrue);
    });

    test('non-bool color-blind-safe charts falls back to false', () async {
      await writeRaw(AppSettingKeys.colorBlindSafeCharts, jsonEncode('yes'));
      expect(await settings.isColorBlindSafeCharts(), isFalse);
      await writeRaw(AppSettingKeys.colorBlindSafeCharts, 'not json');
      expect(await settings.isColorBlindSafeCharts(), isFalse);
    });

    test('non-bool haptics falls back to true', () async {
      await writeRaw(AppSettingKeys.hapticsEnabled, jsonEncode('yes'));
      expect(await settings.isHapticsEnabled(), isTrue);
      await writeRaw(AppSettingKeys.hapticsEnabled, 'not json');
      expect(await settings.isHapticsEnabled(), isTrue);
    });

    test('non-int seed color falls back to kSeedColor', () async {
      await writeRaw(AppSettingKeys.seedColor, jsonEncode('blue'));
      expect(await settings.seedColor(), kSeedColor);
    });

    test('non-string profile name falls back to empty', () async {
      await writeRaw(AppSettingKeys.profileName, jsonEncode(42));
      expect(await settings.profileName(), '');
    });

    test('empty locale override falls back to null', () async {
      await writeRaw(AppSettingKeys.localeOverride, jsonEncode(''));
      expect(await settings.localeOverride(), isNull);
    });

    test('invalid number format falls back to followLocale', () async {
      await writeRaw(AppSettingKeys.numberFormat, jsonEncode('swiss'));
      expect(
        await settings.numberFormatOption(),
        NumberFormatOption.followLocale,
      );
    });
  });

  group('resolveLocaleOverride', () {
    test('resolves a supported tag', () {
      expect(resolveLocaleOverride('en'), const Locale('en'));
    });

    test('null and empty tags resolve to null (follow system)', () {
      expect(resolveLocaleOverride(null), isNull);
      expect(resolveLocaleOverride(''), isNull);
    });

    test('unsupported tags resolve to null', () {
      expect(resolveLocaleOverride('de'), isNull);
      expect(resolveLocaleOverride('en-US'), isNull);
    });
  });

  group('AppSettings streams', () {
    test('watchThemeMode emits the update', () async {
      final emissions = <ThemeMode>[];
      final sub = settings.watchThemeMode().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setThemeMode(ThemeMode.dark);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(ThemeMode.system));
      expect(emissions.last, ThemeMode.dark);
    });

    test('watchSeedColor emits the new color', () async {
      const color = Color(0xFFC62828);
      final emissions = <Color>[];
      final sub = settings.watchSeedColor().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setSeedColor(color);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(kSeedColor));
      expect(emissions.last, color);
    });

    test('watchProfileName emits the new name', () async {
      final emissions = <String>[];
      final sub = settings.watchProfileName().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setProfileName('Hekki');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(''));
      expect(emissions.last, 'Hekki');
    });

    test('watchColorBlindSafeCharts emits the update', () async {
      final emissions = <bool>[];
      final sub = settings.watchColorBlindSafeCharts().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setColorBlindSafeCharts(enabled: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(false));
      expect(emissions.last, isTrue);
    });

    test('watchHapticsEnabled emits the update', () async {
      final emissions = <bool>[];
      final sub = settings.watchHapticsEnabled().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setHapticsEnabled(enabled: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(true));
      expect(emissions.last, isFalse);
    });
  });
}
