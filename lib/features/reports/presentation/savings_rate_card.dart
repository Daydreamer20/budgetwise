import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/savings_rate.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Net savings rate card: the window's overall rate plus a per-month
/// breakdown.
///
/// Fed the pre-aggregated [SavingsRateView]; this widget only formats and
/// lays out, all math lives in `domain/savings_rate.dart` (the Phase 3
/// acceptance criterion: no computation in widgets). Rates are
/// percentages of income, so there is nothing for privacy mode to mask —
/// no raw amounts are shown.
class SavingsRateCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(savingsRateViewProvider);
    return ReportCard(
      title: l10n.reportsSavingsRateTitle,
      child: view.when(
        loading: () => const ChartLoading(),
        error: (_, _) => ChartEmpty(message: l10n.reportsLoadError),
        data: (vm) {
          if (vm == null || vm.isEmpty) {
            return ChartEmpty(message: l10n.reportsEmpty);
          }
          return _SavingsRateBody(view: vm);
        },
      ),
    );
  }
}

class _SavingsRateBody extends StatelessWidget {
  const new({required this.view});

  final SavingsRateView view;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.reportsSavingsRateOverall,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          formatSavingsRatePercent(view.overallBasisPoints, l10n),
          key: const Key('savingsRateOverall'),
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: _rateColor(context, view.overallBasisPoints),
          ),
        ),
        const Divider(),
        for (final month in view.months) _MonthRateRow(month: month),
      ],
    );
  }
}

class _MonthRateRow extends StatelessWidget {
  const new({required this.month});

  final SavingsRateMonth month;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final start = month.period.start;
    return Padding(
      key: Key('savingsRateMonth-${start.year}-${start.month}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              DateFormat.yMMM(locale).format(start),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          Text(
            formatSavingsRatePercent(month.rateBasisPoints, l10n),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: _rateColor(context, month.rateBasisPoints),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rate color: primary for positive savings, error for overspend, neutral
/// for zero or undefined (a zero-income month renders "—", never red —
/// the undefined state is not overspending).
Color _rateColor(BuildContext context, int? basisPoints) {
  final scheme = Theme.of(context).colorScheme;
  if (basisPoints == null || basisPoints == 0) {
    return scheme.onSurfaceVariant;
  }
  return basisPoints > 0 ? scheme.primary : scheme.error;
}
