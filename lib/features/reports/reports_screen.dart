import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/presentation/budget_overlay_card.dart';
import 'package:budgetwise/features/reports/presentation/daily_spend_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/donut_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/income_expense_bar_card.dart';
import 'package:budgetwise/features/reports/presentation/insights_strip_card.dart';
import 'package:budgetwise/features/reports/presentation/net_worth_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/period_comparison_card.dart';
import 'package:budgetwise/features/reports/presentation/report_period_picker.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reports tab: the chart hub.
///
/// Five charts, each fed a pre-aggregated view model from [ReportsDao]
/// via Riverpod providers — no chart computes its own math. A currency
/// selector switches every chart at once; the shared [ReportPeriodPicker]
/// drives the report window (all chart providers re-run on change) and
/// the [PeriodComparisonCard] compares the window against the previous
/// window (MoM) or the same window last year (YoY). Charts show localized
/// empty states when there is no data.
class ReportsScreen extends ConsumerWidget {
  /// Creates the reports screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reportsTitle)),
      body: ListView(
        children: const [
          _CurrencySelector(),
          ReportPeriodPicker(),
          PeriodComparisonCard(),
          InsightsStripCard(),
          DonutChartCard(),
          IncomeExpenseBarCard(),
          DailySpendChartCard(),
          BudgetOverlayCard(),
          NetWorthChartCard(),
          SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Currency switcher shown above the charts when more than one currency
/// has data. Hidden while loading or when there is a single currency.
class _CurrencySelector extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final currencies = ref.watch(reportCurrenciesProvider);
    return currencies.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (codes) {
        if (codes.length < 2) return const SizedBox.shrink();
        final selected = ref.watch(reportCurrencySelectionProvider);
        final effective = selected ?? codes.first;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Text(
                l10n.reportsCurrency,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SegmentedButton<String>(
                  segments: [
                    for (final code in codes)
                      ButtonSegment(value: code, label: Text(code)),
                  ],
                  selected: {effective},
                  onSelectionChanged: (selection) {
                    ref.read(reportCurrencySelectionProvider.notifier).state =
                        selection.single;
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
