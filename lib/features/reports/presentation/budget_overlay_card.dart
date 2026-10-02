import 'dart:math' as math;

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/reports/presentation/report_line_chart.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cumulative-spend-vs-budget overlay for a selected budget.
///
/// The budget picker lists active budgets; the chart draws cumulative
/// daily spend against the budget's effective-amount reference line.
/// Fed the pre-aggregated [BudgetOverlayView].
class BudgetOverlayCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final budgets = ref.watch(activeBudgetsProvider);
    final view = ref.watch(budgetOverlayViewProvider);
    return ReportCard(
      title: l10n.reportsBudgetOverlayTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          budgets.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (list) {
              if (list.isEmpty) return const SizedBox.shrink();
              return _BudgetPicker(budgets: list);
            },
          ),
          view.when(
            loading: () => const ChartLoading(),
            error: (_, _) => ChartEmpty(message: l10n.reportsLoadError),
            data: (vm) {
              if (vm == null) {
                return ChartEmpty(message: l10n.reportsNoBudgets);
              }
              return _OverlayBody(view: vm);
            },
          ),
        ],
      ),
    );
  }
}

/// Dropdown picking the budget the overlay tracks.
class _BudgetPicker extends ConsumerWidget {
  const new({required this.budgets});

  final List<Budget> budgets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final selectedId = ref.watch(selectedOverlayBudgetProvider);
    final selected =
        selectedId != null && budgets.any((b) => b.id == selectedId)
        ? selectedId
        : budgets.first.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DropdownButtonFormField<String>(
        initialValue: selected,
        decoration: InputDecoration(labelText: l10n.reportsSelectBudget),
        items: [
          for (final budget in budgets)
            DropdownMenuItem(
              value: budget.id,
              child: Text(budget.name ?? l10n.reportsUnnamedBudget),
            ),
        ],
        onChanged: (id) {
          if (id == null) return;
          ref.read(selectedOverlayBudgetProvider.notifier).state = id;
        },
      ),
    );
  }
}

class _OverlayBody extends ConsumerWidget {
  const new({required this.view});

  final BudgetOverlayView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final scheme = Theme.of(context).colorScheme;
    final colorBlindSafe =
        ref.watch(colorBlindSafeChartsProvider).value ?? false;
    final spendColor = expenseChartColor(
      scheme,
      colorBlindSafe: colorBlindSafe,
    );
    final budgetColor = budgetLineChartColor(
      scheme,
      colorBlindSafe: colorBlindSafe,
    );
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final maxMinor = math.max(view.spentTotalMinor, view.budgetLineMinor);
    final maxY = maxMinor <= 0 ? 1.0 : maxMinor * 1.15;
    return Column(
      children: [
        Semantics(
          // The two lines (cumulative spend, dashed budget reference)
          // are positional — announce a summary and let the legend
          // rows carry the figures.
          label: l10n.reportsOverlaySemantics(
            formatMinor(view.spentTotalMinor, view.currencyCode, locale),
            formatMinor(view.budgetLineMinor, view.currencyCode, locale),
          ),
          excludeSemantics: true,
          child: ReportLineChart(
            maxY: maxY,
            height: reportChartHeight(context),
            labelInterval: (view.points.length / 6).ceil().clamp(1, 31),
            bottomLabel: (index) => view.points[index].date.day.toString(),
            leftLabel: (value) => privacyMode
                ? privacyMaskedAmount
                : compactMinor(value.round(), view.currencyCode, locale),
            lines: [
              ReportLine(
                color: spendColor,
                fill: true,
                spots: [
                  for (var i = 0; i < view.points.length; i++)
                    FlSpot(
                      i.toDouble(),
                      view.points[i].cumulativeSpendMinor.toDouble(),
                    ),
                ],
              ),
              ReportLine(
                color: budgetColor,
                dashed: true,
                spots: [
                  for (var i = 0; i < view.points.length; i++)
                    // Flat reference line at the effective budget amount.
                    FlSpot(i.toDouble(), view.budgetLineMinor.toDouble()),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        LegendRow(
          color: spendColor,
          label: l10n.reportsSpent,
          minorUnits: view.spentTotalMinor,
          currencyCode: view.currencyCode,
        ),
        LegendRow(
          color: budgetColor,
          label: l10n.reportsBudget,
          minorUnits: view.budgetLineMinor,
          currencyCode: view.currencyCode,
        ),
      ],
    );
  }
}
