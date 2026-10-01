import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/insights.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Insights strip: four compact tiles — average daily spend, biggest
/// expense, top category, busiest day — for the reports window.
///
/// Fed the pre-aggregated [InsightsView]; this widget only formats and
/// lays out, all math lives in `domain/insights.dart` (PLAN.md Phase 3
/// acceptance criterion: no computation in widgets).
class InsightsStripCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(insightsViewProvider);
    return ReportCard(
      title: l10n.reportsInsightsTitle,
      child: view.when(
        loading: () => const ChartLoading(),
        error: (_, _) => ChartEmpty(message: l10n.reportsLoadError),
        data: (vm) {
          if (vm == null || vm.isEmpty) {
            return ChartEmpty(message: l10n.reportsEmpty);
          }
          return _InsightsStrip(view: vm);
        },
      ),
    );
  }
}

class _InsightsStrip extends ConsumerWidget {
  const new({required this.view});

  final InsightsView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final biggest = view.biggestExpense!;
    final top = view.topCategory!;
    final busy = view.busiestDay!;
    // The biggest expense's description: payee, falling back to the note
    // and then the date. Raw row strings only — no math.
    final biggestDetail =
        biggest.payee ?? biggest.note ?? _formatDay(biggest.occurredAt, locale);
    // Amounts are masked as a unit: the tile layout stays fixed and no
    // digit (or magnitude hint) leaks through a localized sentence.
    String amount(int minor, String currencyCode) => privacyMode
        ? privacyMaskedAmount
        : formatMinor(minor, currencyCode, locale);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _InsightTile(
            keyName: 'avgDaily',
            icon: Icons.calendar_today,
            label: l10n.reportsInsightsAvgDaily,
            value: amount(view.averageDailySpendMinor, view.currencyCode),
          ),
          _InsightTile(
            keyName: 'biggest',
            icon: Icons.trending_up,
            label: l10n.reportsInsightsBiggestExpense,
            value: amount(biggest.amountMinor, biggest.currencyCode),
            detail: biggestDetail,
          ),
          _InsightTile(
            keyName: 'topCategory',
            icon: Icons.category,
            label: l10n.reportsInsightsTopCategory,
            value: top.categoryName ?? l10n.reportsUncategorized,
            detail: amount(top.totalMinor, top.currencyCode),
          ),
          _InsightTile(
            keyName: 'busiestDay',
            icon: Icons.event,
            label: l10n.reportsInsightsBusiestDay,
            value: _formatDay(busy.day, locale),
            detail: amount(busy.totalMinor, busy.currencyCode),
          ),
        ],
      ),
    );
  }

  String _formatDay(DateTime day, String locale) =>
      DateFormat.yMMMd(locale).format(day);
}

/// One compact insight tile: icon, localized label, value, optional
/// detail line.
class _InsightTile extends StatelessWidget {
  const new({
    required this.keyName,
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
  });

  /// Test key suffix (`insightTile-<keyName>`).
  final String keyName;

  /// Tile icon.
  final IconData icon;

  /// Localized label, rendered small.
  final String label;

  /// Primary value, rendered bold.
  final String value;

  /// Optional secondary line (payee, amount, date).
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: Key('insightTile-$keyName'),
      width: 156,
      margin: const EdgeInsets.only(right: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (detail != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              detail!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
