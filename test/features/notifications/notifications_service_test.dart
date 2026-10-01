import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_policy.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/features/notifications/data/notifications_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/database/test_database.dart';

/// In-memory fake of [NotificationsService]: records schedules so tests
/// can prove the interface contract without a device.
class FakeNotificationsService implements NotificationsService {
  /// Every notification recorded by [scheduleNotification].
  final List<RecordedSchedule> scheduled = <RecordedSchedule>[];
  NotificationChannelTexts? lastChannelTexts;
  int openAppNotificationSettingsCalls = 0;
  bool permissionGrantResult = true;

  @override
  Future<void> init({NotificationChannelTexts? channelTexts}) async {
    lastChannelTexts = channelTexts;
  }

  @override
  Future<NotificationPermissionStatus> requestPermissions() async {
    return NotificationPermissionStatus(
      notificationsGranted: permissionGrantResult,
      exactAlarmsGranted: true,
    );
  }

  @override
  Future<void> openAppNotificationSettings() async {
    openAppNotificationSettingsCalls++;
  }

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledAt,
    required NotificationPayload payload,
    required NotificationChannelId channel,
  }) async {
    scheduled.removeWhere((s) => s.id == id);
    scheduled.add(
      RecordedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledAt: scheduledAt,
        payload: payload,
        channel: channel,
      ),
    );
  }

  @override
  Future<void> cancelNotification(int id) async {
    scheduled.removeWhere((s) => s.id == id);
  }

  @override
  Future<void> cancelAll() async {
    scheduled.clear();
  }
}

/// A single notification recorded by [FakeNotificationsService].
class RecordedSchedule {
  const new({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.payload,
    required this.channel,
  });

  final int id;
  final String title;
  final String body;
  final tz.TZDateTime scheduledAt;
  final NotificationPayload payload;
  final NotificationChannelId channel;
}

void main() {
  late tz.Location manila;

  setUpAll(() {
    initializeTimeZones();
    manila = tz.getLocation('Asia/Manila');
  });

  group('FakeNotificationsService (interface contract)', () {
    late FakeNotificationsService service;

    setUp(() {
      service = FakeNotificationsService();
    });

    test(
      'schedule records the notification with channel and payload',
      () async {
        final at = tz.TZDateTime(manila, 2026, 10, 5, 9);
        await service.scheduleNotification(
          id: 42,
          title: 'Bill due',
          body: 'Electricity bill due tomorrow',
          scheduledAt: at,
          payload: const NotificationPayload(
            type: NotificationPayloadType.billReminder,
            id: 'rule-1',
          ),
          channel: NotificationChannelId.billReminders,
        );
        expect(service.scheduled, hasLength(1));
        final recorded = service.scheduled.single;
        expect(recorded.id, equals(42));
        expect(recorded.title, equals('Bill due'));
        expect(recorded.body, equals('Electricity bill due tomorrow'));
        expect(recorded.scheduledAt, equals(at));
        expect(
          recorded.payload,
          equals(
            const NotificationPayload(
              type: NotificationPayloadType.billReminder,
              id: 'rule-1',
            ),
          ),
        );
        expect(recorded.channel, equals(NotificationChannelId.billReminders));
      },
    );

    test('scheduling the same id twice keeps only the latest', () async {
      final at = tz.TZDateTime(manila, 2026, 10, 5, 9);
      for (var i = 0; i < 2; i++) {
        await service.scheduleNotification(
          id: 7,
          title: 'Attempt $i',
          body: 'body',
          scheduledAt: at,
          payload: const NotificationPayload(
            type: NotificationPayloadType.digest,
            id: '',
          ),
          channel: NotificationChannelId.digest,
        );
      }
      expect(service.scheduled, hasLength(1));
      expect(service.scheduled.single.title, equals('Attempt 1'));
    });

    test(
      'cancel removes one notification, cancelAll clears everything',
      () async {
        final at = tz.TZDateTime(manila, 2026, 10, 5, 9);
        for (final id in <int>[1, 2, 3]) {
          await service.scheduleNotification(
            id: id,
            title: 't$id',
            body: 'b',
            scheduledAt: at,
            payload: const NotificationPayload(type: 'digest', id: ''),
            channel: NotificationChannelId.digest,
          );
        }
        await service.cancelNotification(2);
        expect(service.scheduled.map((s) => s.id), equals(<int>[1, 3]));
        await service.cancelAll();
        expect(service.scheduled, isEmpty);
      },
    );

    test(
      'init records the channel texts; permission result is honored',
      () async {
        const texts = NotificationChannelTexts.fallback();
        await service.init(channelTexts: texts);
        expect(service.lastChannelTexts, same(texts));

        service.permissionGrantResult = false;
        final status = await service.requestPermissions();
        expect(status.notificationsGranted, isFalse);
        expect(status.exactAlarmsGranted, isTrue);

        await service.openAppNotificationSettings();
        expect(service.openAppNotificationSettingsCalls, equals(1));
      },
    );
  });

  group('SettingsBackedNotificationPolicy', () {
    late AppDatabase db;
    late NotificationSettings settings;
    late SettingsBackedNotificationPolicy policy;

    setUp(() {
      db = openTestDatabase();
      settings = NotificationSettings(db.settingsDao);
      policy = SettingsBackedNotificationPolicy(settings);
    });

    tearDown(() async {
      await db.close();
    });

    test('disabled master switch blocks every channel', () async {
      await settings.setEnabled(enabled: false);
      for (final channel in NotificationChannelId.values) {
        expect(await policy.canSchedule(channel), isFalse);
      }
    });

    test('disabled per-type toggle blocks only that channel', () async {
      await settings.setTypeEnabled(
        NotificationChannelId.budgetAlerts,
        enabled: false,
      );
      expect(
        await policy.canSchedule(NotificationChannelId.budgetAlerts),
        isFalse,
      );
      expect(
        await policy.canSchedule(NotificationChannelId.billReminders),
        isTrue,
      );
    });

    test('quiet hours off: scheduled time passes through unchanged', () async {
      final at = tz.TZDateTime(manila, 2026, 10, 1, 23, 30);
      expect(await policy.resolveScheduledTime(at), equals(at));
    });

    test(
      'quiet hours on: time inside shifts to the end of quiet hours',
      () async {
        await settings.setQuietHoursEnabled(enabled: true);
        await settings.setQuietHours(startMinutes: 22 * 60, endMinutes: 7 * 60);
        final at = tz.TZDateTime(manila, 2026, 10, 1, 23, 30);
        expect(
          await policy.resolveScheduledTime(at),
          equals(tz.TZDateTime(manila, 2026, 10, 2, 7)),
        );
      },
    );

    test('quiet hours on: time outside is untouched', () async {
      await settings.setQuietHoursEnabled(enabled: true);
      final at = tz.TZDateTime(manila, 2026, 10, 1, 12);
      expect(await policy.resolveScheduledTime(at), equals(at));
    });
  });
}
