import 'package:meta/meta.dart';
import 'package:timezone/timezone.dart' as tz;

/// Quiet-hours window expressed as minutes since local midnight.
///
/// Both bounds are in `[0, 1440)`. When [startMinutes] equals [endMinutes]
/// the window covers the whole day (quiet hours are always on). When
/// [startMinutes] is greater than [endMinutes] the window spans midnight
/// (e.g. 22:00–07:00).
@immutable
class QuietHours {
  /// Creates a quiet-hours window.
  ///
  /// Throws [RangeError] when either bound is outside 0–1439.
  const new({required this.startMinutes, required this.endMinutes})
    : assert(
        startMinutes >= 0 && startMinutes < 1440,
        'startMinutes must be minutes since midnight (0-1439)',
      ),
      assert(
        endMinutes >= 0 && endMinutes < 1440,
        'endMinutes must be minutes since midnight (0-1439)',
      );

  /// Minutes since local midnight when quiet hours start.
  final int startMinutes;

  /// Minutes since local midnight when quiet hours end.
  final int endMinutes;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuietHours &&
          startMinutes == other.startMinutes &&
          endMinutes == other.endMinutes;

  @override
  int get hashCode => Object.hash(startMinutes, endMinutes);

  @override
  String toString() =>
      'QuietHours(startMinutes: $startMinutes, endMinutes: $endMinutes)';
}

/// Whether [now] falls inside the quiet-hours window.
///
/// [startMinutes] and [endMinutes] are minutes since local midnight
/// (0–1439), taken from [now]'s own local time fields. Overnight ranges
/// (start > end, e.g. 22:00–07:00) are handled: any time at or after the
/// start or before the end counts. The start bound is inclusive, the end
/// bound exclusive; when start equals end the window covers the whole day.
bool isInQuietHours(DateTime now, int startMinutes, int endMinutes) {
  RangeError.checkValueInInterval(startMinutes, 0, 1439, 'startMinutes');
  RangeError.checkValueInInterval(endMinutes, 0, 1439, 'endMinutes');
  if (startMinutes == endMinutes) {
    return true;
  }
  final minutes = now.hour * 60 + now.minute;
  if (startMinutes < endMinutes) {
    return minutes >= startMinutes && minutes < endMinutes;
  }
  return minutes >= startMinutes || minutes < endMinutes;
}

/// The next moment at or after [scheduledAt] when quiet hours are over.
///
/// Used to shift a notification that would otherwise fire inside quiet
/// hours to the end of the window (the service schedules it there instead
/// of dropping it). When [scheduledAt] is outside quiet hours it is
/// returned unchanged. The result keeps [scheduledAt]'s time-zone
/// location, so the shift is correct across DST transitions.
tz.TZDateTime quietHoursEndAfter(
  tz.TZDateTime scheduledAt,
  int startMinutes,
  int endMinutes,
) {
  RangeError.checkValueInInterval(startMinutes, 0, 1439, 'startMinutes');
  RangeError.checkValueInInterval(endMinutes, 0, 1439, 'endMinutes');
  if (!isInQuietHours(scheduledAt, startMinutes, endMinutes)) {
    return scheduledAt;
  }
  final endHour = endMinutes ~/ 60;
  final endMinute = endMinutes % 60;
  var candidate = tz.TZDateTime(
    scheduledAt.location,
    scheduledAt.year,
    scheduledAt.month,
    scheduledAt.day,
    endHour,
    endMinute,
  );
  if (!candidate.isAfter(scheduledAt)) {
    candidate = candidate.add(const Duration(days: 1));
  }
  return candidate;
}
