import 'dart:convert';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/security/data/privacy_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  late AppDatabase db;
  late PrivacySettings settings;

  setUp(() {
    db = openTestDatabase();
    settings = PrivacySettings(db.settingsDao);
  });

  tearDown(() async {
    await db.close();
  });

  group('PrivacySettings defaults', () {
    test('fresh database defaults privacy mode to off', () async {
      expect(await settings.isPrivacyMode(), isFalse);
    });
  });

  group('PrivacySettings round-trip', () {
    test('privacy-mode flag persists', () async {
      await settings.setPrivacyMode(enabled: true);
      expect(await settings.isPrivacyMode(), isTrue);

      await settings.setPrivacyMode(enabled: false);
      expect(await settings.isPrivacyMode(), isFalse);
    });
  });

  group('PrivacySettings validation', () {
    test('corrupt privacy-mode value falls back to off', () async {
      await db.settingsDao.setValue(PrivacySettingKeys.privacyMode, 'not-json');
      expect(await settings.isPrivacyMode(), isFalse);

      await db.settingsDao.setValue(
        PrivacySettingKeys.privacyMode,
        jsonEncode('yes'),
      );
      expect(await settings.isPrivacyMode(), isFalse);

      await db.settingsDao.setValue(
        PrivacySettingKeys.privacyMode,
        jsonEncode(1),
      );
      expect(await settings.isPrivacyMode(), isFalse);
    });
  });

  group('PrivacySettings streams', () {
    test('watchPrivacyMode emits false then the toggled value', () async {
      final emissions = <bool>[];
      final sub = settings.watchPrivacyMode().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setPrivacyMode(enabled: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();

      expect(emissions.first, isFalse);
      expect(emissions.last, isTrue);
    });
  });
}
