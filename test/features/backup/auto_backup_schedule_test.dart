import 'package:budgetwise/features/backup/domain/auto_backup_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

/// Pure weekly-fire-time math under a controlled clock and explicit
/// locations — no I/O, no platform.
void main() {
  late tz.Location manila;
  late tz.Location newYork;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    initializeTimeZones();
    manila = tz.getLocation('Asia/Manila');
    newYork = tz.getLocation('America/New_York');
  });

  group('nextAutoBackupFireTime', () {
    // Friday 2026-10-02 10:00 (Manila wall clock).
    final friday = DateTime(2026, 10, 2, 10);

    test('later weekday this week', () {
      final fireAt = nextAutoBackupFireTime(
        now: friday,
        schedule: const AutoBackupSchedule(
          dayOfWeek: DateTime.sunday,
          timeMinutes: 180,
        ),
        location: manila,
      );
      expect(fireAt, tz.TZDateTime(manila, 2026, 10, 4, 3));
    });

    test('earlier weekday rolls to next week', () {
      final fireAt = nextAutoBackupFireTime(
        now: friday,
        schedule: const AutoBackupSchedule(
          dayOfWeek: DateTime.wednesday,
          timeMinutes: 180,
        ),
        location: manila,
      );
      expect(fireAt, tz.TZDateTime(manila, 2026, 10, 7, 3));
    });

    test('same weekday, later time fires today', () {
      final fireAt = nextAutoBackupFireTime(
        now: friday,
        schedule: const AutoBackupSchedule(
          dayOfWeek: DateTime.friday,
          timeMinutes: 15 * 60,
        ),
        location: manila,
      );
      expect(fireAt, tz.TZDateTime(manila, 2026, 10, 2, 15));
    });

    test('same weekday, earlier time rolls a full week', () {
      final fireAt = nextAutoBackupFireTime(
        now: friday,
        schedule: const AutoBackupSchedule(
          dayOfWeek: DateTime.friday,
          timeMinutes: 8 * 60,
        ),
        location: manila,
      );
      expect(fireAt, tz.TZDateTime(manila, 2026, 10, 9, 8));
    });

    test('exactly at the scheduled time rolls a full week', () {
      final fireAt = nextAutoBackupFireTime(
        now: DateTime(2026, 10, 2, 3),
        schedule: const AutoBackupSchedule(
          dayOfWeek: DateTime.friday,
          timeMinutes: 180,
        ),
        location: manila,
      );
      expect(fireAt, tz.TZDateTime(manila, 2026, 10, 9, 3));
    });

    test('month boundary: Saturday to Monday', () {
      // 2026-10-31 is a Saturday.
      final fireAt = nextAutoBackupFireTime(
        now: DateTime(2026, 10, 31, 12),
        schedule: const AutoBackupSchedule(
          dayOfWeek: DateTime.monday,
          timeMinutes: 0,
        ),
        location: manila,
      );
      expect(fireAt, tz.TZDateTime(manila, 2026, 11, 2));
    });

    test('DST spring-forward Sunday keeps the wall-clock time', () {
      // US DST starts 2026-03-08 (Sunday): 02:00 -> 03:00. Scheduling
      // 10:00 on that Sunday must land on that Sunday at 10:00 wall
      // clock, not shift a day.
      final fireAt = nextAutoBackupFireTime(
        now: DateTime(2026, 3, 6, 10),
        schedule: const AutoBackupSchedule(
          dayOfWeek: DateTime.sunday,
          timeMinutes: 10 * 60,
        ),
        location: newYork,
      );
      expect(fireAt.year, 2026);
      expect(fireAt.month, 3);
      expect(fireAt.day, 8);
      expect(fireAt.hour, 10);
      expect(fireAt.minute, 0);
    });

    test('DST fall-back Sunday keeps the wall-clock time', () {
      // US DST ends 2026-11-01 (Sunday): 01:30 happens twice. The
      // schedule still lands on that Sunday at 01:30.
      final fireAt = nextAutoBackupFireTime(
        now: DateTime(2026, 10, 30, 10),
        schedule: const AutoBackupSchedule(
          dayOfWeek: DateTime.sunday,
          timeMinutes: 90,
        ),
        location: newYork,
      );
      expect(fireAt.year, 2026);
      expect(fireAt.month, 11);
      expect(fireAt.day, 1);
      expect(fireAt.hour, 1);
      expect(fireAt.minute, 30);
    });
  });

  group('isAutoBackupDue', () {
    final nextRun = DateTime.utc(2026, 10, 4, 3);

    test('due exactly at the next run', () {
      expect(
        isAutoBackupDue(now: DateTime.utc(2026, 10, 4, 3), nextRun: nextRun),
        isTrue,
      );
    });

    test('due after the next run', () {
      expect(
        isAutoBackupDue(now: DateTime.utc(2026, 10, 5), nextRun: nextRun),
        isTrue,
      );
    });

    test('not due before the next run', () {
      expect(
        isAutoBackupDue(now: DateTime.utc(2026, 10, 3), nextRun: nextRun),
        isFalse,
      );
    });

    test('never due without a stored next run', () {
      expect(
        isAutoBackupDue(now: DateTime.utc(2026, 10, 5), nextRun: null),
        isFalse,
      );
    });
  });

  group('autoBackupFilename', () {
    test('uses the auto prefix and the .bwbackup extension', () {
      final name = autoBackupFilename(now: DateTime(2026, 10, 4, 3, 5, 7));
      expect(name, 'budgetwise-auto-backup-20261004-030507.bwbackup');
    });

    test('sorts newest-first as plain strings', () {
      final names = [
        autoBackupFilename(now: DateTime(2026, 10, 11, 3)),
        autoBackupFilename(now: DateTime(2026, 10, 4, 3)),
        autoBackupFilename(now: DateTime(2026, 10, 18, 3)),
      ]..sort((a, b) => b.compareTo(a));
      expect(names.first, contains('20261018'));
      expect(names.last, contains('20261004'));
    });
  });

  group('AutoBackupSchedule', () {
    test('value equality', () {
      expect(
        const AutoBackupSchedule(dayOfWeek: 7, timeMinutes: 180),
        const AutoBackupSchedule(dayOfWeek: 7, timeMinutes: 180),
      );
      expect(
        const AutoBackupSchedule(dayOfWeek: 7, timeMinutes: 180),
        isNot(const AutoBackupSchedule(dayOfWeek: 1, timeMinutes: 180)),
      );
    });
  });
}
