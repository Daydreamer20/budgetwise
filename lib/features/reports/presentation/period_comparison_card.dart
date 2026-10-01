import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/period_comparison.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Period comparison card: the selected window vs the previous
/// equal-length window (MoM) or the same window last year (YoY).
///
/// Fed the pre-aggregated [PeriodComparisonView] — this widget only
/// formats figures. Hidden while loading, on error, when the selection
/// is "all time" (no comparison window), or when both windows are empty.
class PeriodComparisonCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(periodComparisonViewProvider);
    return view.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (vm) {
        if (vm == null || vm.isEmpty) return const SizedBox.shrink();
        return ReportCard(
          title: l10n.reportsCompareTitle,
          child: _ComparisonBody(view: vm),
        );
      },
    );
  }
}

class _ComparisonBody extends ConsumerWidget {
  const new({required this.view});

  final PeriodComparisonView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final mode = ref.watch(reportComparisonModeProvider);
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SegmentedButton<ReportComparisonMode>(
              segments: [
                ButtonSegment(
                  value: ReportComparisonMode.monthOverMonth,
                  label: Text(l10n.reportsCompareMoM),
                ),
                ButtonSegment(
                  value: ReportComparisonMode.yearOverYear,
                  label: Text(l10n.reportsCompareYoY),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (selection) {
                ref.read(reportComparisonModeProvider.notifier).state =
                    selection.single;
              },
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                key: const Key('compareVsPeriod'),
                l10n.reportsCompareVsPeriod(
                  _rangeLabel(view.comparisonPeriod, localeTag),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: AppSpacing.lg,
            columns: [
              DataColumn(label: Text(l10n.reportsCompareMetric)),
              DataColumn(
                label: Text(l10n.reportsCompareCurrent),
                numeric: true,
              ),
              DataColumn(
                label: Text(l10n.reportsComparePrevious),
                numeric: true,
              ),
              DataColumn(label: Text(l10n.reportsCompareChange), numeric: true),
            ],
            rows: [
              _metricRow(
                context: context,
                l10n: l10n,
                localeTag: localeTag,
                privacyMode: privacyMode,
                label: l10n.txMonthIncome,
                row: view.income,
                // Higher income is better.
                goodWhenDown: false,
              ),
              _metricRow(
                context: context,
                l10n: l10n,
                localeTag: localeTag,
                privacyMode: privacyMode,
                label: l10n.txMonthExpenses,
                row: view.expense,
                // Lower spend is better.
                goodWhenDown: true,
              ),
              _metricRow(
                context: context,
                l10n: l10n,
                localeTag: localeTag,
                privacyMode: privacyMode,
                label: l10n.txMonthNet,
                row: view.net,
                // Higher net is better.
                goodWhenDown: false,
              ),
              for (final category in view.categories)
                _metricRow(
                  context: context,
                  l10n: l10n,
                  localeTag: localeTag,
                  privacyMode: privacyMode,
                  label: category.categoryName ?? l10n.reportsUncategorized,
                  row: ComparisonRow(
                    currentMinor: category.currentMinor,
                    previousMinor: category.previousMinor,
                  ),
                  goodWhenDown: true,
                ),
            ],
          ),
        ),
      ],
    );
  }

  DataRow _metricRow({
    required BuildContext context,
    required AppLocalizations l10n,
    required String localeTag,
    required String label,
    required ComparisonRow row,
    required bool goodWhenDown,
    required bool privacyMode,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final delta = row.deltaMinor;
    final deltaColor = delta == 0
        ? null
        : (goodWhenDown ? delta < 0 : delta > 0)
        ? scheme.primary
        : scheme.error;
    final deltaText = privacyMode
        ? privacyMaskedAmount
        : formatMinor(delta, view.currencyCode, localeTag);
    return DataRow(
      cells: [
        DataCell(Text(label)),
        DataCell(
          Align(
            alignment: Alignment.centerRight,
            child: MoneyText(
              minorUnits: row.currentMinor,
              currencyCode: view.currencyCode,
            ),
          ),
        ),
        DataCell(
          Align(
            alignment: Alignment.centerRight,
            child: MoneyText(
              minorUnits: row.previousMinor,
              currencyCode: view.currencyCode,
            ),
          ),
        ),
        DataCell(
          Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                // The masked delta drops its '+' prefix: "•••" reads the
                // same for gains and losses.
                privacyMode
                    ? deltaText
                    : (delta >= 0 ? '+$deltaText' : deltaText),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: deltaColor,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.end,
              ),
              Text(
                formatChangePercent(row.changeBasisPoints, l10n),
                style: theme.textTheme.bodySmall?.copyWith(color: deltaColor),
                textAlign: TextAlign.end,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Localized "start – end" label for a comparison window.
String _rangeLabel(DatePeriod period, String localeTag) {
  final format = DateFormat.yMMMd(localeTag);
  return '${format.format(period.start)} – ${format.format(period.end)}';
}
