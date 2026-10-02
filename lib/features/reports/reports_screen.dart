import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/tips/feature_tip_card.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/core/widgets/responsive.dart';
import 'package:budgetwise/features/ai/presentation/ai_insights_card.dart';
import 'package:budgetwise/features/reports/presentation/budget_overlay_card.dart';
import 'package:budgetwise/features/reports/presentation/daily_spend_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/donut_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/income_expense_bar_card.dart';
import 'package:budgetwise/features/reports/presentation/insights_strip_card.dart';
import 'package:budgetwise/features/reports/presentation/net_worth_chart_card.dart';
import 'package:budgetwise/features/reports/presentation/period_comparison_card.dart';
import 'package:budgetwise/features/reports/presentation/report_currency_selector.dart';
import 'package:budgetwise/features/reports/presentation/report_export_menu.dart';
import 'package:budgetwise/features/reports/presentation/report_period_picker.dart';
import 'package:budgetwise/features/reports/presentation/savings_rate_card.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Reports tab: the chart hub.
///
/// Five charts plus the insights strip, the net-savings-rate card, and
/// the period comparison, each fed a pre-aggregated view model from
/// [ReportsDao] via Riverpod providers — no chart computes its own math.
/// A currency
/// selector switches every chart at once; the shared [ReportPeriodPicker]
/// drives the report window (all chart providers re-run on change) and
/// the [PeriodComparisonCard] compares the window against the previous
/// window (MoM) or the same window last year (YoY). Charts show localized
/// empty states when there is no data.
///
/// On wide screens (see [isTwoPane]) the controls and info cards stay
/// full-width while the five chart cards flow into two side-by-side
/// columns, using the horizontal space without a second selection model.
class ReportsScreen extends ConsumerWidget {
  /// Creates the reports screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reportsTitle),
        actions: const [ReportExportMenu()],
      ),
      body: isTwoPane(context)
          ? const _WideReportsBody()
          : ListView(
              children: const [
                _ReportsTip(),
                ReportCurrencySelector(),
                _CalendarEntry(),
                ReportPeriodPicker(),
                PeriodComparisonCard(),
                InsightsStripCard(),
                AiInsightsCard(),
                SavingsRateCard(),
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

/// One-time feature-discovery tip for the reports screen
/// (PLAN.md Phase 7, Task 6).
class _ReportsTip extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FeatureTipCard(
      tipId: FeatureTipId.reports,
      icon: Icons.lightbulb_outlined,
      title: l10n.tipReportsTitle,
      body: l10n.tipReportsBody,
    );
  }
}

/// Wide-screen layout: controls and info cards full-width, the five
/// chart cards in two side-by-side columns with their natural heights.
class _WideReportsBody extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      child: Column(
        children: [
          _ReportsTip(),
          ReportCurrencySelector(),
          _CalendarEntry(),
          ReportPeriodPicker(),
          PeriodComparisonCard(),
          InsightsStripCard(),
          AiInsightsCard(),
          SavingsRateCard(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    DonutChartCard(),
                    DailySpendChartCard(),
                    NetWorthChartCard(),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [IncomeExpenseBarCard(), BudgetOverlayCard()],
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Entry card opening the spending calendar (`/reports/calendar`).
///
/// Keyed for the router test; takes no state, just navigates.
class _CalendarEntry extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        key: const Key('reportsCalendarEntry'),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text(l10n.reportsCalendarTitle),
          subtitle: Text(l10n.reportsCalendarSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go('/reports/calendar'),
        ),
      ),
    );
  }
}
