import 'package:budgetwise/features/notifications/domain/quiet_hours.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  group('isInQuietHours', () {
    test('daytime range: inside, outside, and boundary minutes', () {
      // 09:00-17:00: start inclusive, end exclusive.
      expect(isInQuietHours(DateTime(2026, 10, 1, 9), 540, 1020), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 1, 12, 30), 540, 1020), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 1, 16, 59), 540, 1020), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 1, 8, 59), 540, 1020), isFalse);
      expect(isInQuietHours(DateTime(2026, 10, 1, 17), 540, 1020), isFalse);
      expect(isInQuietHours(DateTime(2026, 10, 1, 23), 540, 1020), isFalse);
    });

    test('overnight range wraps past midnight', () {
      // 22:00-07:00.
      expect(isInQuietHours(DateTime(2026, 10, 1, 22), 1320, 420), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 1, 23, 30), 1320, 420), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 2, 3), 1320, 420), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 2, 6, 59), 1320, 420), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 2, 7), 1320, 420), isFalse);
      expect(isInQuietHours(DateTime(2026, 10, 1, 21, 59), 1320, 420), isFalse);
      expect(isInQuietHours(DateTime(2026, 10, 1, 12), 1320, 420), isFalse);
    });

    test('same start and end means quiet hours are always on', () {
      expect(isInQuietHours(DateTime(2026, 10), 30, 30), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 1, 12), 480, 480), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 1, 23, 59), 1439, 1439), isTrue);
    });

    test('single-minute window', () {
      // 00:30-00:31 covers only that one minute.
      expect(isInQuietHours(DateTime(2026, 10, 1, 0, 30), 30, 31), isTrue);
      expect(isInQuietHours(DateTime(2026, 10, 1, 0, 29), 30, 31), isFalse);
      expect(isInQuietHours(DateTime(2026, 10, 1, 0, 31), 30, 31), isFalse);
    });

    test('rejects out-of-range bounds', () {
      expect(
        () => isInQuietHours(DateTime(2026, 10), -1, 100),
        throwsRangeError,
      );
      expect(
        () => isInQuietHours(DateTime(2026, 10), 100, 1441),
        throwsRangeError,
      );
    });

    test('QuietHours value object validates and compares by value', () {
      expect(
        const QuietHours(startMinutes: 1320, endMinutes: 420),
        equals(const QuietHours(startMinutes: 1320, endMinutes: 420)),
      );
      expect(
        const QuietHours(startMinutes: 1320, endMinutes: 420),
        isNot(equals(const QuietHours(startMinutes: 1320, endMinutes: 421))),
      );
      expect(
        () => QuietHours(startMinutes: 1440, endMinutes: 0),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('quietHoursEndAfter', () {
    late tz.Location manila;

    setUpAll(() {
      initializeTimeZones();
      manila = tz.getLocation('Asia/Manila');
    });

    test('outside quiet hours returns the instant unchanged', () {
      final at = tz.TZDateTime(manila, 2026, 10, 1, 12);
      expect(quietHoursEndAfter(at, 1320, 420), equals(at));
    });

    test('exactly at the end bound is outside: unchanged', () {
      final at = tz.TZDateTime(manila, 2026, 10, 2, 7);
      expect(quietHoursEndAfter(at, 1320, 420), equals(at));
    });

    test('overnight: 23:30 shifts to 07:00 the next day', () {
      final at = tz.TZDateTime(manila, 2026, 10, 1, 23, 30);
      final shifted = quietHoursEndAfter(at, 1320, 420);
      expect(shifted, equals(tz.TZDateTime(manila, 2026, 10, 2, 7)));
      expect(shifted.isAfter(at), isTrue);
    });

    test('early morning shifts to 07:00 the same day', () {
      final at = tz.TZDateTime(manila, 2026, 10, 2, 6, 59);
      expect(
        quietHoursEndAfter(at, 1320, 420),
        equals(tz.TZDateTime(manila, 2026, 10, 2, 7)),
      );
    });

    test('daytime range shifts within the same day', () {
      final at = tz.TZDateTime(manila, 2026, 10, 1, 10);
      expect(
        quietHoursEndAfter(at, 540, 1020),
        equals(tz.TZDateTime(manila, 2026, 10, 1, 17)),
      );
    });

    test('keeps the location of the input', () {
      final utc = tz.TZDateTime(tz.UTC, 2026, 10, 1, 23, 30);
      final shifted = quietHoursEndAfter(utc, 1320, 420);
      expect(shifted.location, equals(tz.UTC));
      expect(shifted, equals(tz.TZDateTime(tz.UTC, 2026, 10, 2, 7)));
    });

    test('rejects out-of-range bounds', () {
      final at = tz.TZDateTime(manila, 2026, 10, 1, 12);
      expect(() => quietHoursEndAfter(at, -1, 100), throwsRangeError);
    });
  });

  group('QuietHours value object', () {
    test('equality and hashCode', () {
      const a = QuietHours(startMinutes: 1320, endMinutes: 420);
      const b = QuietHours(startMinutes: 1320, endMinutes: 420);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      const different = QuietHours(startMinutes: 1320, endMinutes: 421);
      expect(a, isNot(equals(different)));
    });

    test('toString names the window', () {
      expect(
        const QuietHours(startMinutes: 1320, endMinutes: 420).toString(),
        equals('QuietHours(startMinutes: 1320, endMinutes: 420)'),
      );
    });
  });
}
