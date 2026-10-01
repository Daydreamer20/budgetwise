import 'dart:convert';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  late AppDatabase db;
  late SetupSettings settings;

  setUp(() {
    db = openTestDatabase();
    settings = SetupSettings(db.settingsDao);
  });

  tearDown(() async {
    await db.close();
  });

  group('SetupSettings defaults', () {
    test('fresh database reports setup incomplete', () async {
      expect(await settings.isSetupComplete(), isFalse);
    });

    test('fresh database defaults currency to USD', () async {
      expect(await settings.defaultCurrency(), 'USD');
    });

    test('fresh database defaults month-start day to 1', () async {
      expect(await settings.monthStartDay(), 1);
    });
  });

  group('SetupSettings round-trip', () {
    test('setup-complete flag persists', () async {
      await settings.setSetupComplete();
      expect(await settings.isSetupComplete(), isTrue);
    });

    test('currency persists', () async {
      await settings.setDefaultCurrency('PHP');
      expect(await settings.defaultCurrency(), 'PHP');
    });

    test('month-start day persists', () async {
      await settings.setMonthStartDay(15);
      expect(await settings.monthStartDay(), 15);
    });

    test('month-start day accepts the full 1-31 range', () async {
      await settings.setMonthStartDay(31);
      expect(await settings.monthStartDay(), 31);
      await settings.setMonthStartDay(1);
      expect(await settings.monthStartDay(), 1);
    });
  });

  group('SetupSettings validation', () {
    test('unsupported currency code throws', () {
      expect(() => settings.setDefaultCurrency('XXX'), throwsArgumentError);
    });

    test('month-start day outside 1-31 throws', () {
      expect(() => settings.setMonthStartDay(0), throwsRangeError);
      expect(() => settings.setMonthStartDay(32), throwsRangeError);
    });

    test('corrupt currency value falls back to USD', () async {
      await db.settingsDao.setValue(
        SetupSettingKeys.defaultCurrency,
        'not-json',
      );
      expect(await settings.defaultCurrency(), 'USD');

      await db.settingsDao.setValue(
        SetupSettingKeys.defaultCurrency,
        jsonEncode('XXX'),
      );
      expect(await settings.defaultCurrency(), 'USD');
    });

    test('corrupt month-start day falls back to 1', () async {
      await db.settingsDao.setValue(
        SetupSettingKeys.monthStartDay,
        jsonEncode(99),
      );
      expect(await settings.monthStartDay(), 1);

      await db.settingsDao.setValue(SetupSettingKeys.monthStartDay, 'not-json');
      expect(await settings.monthStartDay(), 1);
    });

    test('corrupt setup-complete flag reads as false', () async {
      await db.settingsDao.setValue(
        SetupSettingKeys.setupCompleted,
        'not-json',
      );
      expect(await settings.isSetupComplete(), isFalse);
    });
  });

  group('SetupSettings streams', () {
    test('watchSetupComplete emits on change', () async {
      final emissions = <bool>[];
      final sub = settings.watchSetupComplete().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setSetupComplete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(false));
      expect(emissions.last, isTrue);
    });

    test('watchMonthStartDay emits the persisted day', () async {
      await settings.setMonthStartDay(15);
      final emissions = <int>[];
      final sub = settings.watchMonthStartDay().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(emissions.last, 15);
    });
  });
}
