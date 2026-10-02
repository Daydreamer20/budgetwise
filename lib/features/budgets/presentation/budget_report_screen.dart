import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/empty_state.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/budgets/data/budget_report_providers.dart';
import 'package:budgetwise/features/budgets/data/budget_spend.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/presentation/budget_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Budget-vs-actual report for one budget: per-category budgeted, actual
/// spend, variance, and percent used for a selected period, with a
/// totals row.
///
/// Reached at `/budgets/:budgetId/report` from the budget detail screen's
/// menu. Pops itself when the budget is deleted.
class BudgetReportScreen extends ConsumerWidget {
  /// Creates the screen for [budgetId].
  const new({required this.budgetId, super.key});

  /// The budget to report on.
  final String budgetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    ref.listen(budgetStreamProvider(budgetId), (_, next) {
      if (!next.isLoading && next.value == null && context.mounted) {
        Navigator.of(context).pop();
      }
    });
    final sourceAsync = ref.watch(budgetReportSourceProvider(budgetId));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.budgetReportTitle)),
      body: sourceAsync.when(
        data: (_) {
          final view = ref.watch(budgetReportProvider(budgetId));
          if (view == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return _ReportBody(budgetId: budgetId, view: view);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.budgetReportLoadError)),
      ),
    );
  }
}

/// Scrollable report content: period chips, then the table.
class _ReportBody extends StatelessWidget {
  const new({required this.budgetId, required this.view});

  final String budgetId;
  final BudgetReportView view;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final report = view.report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PeriodSelector(budgetId: budgetId, view: view),
        Expanded(
          child: report.rows.isEmpty
              ? EmptyState(
                  icon: Icons.table_chart_outlined,
                  title: l10n.budgetReportEmptyTitle,
                  body: l10n.budgetReportEmpty,
                )
              : SingleChildScrollView(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _ReportTable(view: view),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Period selector: one chip per displayed period, newest first.
///
/// The periods mirror the detail screen's history depth
/// ([budgetHistoryDepth]); the current period is selected by default.
class _PeriodSelector extends ConsumerWidget {
  const new({required this.budgetId, required this.view});

  final String budgetId;
  final BudgetReportView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    // Newest first so the current period needs no scrolling.
    final indices = view.periods.length - 1;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          for (var i = indices; i >= 0; i--)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: ChoiceChip(
                key: Key('reportPeriod-$i'),
                label: Text(
                  budgetPeriodLabel(
                    view.periods[i],
                    view.periodType,
                    l10n,
                    localeTag,
                  ),
                ),
                selected: i == view.selectedIndex,
                onSelected: (_) =>
                    ref
                            .read(
                              budgetReportPeriodIndexProvider(budgetId)
                                  .notifier,
                            )
                            .state =
                        i,
              ),
            ),
        ],
      ),
    );
  }
}

/// The report table: Category | Budgeted | Actual | Variance | % used,
/// plus a bold totals row.
class _ReportTable extends StatelessWidget {
  const new({required this.view});

  final BudgetReportView view;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    DataCell amountCell(int minor, {Color? color, bool bold = false}) {
      final style = theme.textTheme.bodyMedium?.copyWith(
        color: color,
        fontWeight: bold ? FontWeight.bold : null,
      );
      return DataCell(
        Align(
          alignment: Alignment.centerRight,
          child: MoneyText(
            minorUnits: minor,
            currencyCode: view.currencyCode,
            style: style,
          ),
        ),
      );
    }

    return DataTable(
      columns: [
        DataColumn(label: Text(l10n.budgetReportCategory)),
        DataColumn(label: Text(l10n.budgetReportBudgeted), numeric: true),
        DataColumn(label: Text(l10n.budgetReportActual), numeric: true),
        DataColumn(label: Text(l10n.budgetReportVariance), numeric: true),
        DataColumn(label: Text(l10n.budgetReportPercentUsed), numeric: true),
      ],
      rows: [
        for (final row in view.report.rows)
          DataRow(
            cells: [
              DataCell(
                Text(row.categoryName, key: Key('reportRow-${row.categoryId}')),
              ),
              amountCell(row.budgetedMinor),
              amountCell(row.actualMinor),
              amountCell(
                row.varianceMinor,
                color: _varianceColor(row.varianceMinor, theme),
              ),
              DataCell(
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    formatBasisPointsPercent(row.percentUsedBasisPoints),
                  ),
                ),
              ),
            ],
          ),
        DataRow(
          cells: [
            DataCell(
              Text(
                l10n.budgetReportTotal,
                key: const Key('reportTotalRow'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            amountCell(view.report.totalBudgetedMinor, bold: true),
            amountCell(view.report.totalActualMinor, bold: true),
            amountCell(
              view.report.totalVarianceMinor,
              color: _varianceColor(view.report.totalVarianceMinor, theme),
              bold: true,
            ),
            DataCell(
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  formatBasisPointsPercent(
                    view.report.totalPercentUsedBasisPoints,
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Variance color: under budget (positive) reads as the theme primary,
/// over budget (negative) as error red, exactly on budget uncolored.
Color? _varianceColor(int varianceMinor, ThemeData theme) {
  if (varianceMinor < 0) return theme.colorScheme.error;
  if (varianceMinor > 0) return theme.colorScheme.primary;
  return null;
}
