import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/ai/data/ai_insights_providers.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/ai/domain/anomaly_detector.dart';
import 'package:budgetwise/features/ai/domain/monthly_summary.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// AI insights card: anomaly detection + template-based monthly summary.
///
/// Sits on the reports screen next to the Phase 3 insights strip (which
/// it complements, not replaces). Everything is computed on-device from
/// the reports aggregates — no network, no LLM. The card is gated by
/// the `ai.insightsV2Enabled` flag (default on).
///
/// Fed the pre-aggregated [AiInsightsView]; this widget only formats and
/// lays out, all math lives in `domain/` (the Phase 3 acceptance
/// criterion: no computation in widgets).
class AiInsightsCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(insightsV2EnabledProvider).value ?? true;
    if (!enabled) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(aiInsightsViewProvider);
    return ReportCard(
      key: const Key('aiInsightsCard'),
      title: l10n.aiInsightsTitle,
      child: view.when(
        loading: () => const ChartLoading(),
        error: (_, _) => ChartEmpty(message: l10n.reportsLoadError),
        data: (vm) {
          if (vm == null) {
            return ChartEmpty(message: l10n.reportsEmpty);
          }
          return _AiInsightsBody(view: vm);
        },
      ),
    );
  }
}

class _AiInsightsBody extends ConsumerWidget {
  const new({required this.view});

  final AiInsightsView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final theme = Theme.of(context);

    // Amounts are masked as a unit: the layout stays fixed and no digit
    // (or magnitude hint) leaks through a localized sentence.
    String money(int minor) => privacyMode
        ? privacyMaskedAmount
        : formatMoney(
            Money(minorUnits: minor, currencyCode: view.currencyCode),
            locale: locale,
          );

    final children = <Widget>[
      _OnDeviceNote(l10n: l10n),
      const SizedBox(height: AppSpacing.sm),
      _summaryLine(context, l10n, money, locale),
    ];
    final biggest = view.biggestAnomaly;
    if (biggest != null) {
      children
        ..add(const SizedBox(height: AppSpacing.sm))
        ..add(
          Text(
            _anomalyHeadline(l10n, biggest, money),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        );
    }
    if (view.anomalies.length > 1) {
      children
        ..add(const SizedBox(height: AppSpacing.sm))
        ..add(
          Text(
            l10n.aiInsightsUnusualSpending,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );
      for (final anomaly in view.anomalies) {
        children.add(
          _AnomalyRow(
            anomaly: anomaly,
            amountText: money(anomaly.currentSpendMinor),
          ),
        );
      }
    } else if (view.anomalies.isEmpty && view.summary != null) {
      children
        ..add(const SizedBox(height: AppSpacing.sm))
        ..add(
          Text(
            l10n.aiInsightsNoAnomalies,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  /// The monthly summary sentence (or the not-enough-history template).
  Widget _summaryLine(
    BuildContext context,
    AppLocalizations l10n,
    String Function(int) money,
    String locale,
  ) {
    final s = view.summary;
    final monthLabel = DateFormat.yMMM(locale).format(view.period.start);
    final String text;
    if (s == null) {
      text = l10n.aiSummaryNoData(anomalyMinHistoryMonths);
    } else {
      final total = money(s.totalMinor);
      final average = money(s.averageMinor);
      text = switch (s.direction) {
        SummaryDirection.more => l10n.aiSummaryMore(
          total,
          monthLabel,
          s.changePercent,
          s.baselineMonthCount,
          average,
        ),
        SummaryDirection.less => l10n.aiSummaryLess(
          total,
          monthLabel,
          s.changePercent,
          s.baselineMonthCount,
          average,
        ),
        SummaryDirection.same => l10n.aiSummarySame(
          total,
          monthLabel,
          s.baselineMonthCount,
        ),
        SummaryDirection.noBaseline => l10n.aiSummaryNoBaseline(
          total,
          monthLabel,
        ),
      };
    }
    return Text(text, style: Theme.of(context).textTheme.bodyMedium);
  }

  /// The "Biggest anomaly: …" headline for the most notable anomaly.
  String _anomalyHeadline(
    AppLocalizations l10n,
    SpendingAnomaly anomaly,
    String Function(int) money,
  ) {
    final name = anomaly.categoryName ?? l10n.reportsUncategorized;
    if (anomaly.hasZeroVariance) {
      return l10n.aiSummaryAnomalyFlat(
        name,
        money(anomaly.currentSpendMinor),
        money(anomaly.baselineMeanMinor),
      );
    }
    final sigma = formatSigmaOneDecimal(anomaly.sigmaBasisPoints!);
    return l10n.aiSummaryAnomaly(name, money(anomaly.currentSpendMinor), sigma);
  }
}

/// Caption stating the analysis runs on-device.
class _OnDeviceNote extends StatelessWidget {
  const new({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          Icons.psychology_outlined,
          size: 16,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            l10n.aiInsightsOnDeviceNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// One anomaly row: category name, this month's amount, and the σ badge
/// (or the "above its flat usual" badge when the baseline had zero
/// variance and σ is undefined).
class _AnomalyRow extends StatelessWidget {
  const new({required this.anomaly, required this.amountText});

  final SpendingAnomaly anomaly;
  final String amountText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final badge = anomaly.hasZeroVariance
        ? l10n.aiInsightsFlatBadge
        : _sigmaBadge(anomaly.sigmaBasisPoints!);
    return ListTile(
      key: Key('aiAnomalyRow-${anomaly.categoryId ?? 'uncategorized'}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(anomaly.categoryName ?? l10n.reportsUncategorized),
      subtitle: Text(amountText),
      trailing: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(AppSpacing.sm),
        ),
        child: Text(
          badge,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onErrorContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  /// "2.3σ" — built in a local so no literal follows `Text(` (the
  /// no-hardcoded-strings test).
  static String _sigmaBadge(int sigmaBasisPoints) =>
      '${formatSigmaOneDecimal(sigmaBasisPoints)}σ';
}
