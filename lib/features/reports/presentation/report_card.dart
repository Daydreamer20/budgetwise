import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/core/widgets/responsive.dart';
import 'package:budgetwise/core/widgets/skeleton_box.dart';
import 'package:flutter/material.dart';

/// Chart height for the report cards.
///
/// Taller in landscape so charts use the wider space instead of leaving
/// a short strip. The portrait base (220) matches the heights the
/// existing goldens pin, so portrait captures are byte-identical.
double reportChartHeight(BuildContext context, [double base = 220]) =>
    isLandscape(context) ? base + 40 : base;

/// Shared shell for the reports-screen chart cards: a [Card] with a
/// title and padded content.
class ReportCard extends StatelessWidget {
  /// Creates the card.
  const new({required this.title, required this.child, super.key});

  /// Card title, already localized by the caller.
  final String title;

  /// The chart (or loading / error / empty state) below the title.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            child,
          ],
        ),
      ),
    );
  }
}

/// Fixed-height shimmer placeholder used by every chart card while its
/// data loads.
class ChartLoading extends StatelessWidget {
  /// Creates the placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 220, child: ChartSkeleton());
  }
}

/// Empty state shown when a chart has no data to draw.
class ChartEmpty extends StatelessWidget {
  /// Creates the empty state with the already-localized [message].
  const new({required this.message, super.key});

  /// Localized message explaining why the chart is empty.
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 160,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bar_chart_outlined,
              size: AppSpacing.xl,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// One legend row: a color dot, a label, and a trailing amount.
///
/// The amount renders through [MoneyText], so privacy mode masks it.
class LegendRow extends StatelessWidget {
  /// Creates the row.
  const new({
    required this.color,
    required this.label,
    required this.minorUnits,
    required this.currencyCode,
    super.key,
  });

  /// The swatch color.
  final Color color;

  /// Row label, already localized.
  final String label;

  /// Trailing amount in integer minor units.
  final int minorUnits;

  /// ISO 4217 currency code of [minorUnits].
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          MoneyText(
            minorUnits: minorUnits,
            currencyCode: currencyCode,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
