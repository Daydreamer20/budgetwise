import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/backup/data/backup_settings.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_scheduler.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/features/notifications/data/notification_tap_handler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/database/test_database.dart';
import 'fake_notifications_service.dart';

/// The weekly automatic-backup trigger notification: scheduled by the
/// Phase 4 reschedule pass, gated by master and per-type toggles, and
/// deep-linked to the backup settings screen.
void main() {
  late tz.Location manila;
  late AppDatabase db;
  late BackupSettings backupSettings;
  late FakeNotificationsService fake;
  late ProviderContainer container;
  late NotificationScheduler scheduler;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    initializeTimeZones();
    manila = tz.getLocation('Asia/Manila');
  });

  setUp(() async {
    tz.setLocalLocation(manila);
    db = openTestDatabase();
    backupSettings = BackupSettings(db.settingsDao);
    fake = FakeNotificationsService();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        notificationsServiceProvider.overrideWithValue(fake),
      ],
    );
    scheduler = container.read(notificationSchedulerProvider);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
  });

  /// Friday 2026-10-02 10:00, interpreted as a Manila wall clock.
  final friday = DateTime(2026, 10, 2, 10);

  List<RecordedSchedule> triggers() =>
      fake.scheduled.where((s) => s.id == NotificationIds.autoBackup).toList();

  group('weekly trigger', () {
    test('schedules at the configured weekday and time', () async {
      await backupSettings.setAutoBackupEnabled(enabled: true);
      await backupSettings.setAutoBackupDayOfWeek(DateTime.sunday);
      await backupSettings.setAutoBackupTimeMinutes(180);

      await scheduler.rescheduleAll(now: friday);

      final found = triggers();
      expect(found, hasLength(1));
      final trigger = found.single;
      // Sunday 2026-10-04 03:00 Manila wall clock.
      expect(
        trigger.scheduledAt.isAtSameMomentAs(
          tz.TZDateTime(manila, 2026, 10, 4, 3).toUtc(),
        ),
        isTrue,
      );
      expect(trigger.title, isNotEmpty);
      expect(trigger.body, isNotEmpty);
      expect(trigger.payload.type, NotificationPayloadType.autoBackup);
      // The next run is persisted for the engine's due-check.
      final nextRun = await backupSettings.autoBackupNextRun();
      expect(nextRun, isNotNull);
      expect(nextRun!.isAtSameMomentAs(trigger.scheduledAt), isTrue);
    });

    test('a schedule change re-derives the trigger', () async {
      await backupSettings.setAutoBackupEnabled(enabled: true);
      await scheduler.rescheduleAll(now: friday);
      expect(triggers(), hasLength(1));

      await backupSettings.setAutoBackupDayOfWeek(DateTime.monday);
      await backupSettings.setAutoBackupTimeMinutes(600);
      await scheduler.rescheduleAll(now: friday);

      final found = triggers();
      expect(found, hasLength(1));
      // Monday 2026-10-05 10:00 Manila wall clock.
      expect(
        found.single.scheduledAt.isAtSameMomentAs(
          tz.TZDateTime(manila, 2026, 10, 5, 10).toUtc(),
        ),
        isTrue,
      );
    });

    test('disabling cancels the trigger and clears the next run', () async {
      await backupSettings.setAutoBackupEnabled(enabled: true);
      await scheduler.rescheduleAll(now: friday);
      expect(triggers(), hasLength(1));
      expect(await backupSettings.autoBackupNextRun(), isNotNull);

      await backupSettings.setAutoBackupEnabled(enabled: false);
      await scheduler.rescheduleAll(now: friday);

      expect(triggers(), isEmpty);
      expect(await backupSettings.autoBackupNextRun(), isNull);
    });

    test(
      'master notifications off suppresses the trigger but keeps the next run',
      () async {
        await backupSettings.setAutoBackupEnabled(enabled: true);
        await NotificationSettings(db.settingsDao).setEnabled(enabled: false);

        await scheduler.rescheduleAll(now: friday);

        expect(triggers(), isEmpty);
        // The due-check bookkeeping still runs: backups keep working
        // silently while notifications are off.
        expect(await backupSettings.autoBackupNextRun(), isNotNull);
      },
    );

    test('per-type toggle suppresses the trigger', () async {
      await backupSettings.setAutoBackupEnabled(enabled: true);
      await NotificationSettings(db.settingsDao)
          .setTypeEnabled(NotificationChannelId.autoBackup, enabled: false);

      await scheduler.rescheduleAll(now: friday);

      expect(triggers(), isEmpty);
    });
  });

  group('tap route', () {
    test('auto-backup notifications open the backup settings', () {
      expect(
        routeForPayload(
          const NotificationPayload(
            type: NotificationPayloadType.autoBackup,
            id: '',
          ),
        ),
        '/settings/backup',
      );
    });
  });
}
