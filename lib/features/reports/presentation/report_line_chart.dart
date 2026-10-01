import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// One line on a [ReportLineChart].
@immutable
class ReportLine {
  /// Creates the line.
  const new({
    required this.spots,
    required this.color,
    this.dashed = false,
    this.fill = false,
  });

  /// Points; `x` is the point index as a double.
  final List<FlSpot> spots;

  /// Line color.
  final Color color;

  /// Whether the line is dashed (reference lines).
  final bool dashed;

  /// Whether to fill the area below the line.
  final bool fill;
}

/// Shared fl_chart [LineChart] wiring for the report line charts.
///
/// Cards build [ReportLine]s from their pre-aggregated view models; this
/// widget owns the axes, grid, and theme plumbing. Money stays integer in
/// the view models — the `double` conversion to [FlSpot] happens in the
/// cards, at the rendering boundary.
class ReportLineChart extends StatelessWidget {
  /// Creates the chart.
  const new({
    required this.lines,
    required this.maxY,
    required this.bottomLabel,
    required this.leftLabel,
    this.minY = 0,
    this.height = 220,
    this.labelInterval = 1,
    super.key,
  });

  /// The lines to draw.
  final List<ReportLine> lines;

  /// Top of the y axis (with headroom applied by the caller).
  final double maxY;

  /// Bottom of the y axis (0 by default; negative for net-worth dips).
  final double minY;

  /// Bottom-axis label for a point index.
  final String Function(int index) bottomLabel;

  /// Left-axis label for a y value.
  final String Function(double value) leftLabel;

  /// Chart height.
  final double height;

  /// Show every [labelInterval]-th bottom label.
  final int labelInterval;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = Theme.of(context).textTheme.labelSmall;
    final pointCount = lines.isEmpty
        ? 0
        : lines.map((l) => l.spots.length).reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (pointCount - 1).clamp(0, 1 << 30).toDouble(),
          minY: minY,
          maxY: maxY,
          lineTouchData: const LineTouchData(enabled: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                getTitlesWidget: (value, _) =>
                    Text(leftLabel(value), style: labelStyle),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: labelInterval.toDouble(),
                getTitlesWidget: (value, _) {
                  final index = value.round();
                  if (index < 0 ||
                      index >= pointCount ||
                      index % labelInterval != 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(bottomLabel(index), style: labelStyle),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            for (final line in lines)
              LineChartBarData(
                spots: line.spots,
                color: line.color,
                barWidth: 2.5,
                dotData: const FlDotData(show: false),
                dashArray: line.dashed ? const [6, 4] : null,
                belowBarData: BarAreaData(
                  show: line.fill,
                  color: line.color.withValues(alpha: 0.15),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
