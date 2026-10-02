import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/ai/data/ai_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  group('AiSettings', () {
    late AppDatabase db;
    late AiSettings settings;

    setUp(() {
      db = openTestDatabase();
      settings = AiSettings(db.settingsDao);
    });

    tearDown(() async {
      await db.close();
    });

    test('receipt scan is enabled by default', () async {
      expect(await settings.isReceiptScanEnabled(), isTrue);
    });

    test('round-trips the flag', () async {
      await settings.setReceiptScanEnabled(enabled: false);
      expect(await settings.isReceiptScanEnabled(), isFalse);
      await settings.setReceiptScanEnabled(enabled: true);
      expect(await settings.isReceiptScanEnabled(), isTrue);
    });

    test('corrupt value falls back to enabled', () async {
      await db.settingsDao.setValue(
        AiSettingKeys.receiptScanEnabled,
        'not-json',
      );
      expect(await settings.isReceiptScanEnabled(), isTrue);
    });

    test('watch emits the current value and updates', () async {
      final emissions = <bool>[];
      final sub = settings.watchReceiptScanEnabled().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setReceiptScanEnabled(enabled: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(true));
      expect(emissions.last, isFalse);
    });
  });
}
