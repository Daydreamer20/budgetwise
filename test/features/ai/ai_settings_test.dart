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

    test('auto-categorization is enabled by default', () async {
      expect(await settings.isAutoCategorizationEnabled(), isTrue);
    });

    test('auto-categorization round-trips the flag', () async {
      await settings.setAutoCategorizationEnabled(enabled: false);
      expect(await settings.isAutoCategorizationEnabled(), isFalse);
      await settings.setAutoCategorizationEnabled(enabled: true);
      expect(await settings.isAutoCategorizationEnabled(), isTrue);
    });

    test('auto-categorization corrupt value falls back to enabled', () async {
      await db.settingsDao.setValue(
        AiSettingKeys.autoCategorizationEnabled,
        'not-json',
      );
      expect(await settings.isAutoCategorizationEnabled(), isTrue);
    });

    test(
      'auto-categorization watch emits the current value and updates',
      () async {
        final emissions = <bool>[];
        final sub = settings.watchAutoCategorizationEnabled().listen(
          emissions.add,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await settings.setAutoCategorizationEnabled(enabled: false);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await sub.cancel();
        expect(emissions, contains(true));
        expect(emissions.last, isFalse);
      },
    );

    test('NL quick-add is enabled by default', () async {
      expect(await settings.isNlQuickAddEnabled(), isTrue);
    });

    test('NL quick-add round-trips the flag', () async {
      await settings.setNlQuickAddEnabled(enabled: false);
      expect(await settings.isNlQuickAddEnabled(), isFalse);
      await settings.setNlQuickAddEnabled(enabled: true);
      expect(await settings.isNlQuickAddEnabled(), isTrue);
    });

    test('NL quick-add corrupt value falls back to enabled', () async {
      await db.settingsDao.setValue(
        AiSettingKeys.nlQuickAddEnabled,
        'not-json',
      );
      expect(await settings.isNlQuickAddEnabled(), isTrue);
    });

    test('NL quick-add watch emits the current value and updates', () async {
      final emissions = <bool>[];
      final sub = settings.watchNlQuickAddEnabled().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setNlQuickAddEnabled(enabled: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(true));
      expect(emissions.last, isFalse);
    });

    test('smart insights are enabled by default', () async {
      expect(await settings.isInsightsV2Enabled(), isTrue);
    });

    test('smart insights round-trip the flag', () async {
      await settings.setInsightsV2Enabled(enabled: false);
      expect(await settings.isInsightsV2Enabled(), isFalse);
      await settings.setInsightsV2Enabled(enabled: true);
      expect(await settings.isInsightsV2Enabled(), isTrue);
    });

    test('smart insights corrupt value falls back to enabled', () async {
      await db.settingsDao.setValue(
        AiSettingKeys.insightsV2Enabled,
        'not-json',
      );
      expect(await settings.isInsightsV2Enabled(), isTrue);
    });

    test('smart insights watch emits the current value and updates', () async {
      final emissions = <bool>[];
      final sub = settings.watchInsightsV2Enabled().listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setInsightsV2Enabled(enabled: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(true));
      expect(emissions.last, isFalse);
    });
  });
}
