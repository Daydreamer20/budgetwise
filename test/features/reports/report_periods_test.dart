import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveReportPeriod', () {
    // Fixed "today": 2026-10-01 (a Thursday).
    final today = DateTime(2026, 10);

    DatePeriod? resolve(ReportPeriodPreset preset, {int monthStartDay = 1}) =>
        resolveReportPeriod(
          ReportPeriodSelection(preset: preset),
          today: today,
          monthStartDay: monthStartDay,
        );

    test('thisMonth honors the month-start day', () {
      expect(
        resolve(ReportPeriodPreset.thisMonth),
        DatePeriod(start: DateTime(2026, 10), end: DateTime(2026, 10, 31)),
      );
      expect(
        resolve(ReportPeriodPreset.thisMonth, monthStartDay: 15),
        DatePeriod(start: DateTime(2026, 9, 15), end: DateTime(2026, 10, 14)),
      );
    });

    test('lastMonth honors the month-start day', () {
      expect(
        resolve(ReportPeriodPreset.lastMonth),
        DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 30)),
      );
      expect(
        resolve(ReportPeriodPreset.lastMonth, monthStartDay: 15),
        DatePeriod(start: DateTime(2026, 8, 15), end: DateTime(2026, 9, 14)),
      );
    });

    test('last3Months and last6Months cover whole trailing months', () {
      expect(
        resolve(ReportPeriodPreset.last3Months),
        DatePeriod(start: DateTime(2026, 8), end: DateTime(2026, 10, 31)),
      );
      expect(
        resolve(ReportPeriodPreset.last6Months),
        DatePeriod(start: DateTime(2026, 5), end: DateTime(2026, 10, 31)),
      );
      expect(
        resolve(ReportPeriodPreset.last3Months, monthStartDay: 15),
        DatePeriod(start: DateTime(2026, 7, 15), end: DateTime(2026, 10, 14)),
      );
    });

    test('yearToDate and lastYear are calendar-year based', () {
      expect(
        resolve(ReportPeriodPreset.yearToDate),
        DatePeriod(start: DateTime(2026), end: DateTime(2026, 10)),
      );
      // The month-start day does not apply to calendar-year presets.
      expect(
        resolve(ReportPeriodPreset.yearToDate, monthStartDay: 15),
        DatePeriod(start: DateTime(2026), end: DateTime(2026, 10)),
      );
      expect(
        resolve(ReportPeriodPreset.lastYear),
        DatePeriod(start: DateTime(2025), end: DateTime(2025, 12, 31)),
      );
    });

    test('allTime resolves to null', () {
      expect(resolve(ReportPeriodPreset.allTime), isNull);
    });

    test('custom resolves to the explicit range', () {
      final selection = ReportPeriodSelection(
        preset: ReportPeriodPreset.custom,
        customStart: DateTime(2026, 9, 5),
        customEnd: DateTime(2026, 9, 10),
      );
      expect(
        resolveReportPeriod(selection, today: today, monthStartDay: 1),
        DatePeriod(start: DateTime(2026, 9, 5), end: DateTime(2026, 9, 10)),
      );
    });

    test('custom without dates throws StateError', () {
      expect(
        () => resolveReportPeriod(
          const ReportPeriodSelection(preset: ReportPeriodPreset.custom),
          today: today,
          monthStartDay: 1,
        ),
        throwsStateError,
      );
    });

    test('custom with start after end throws ArgumentError', () {
      final selection = ReportPeriodSelection(
        preset: ReportPeriodPreset.custom,
        customStart: DateTime(2026, 9, 10),
        customEnd: DateTime(2026, 9, 5),
      );
      expect(
        () => resolveReportPeriod(selection, today: today, monthStartDay: 1),
        throwsArgumentError,
      );
    });
  });

  group('trailingMonthsPeriod', () {
    test('last 12 months ending with the current month', () {
      final window = trailingMonthsPeriod(
        DateTime(2026, 10),
        12,
        monthStartDay: 1,
      );
      expect(window.start, DateTime(2025, 11));
      expect(window.end, DateTime(2026, 10, 31));
    });

    test('honors the month-start day', () {
      final window = trailingMonthsPeriod(
        DateTime(2026, 10),
        12,
        monthStartDay: 15,
      );
      expect(window.start, DateTime(2025, 10, 15));
      expect(window.end, DateTime(2026, 10, 14));
    });
  });

  group('ReportPeriodSelection', () {
    test('value equality', () {
      expect(
        const ReportPeriodSelection(preset: ReportPeriodPreset.thisMonth),
        const ReportPeriodSelection(preset: ReportPeriodPreset.thisMonth),
      );
      expect(
        ReportPeriodSelection(
          preset: ReportPeriodPreset.custom,
          customStart: DateTime(2026, 9, 5),
          customEnd: DateTime(2026, 9, 10),
        ),
        ReportPeriodSelection(
          preset: ReportPeriodPreset.custom,
          customStart: DateTime(2026, 9, 5),
          customEnd: DateTime(2026, 9, 10),
        ),
      );
      expect(
        const ReportPeriodSelection(preset: ReportPeriodPreset.thisMonth),
        isNot(
          const ReportPeriodSelection(preset: ReportPeriodPreset.lastMonth),
        ),
      );
    });
  });
}
