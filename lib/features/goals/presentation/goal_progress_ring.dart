import 'package:budgetwise/features/budgets/presentation/budget_format.dart';
import 'package:flutter/material.dart';

/// How long the progress ring animates when its value changes.
const Duration goalRingAnimationDuration = Duration(milliseconds: 600);

/// Animated circular progress ring for a savings goal.
///
/// The arc tweens from 0 to [progressBasisPoints] (clamped to 0..1 for
/// drawing; overfunding still fills the ring completely) and the percent
/// label shows the unclamped value. The basis-points → fraction
/// conversion is display-only layout math; all money stays in integer
/// minor units upstream.
class GoalProgressRing extends StatelessWidget {
  /// Creates the ring.
  const new({
    required this.progressBasisPoints,
    required this.color,
    super.key,
    this.size = 56,
    this.strokeWidth = 6,
  });

  /// Fill amount in basis points (10000 = 100%); values outside 0..10000
  /// are clamped for drawing (the percent label is unclamped).
  final int progressBasisPoints;

  /// The arc color (the goal's color).
  final Color color;

  /// The ring's diameter.
  final double size;

  /// The arc thickness.
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(
          begin: 0,
          end: (progressBasisPoints / 10000).clamp(0.0, 1.0),
        ),
        duration: goalRingAnimationDuration,
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _RingPainter(
              fraction: value,
              color: color,
              trackColor: theme.colorScheme.surfaceContainerHighest,
              strokeWidth: strokeWidth,
            ),
            child: Center(
              child: Text(
                formatBasisPointsPercent(progressBasisPoints),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Draws the ring track plus the filled arc (starting at the top).
class _RingPainter extends CustomPainter {
  /// Creates the painter.
  new({
    required this.fraction,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  /// Filled fraction of the ring, 0..1.
  final double fraction;

  /// The arc color.
  final Color color;

  /// The track color.
  final Color trackColor;

  /// The arc thickness.
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - strokeWidth / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);
    if (fraction <= 0) {
      return;
    }
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -3.141592653589793 / 2,
      fraction * 2 * 3.141592653589793,
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
