import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:meta/meta.dart';
import 'package:timezone/timezone.dart' as tz;

/// Filename prefix of automatic backups.
///
/// Pruning only ever touches files with this prefix, so manual backups
/// (which use `budgetwise-backup-…`) saved into the same folder are
/// never deleted.
const String autoBackupFilePrefix = 'budgetwise-auto-backup-';

/// A weekly automatic-backup schedule: a weekday plus a wall-clock time.
@immutable
class AutoBackupSchedule {
  /// Creates the schedule.
  ///
  /// [dayOfWeek] is 1 = Monday … 7 = Sunday (matches [DateTime.weekday]);
  /// [timeMinutes] is minutes since local midnight.
  const new({required this.dayOfWeek, required this.timeMinutes})
    : assert(
        dayOfWeek >= DateTime.monday && dayOfWeek <= DateTime.sunday,
        'dayOfWeek must be 1 (Monday)..7 (Sunday)',
      ),
      assert(
        timeMinutes >= 0 && timeMinutes < 24 * 60,
        'timeMinutes must be 0..1439',
      );

  /// 1 = Monday … 7 = Sunday.
  final int dayOfWeek;

  /// Minutes since local midnight.
  final int timeMinutes;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AutoBackupSchedule &&
          dayOfWeek == other.dayOfWeek &&
          timeMinutes == other.timeMinutes;

  @override
  int get hashCode => Object.hash(dayOfWeek, timeMinutes);

  @override
  String toString() =>
      'AutoBackupSchedule(dayOfWeek: $dayOfWeek, timeMinutes: $timeMinutes)';
}

/// Suggested filename for an automatic backup created at [now].
String autoBackupFilename({DateTime? now}) {
  final t = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp =
      '${t.year}${two(t.month)}${two(t.day)}-'
      '${two(t.hour)}${two(t.minute)}${two(t.second)}';
  return '$autoBackupFilePrefix$stamp.$backupFileExtension';
}

/// The next weekly fire time strictly after [now], in wall-clock time.
///
/// Pure and tz-aware: the date arithmetic is calendar-based (never
/// `Duration`), so a DST transition between now and the target weekday
/// cannot shift the wall-clock time — mirroring `billReminderFireTime`.
/// [now] is interpreted as wall-clock time in [location] (see the
/// scheduler's `_zonedNow`).
tz.TZDateTime nextAutoBackupFireTime({
  required DateTime now,
  required AutoBackupSchedule schedule,
  required tz.Location location,
}) {
  tz.TZDateTime atTime(DateTime day) => tz.TZDateTime(
    location,
    day.year,
    day.month,
    day.day,
    schedule.timeMinutes ~/ 60,
    schedule.timeMinutes % 60,
  );
  final today = dateOnly(now);
  // Days until the scheduled weekday, 0 when today is the day.
  final delta = (schedule.dayOfWeek - today.weekday) % 7;
  final nowZoned = tz.TZDateTime(
    location,
    now.year,
    now.month,
    now.day,
    now.hour,
    now.minute,
    now.second,
    now.millisecond,
    now.microsecond,
  );
  var fireAt = atTime(DateTime(today.year, today.month, today.day + delta));
  if (!fireAt.isAfter(nowZoned)) {
    // Today at the scheduled time already passed (or is right now):
    // roll a full week forward.
    fireAt = atTime(DateTime(today.year, today.month, today.day + delta + 7));
  }
  return fireAt;
}

/// Whether an automatic backup is due: [nextRun] reached and known.
///
/// A null [nextRun] (never scheduled) is never due — the engine computes
/// and stores the first fire time instead of backfilling.
bool isAutoBackupDue({required DateTime now, required DateTime? nextRun}) {
  if (nextRun == null) {
    return false;
  }
  return !now.isBefore(nextRun);
}
