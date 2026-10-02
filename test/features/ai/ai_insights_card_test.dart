import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/ai/domain/anomaly_detector.dart';
import 'package:budgetwise/features/ai/domain/monthly_summary.dart';
import 'package:budgetwise/features/ai/presentation/ai_insights_card.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _sigmaAnomaly = SpendingAnomaly(
  categoryId: 'c1',
  categoryName: 'Dining out',
  currencyCode: 'PHP',
  currentSpendMinor: 820000,
  baselineMeanMinor: 500000,
  stdDevMinor: 100000,
  sigmaBasisPoints: 32000,
  hasZeroVariance: false,
);

const _flatAnomaly = SpendingAnomaly(
  categoryId: 'c2',
  categoryName: 'Rent',
  currencyCode: 'PHP',
  currentSpendMinor: 1550000,
  baselineMeanMinor: 1500000,
  stdDevMinor: 0,
  sigmaBasisPoints: null,
  hasZeroVariance: true,
);

AiInsightsView _fixtureView({
  List<SpendingAnomaly> anomalies = const [_sigmaAnomaly],
  MonthlySummaryData? summary,
  bool nullSummary = false,
}) {
  final period = monthlyPeriod(DateTime(2026, 10, 15));
  return AiInsightsView(
    period: period,
    currencyCode: 'PHP',
    anomalies: anomalies,
    summary: nullSummary
        ? null
        : (summary ??
              MonthlySummaryData(
                month: period,
                currencyCode: 'PHP',
                totalMinor: 1234000,
                averageMinor: 949200,
                baselineMonthCount: 6,
                direction: SummaryDirection.more,
                changePercent: 30,
              )),
    baselineMonthCount: 6,
  );
}

Future<void> _pumpCard(
  WidgetTester tester, {
  required AiInsightsView view,
  bool flagEnabled = true,
  bool privacyMode = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        insightsV2EnabledProvider.overrideWithValue(
          AsyncValue.data(flagEnabled),
        ),
        aiInsightsViewProvider.overrideWithValue(AsyncValue.data(view)),
        privacyModeProvider.overrideWithValue(AsyncValue.data(privacyMode)),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AiInsightsCard()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('AiInsightsCard', () {
    testWidgets('flag off renders nothing', (tester) async {
      await _pumpCard(tester, view: _fixtureView(), flagEnabled: false);
      expect(find.byKey(const Key('aiInsightsCard')), findsNothing);
    });

    testWidgets('renders the on-device note and summary sentence', (
      tester,
    ) async {
      await _pumpCard(tester, view: _fixtureView());
      expect(find.byKey(const Key('aiInsightsCard')), findsOneWidget);
      expect(
        find.textContaining('your data never leaves this phone'),
        findsOneWidget,
      );
      expect(
        find.text(
          'You spent ₱12,340.00 in Oct 2026, 30% more than your '
          '6-month average of ₱9,492.00.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders the biggest-anomaly headline with σ', (tester) async {
      await _pumpCard(tester, view: _fixtureView());
      expect(
        find.text(
          'Biggest anomaly: Dining out at ₱8,200.00 (3.2σ above usual).',
        ),
        findsOneWidget,
      );
    });

    testWidgets('flat-baseline headline uses the "usually" template', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        view: _fixtureView(anomalies: const [_flatAnomaly]),
      );
      expect(
        find.text('Biggest anomaly: Rent at ₱15,500.00 (usually ₱15,000.00).'),
        findsOneWidget,
      );
    });

    testWidgets('extra anomalies render as rows with badges', (tester) async {
      await _pumpCard(
        tester,
        view: _fixtureView(anomalies: const [_sigmaAnomaly, _flatAnomaly]),
      );
      expect(find.text('Unusual spending'), findsOneWidget);
      expect(find.byKey(const Key('aiAnomalyRow-c1')), findsOneWidget);
      expect(find.byKey(const Key('aiAnomalyRow-c2')), findsOneWidget);
      expect(find.text('3.2σ'), findsOneWidget);
      expect(find.text('above usual'), findsOneWidget);
    });

    testWidgets('no anomalies shows the steady line', (tester) async {
      await _pumpCard(tester, view: _fixtureView(anomalies: const []));
      expect(find.text('No unusual spending this month.'), findsOneWidget);
      expect(find.textContaining('Biggest anomaly'), findsNothing);
    });

    testWidgets('null summary shows the not-enough-history line', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        view: _fixtureView(anomalies: const [], nullSummary: true),
      );
      expect(
        find.text(
          'Not enough spending history yet — insights will appear after '
          '3 months of spending.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('privacy mode masks every amount', (tester) async {
      await _pumpCard(tester, view: _fixtureView(), privacyMode: true);
      expect(find.textContaining('₱12,340.00'), findsNothing);
      expect(find.textContaining('₱8,200.00'), findsNothing);
      // The masked placeholder renders in place of the amounts.
      expect(find.textContaining('•••'), findsWidgets);
      // Non-amount text still renders.
      expect(
        find.textContaining('Biggest anomaly: Dining out'),
        findsOneWidget,
      );
    });

    testWidgets('uncategorized anomaly shows the uncategorized label', (
      tester,
    ) async {
      const uncategorized = SpendingAnomaly(
        categoryId: null,
        categoryName: null,
        currencyCode: 'PHP',
        currentSpendMinor: 90000,
        baselineMeanMinor: 50000,
        stdDevMinor: 0,
        sigmaBasisPoints: null,
        hasZeroVariance: true,
      );
      await _pumpCard(
        tester,
        view: _fixtureView(anomalies: const [uncategorized]),
      );
      expect(
        find.text(
          'Biggest anomaly: Uncategorized at ₱900.00 (usually ₱500.00).',
        ),
        findsOneWidget,
      );
    });
  });
}
