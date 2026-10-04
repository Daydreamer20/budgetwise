import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/calendar/data/calendar_providers.dart';
import 'package:budgetwise/features/calendar/presentation/calendar_screen.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_fixtures.dart';
import 'golden_harness.dart';

/// Provider overrides pinning every data source the calendar screen
/// reads. The month and its view are fixed September 2026 fixtures, so no
/// `DateTime.now()` can leak into the capture.
List<Override> _calendarOverrides() => [
  calendarMonthProvider.overrideWithValue(
    customPeriod(DateTime(2026, 9), DateTime(2026, 9, 30)),
  ),
  calendarMonthViewProvider.overrideWithValue(
    AsyncValue.data(goldenCalendarMonthView()),
  ),
  reportCurrenciesProvider.overrideWithValue(const AsyncValue.data(['PHP'])),
  reportsMonthStartDayProvider.overrideWithValue(1),
  privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
];

void main() {
  setUpAll(loadGoldenFonts);

  for (final config in goldenConfigs) {
    testWidgets('calendar ${config.name}', (tester) async {
      await pumpGolden(
        tester,
        screen: const CalendarScreen(),
        overrides: _calendarOverrides(),
        config: config,
      );

      expect(find.text('Calendar'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('calendar_${config.name}.png'),
      );
    });
  }
}
