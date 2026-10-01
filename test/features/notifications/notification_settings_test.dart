import 'dart:convert';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  late AppDatabase db;
  late NotificationSettings settings;

  setUp(() {
    db = openTestDatabase();
    settings = NotificationSettings(db.settingsDao);
  });

  tearDown(() async {
    await db.close();
  });

  group('NotificationSettings defaults', () {
    test('master switch defaults to on', () async {
      expect(await settings.isEnabled(), isTrue);
    });

    test('per-type toggles default to on', () async {
      for (final channel in NotificationChannelId.values) {
        expect(
          await settings.isTypeEnabled(channel),
          isTrue,
          reason: 'channel $channel',
        );
      }
    });

    test('quiet hours default to off with a 22:00-07:00 window', () async {
      expect(await settings.isQuietHoursEnabled(), isFalse);
      expect(await settings.quietHoursStart(), equals(22 * 60));
      expect(await settings.quietHoursEnd(), equals(7 * 60));
    });

    test('digest time defaults to 08:00', () async {
      expect(await settings.digestTime(), equals(8 * 60));
    });
  });

  group('NotificationSettings round-trip', () {
    test('master switch persists', () async {
      await settings.setEnabled(enabled: false);
      expect(await settings.isEnabled(), isFalse);
      await settings.setEnabled(enabled: true);
      expect(await settings.isEnabled(), isTrue);
    });

    test('disabling the master switch disables every type', () async {
      await settings.setEnabled(enabled: false);
      for (final channel in NotificationChannelId.values) {
        expect(
          await settings.isTypeEnabled(channel),
          isFalse,
          reason: 'channel $channel',
        );
      }
    });

    test('per-type toggles persist independently', () async {
      await settings.setTypeEnabled(
        NotificationChannelId.digest,
        enabled: false,
      );
      expect(
        await settings.isTypeEnabled(NotificationChannelId.digest),
        isFalse,
      );
      expect(
        await settings.isTypeEnabled(NotificationChannelId.billReminders),
        isTrue,
      );
    });

    test('quiet-hours window persists', () async {
      await settings.setQuietHoursEnabled(enabled: true);
      await settings.setQuietHours(startMinutes: 23 * 60, endMinutes: 6 * 60);
      expect(await settings.isQuietHoursEnabled(), isTrue);
      expect(await settings.quietHoursStart(), equals(23 * 60));
      expect(await settings.quietHoursEnd(), equals(6 * 60));
    });

    test('digest time persists', () async {
      await settings.setDigestTime(7 * 60 + 30);
      expect(await settings.digestTime(), equals(7 * 60 + 30));
    });
  });

  group('NotificationSettings validation', () {
    test('rejects out-of-range quiet-hours bounds', () async {
      expect(
        () => settings.setQuietHours(startMinutes: -1, endMinutes: 100),
        throwsRangeError,
      );
      expect(
        () => settings.setQuietHours(startMinutes: 0, endMinutes: 1440),
        throwsRangeError,
      );
    });

    test('rejects out-of-range digest time', () async {
      expect(() => settings.setDigestTime(1440), throwsRangeError);
    });

    test('corrupt rows fall back to safe defaults', () async {
      await db.settingsDao.setValue(
        NotificationSettingKeys.enabled,
        'not-json',
      );
      await db.settingsDao.setValue(
        NotificationSettingKeys.quietHoursStart,
        jsonEncode(9999),
      );
      await db.settingsDao.setValue(
        NotificationSettingKeys.digestTime,
        jsonEncode('morning'),
      );
      expect(await settings.isEnabled(), isTrue);
      expect(await settings.quietHoursStart(), equals(22 * 60));
      expect(await settings.digestTime(), equals(8 * 60));
    });
  });

  group('NotificationSettings streams', () {
    test('watchEnabled emits the current and updated value', () async {
      final emitted = <bool>[];
      final sub = settings.watchEnabled().listen(emitted.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setEnabled(enabled: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emitted, contains(true));
      expect(emitted.last, isFalse);
    });

    test('watchQuietHoursStart/End emit updates', () async {
      final starts = <int>[];
      final ends = <int>[];
      final subStart = settings.watchQuietHoursStart().listen(starts.add);
      final subEnd = settings.watchQuietHoursEnd().listen(ends.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setQuietHours(startMinutes: 21 * 60, endMinutes: 5 * 60);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await subStart.cancel();
      await subEnd.cancel();
      expect(starts, contains(22 * 60));
      expect(starts.last, equals(21 * 60));
      expect(ends, contains(7 * 60));
      expect(ends.last, equals(5 * 60));
    });
  });
}
