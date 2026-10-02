import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// A shimmer-style skeleton placeholder: a rounded box with a highlight
/// band sweeping across it.
///
/// Hand-rolled (no `shimmer` dependency): an [AnimationController] drives
/// a [FractionalTranslation] over a translucent gradient band, which is
/// all the motion a loading shimmer needs. Colors come from the theme
/// so the shimmer adapts to light/dark mode.
class SkeletonBox extends StatefulWidget {
  /// Creates a shimmer box.
  const new({this.width, this.height = 14, this.borderRadius = 4, super.key});

  /// Fixed width, or null to fill the available width.
  final double? width;

  /// Fixed height.
  final double height;

  /// Corner radius.
  final double borderRadius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHighest;
    final highlight = scheme.surfaceContainerLow;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: base),
                FractionalTranslation(
                  translation: Offset(-1.6 + 3.2 * _controller.value, 0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          base.withValues(alpha: 0),
                          highlight,
                          base.withValues(alpha: 0),
                        ],
                        stops: const [0.35, 0.5, 0.65],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton for the dashboard's first load: a summary-card shape plus a
/// few transaction rows.
class DashboardSkeleton extends StatelessWidget {
  /// Creates the dashboard skeleton.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        _SkeletonCard(height: 148),
        SizedBox(height: AppSpacing.md),
        SkeletonBox(width: 160, height: 20),
        SizedBox(height: AppSpacing.sm),
        _SkeletonRow(),
        _SkeletonRow(),
        _SkeletonRow(),
        _SkeletonRow(),
      ],
    );
  }
}

/// Skeleton for the budgets list's first load: avatar + two-line rows.
class BudgetsListSkeleton extends StatelessWidget {
  /// Creates the budgets-list skeleton.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.sm),
      children: const [
        _SkeletonBudgetRow(),
        _SkeletonBudgetRow(),
        _SkeletonBudgetRow(),
      ],
    );
  }
}

/// Skeleton replacing a chart card's spinner while its data loads.
///
/// Sized to fit the 220px chart-loading frame exactly (16 padding +
/// 16 title + 8 gap + 164 chart + 16 padding).
class ChartSkeleton extends StatelessWidget {
  /// Creates the chart skeleton.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: 140, height: 16),
          SizedBox(height: AppSpacing.sm),
          SkeletonBox(height: 164, borderRadius: 8),
        ],
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const new({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBox(width: 120, height: 16),
            const SizedBox(height: AppSpacing.md),
            SkeletonBox(height: height - 96, borderRadius: 8),
          ],
        ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          SkeletonBox(width: 40, height: 40, borderRadius: 20),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 120),
                SizedBox(height: 6),
                SkeletonBox(width: 80, height: 12),
              ],
            ),
          ),
          SkeletonBox(width: 64, height: 16),
        ],
      ),
    );
  }
}

class _SkeletonBudgetRow extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SkeletonBox(width: 40, height: 40, borderRadius: 20),
                SizedBox(width: AppSpacing.md),
                Expanded(child: SkeletonBox(width: 140, height: 16)),
                SkeletonBox(width: 48),
              ],
            ),
            SizedBox(height: AppSpacing.md),
            SkeletonBox(height: 8),
            SizedBox(height: AppSpacing.sm),
            SkeletonBox(width: 100, height: 12),
          ],
        ),
      ),
    );
  }
}
