import 'package:budgetwise/features/budgets/domain/budget_progress.dart';
import 'package:budgetwise/features/budgets/presentation/budget_format.dart';
import 'package:flutter/material.dart';

/// How long the progress bar animates when its value changes.
const Duration budgetBarAnimationDuration = Duration(milliseconds: 600);

/// Animated horizontal progress bar for a budget.
///
/// The fill width tweens from its current value to [percentBasisPoints]
/// (clamped to 0..1 for drawing; overspend still fills the bar
/// completely) and tints with [budgetHealthColor] for [health]. Cheap: a
/// single [TweenAnimationBuilder], no new dependencies.
///
/// The basis-points → fraction conversion is display-only layout math;
/// all money stays in integer minor units.
class BudgetProgressBar extends StatelessWidget {
  /// Creates the bar.
  const new({
    required this.percentBasisPoints,
    required this.health,
    super.key,
    this.height = 8,
  });

  /// Fill amount in basis points (10000 = 100%); values outside 0..10000
  /// are clamped for drawing (the numeric percent shown next to the bar
  /// is unclamped).
  final int percentBasisPoints;

  /// Color state of the bar.
  final BudgetHealth health;

  /// Bar height.
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = budgetHealthColor(health, theme);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(
        begin: 0,
        end: (percentBasisPoints / 10000).clamp(0.0, 1.0),
      ),
      duration: budgetBarAnimationDuration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return Container(
          key: const Key('budgetBarTrack'),
          height: height,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value,
              child: Container(
                key: const Key('budgetBarFill'),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
