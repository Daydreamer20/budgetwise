import 'dart:math' as math;

import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Grouped bar chart: income vs expense per month.
///
/// Fed the pre-aggregated [IncomeExpenseBarsView] — this widget only maps
/// the view model to fl_chart groups.
class IncomeExpenseBarCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(incomeExpenseBarsViewProvider);
    return ReportCard(
      title: l10n.reportsIncomeExpenseTitle,
      child: view.when(
        loading: () => const ChartLoading(),
        error: (_, _) => ChartEmpty(message: l10n.reportsLoadError),
        data: (vm) {
          if (vm == null || vm.isEmpty) {
            return ChartEmpty(message: l10n.reportsEmpty);
          }
          return _BarsBody(view: vm);
        },
      ),
    );
  }
}

class _BarsBody extends ConsumerWidget {
  const new({required this.view});

  final IncomeExpenseBarsView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final scheme = Theme.of(context).colorScheme;
    final colorBlindSafe =
        ref.watch(colorBlindSafeChartsProvider).value ?? false;
    final incomeColor = incomeChartColor(
      scheme,
      colorBlindSafe: colorBlindSafe,
    );
    final expenseColor = expenseChartColor(
      scheme,
      colorBlindSafe: colorBlindSafe,
    );
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final maxMinor = view.buckets.fold<int>(
      0,
      (m, b) => math.max(m, math.max(b.incomeMinor, b.expenseMinor)),
    );
    // Chart headroom; doubles are rendering-only.
    final maxY = maxMinor <= 0 ? 1.0 : maxMinor * 1.2;
    final monthFormat = DateFormat.MMM(locale);
    final incomeTotal = view.buckets.fold<int>(0, (s, b) => s + b.incomeMinor);
    final expenseTotal = view.buckets.fold<int>(
      0,
      (s, b) => s + b.expenseMinor,
    );
    return Column(
      children: [
        Semantics(
          // The grouped bars are positional (month, income, expense) —
          // announce a summary and let the legend totals carry the
          // figures.
          label: l10n.reportsBarsSemantics(
            formatMinor(incomeTotal, view.currencyCode, locale),
            formatMinor(expenseTotal, view.currencyCode, locale),
          ),
          excludeSemantics: true,
          child: SizedBox(
            height: reportChartHeight(context),
            child: BarChart(
              BarChartData(
                maxY: maxY,
                barTouchData: const BarTouchData(enabled: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 48,
                      getTitlesWidget: (value, _) => Text(
                        privacyMode
                            ? privacyMaskedAmount
                            : compactMinor(
                                value.round(),
                                view.currencyCode,
                                locale,
                              ),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, _) {
                        final index = value.round();
                        if (index < 0 || index >= view.buckets.length) {
                          return const SizedBox.shrink();
                        }
                        final label = monthFormat.format(
                          view.buckets[index].period.start,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            label,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < view.buckets.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: view.buckets[i].incomeMinor.toDouble(),
                          color: incomeColor,
                          width: 14,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: view.buckets[i].expenseMinor.toDouble(),
                          color: expenseColor,
                          width: 14,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        LegendRow(
          color: incomeColor,
          label: l10n.reportsIncome,
          minorUnits: view.buckets.fold<int>(0, (s, b) => s + b.incomeMinor),
          currencyCode: view.currencyCode,
        ),
        LegendRow(
          color: expenseColor,
          label: l10n.reportsExpense,
          minorUnits: view.buckets.fold<int>(0, (s, b) => s + b.expenseMinor),
          currencyCode: view.currencyCode,
        ),
      ],
    );
  }
}
