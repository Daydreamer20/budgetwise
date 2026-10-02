import 'dart:math' as math;

import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/net_worth_series.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/reports/presentation/report_line_chart.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Net-worth trend line for the selected currency.
///
/// Fed the per-day series from [NetWorthSeries.reconstruct] — this widget
/// only maps points to fl_chart spots.
class NetWorthChartCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(netWorthTrendViewProvider);
    return ReportCard(
      title: l10n.reportsNetWorthTitle,
      child: view.when(
        loading: () => const ChartLoading(),
        error: (_, _) => ChartEmpty(message: l10n.reportsLoadError),
        data: (series) {
          if (series == null || series.isEmpty) {
            return ChartEmpty(message: l10n.reportsEmpty);
          }
          return _NetWorthBody(series: series.single);
        },
      ),
    );
  }
}

class _NetWorthBody extends ConsumerWidget {
  const new({required this.series});

  final CurrencyNetWorthSeries series;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final scheme = Theme.of(context).colorScheme;
    final colorBlindSafe =
        ref.watch(colorBlindSafeChartsProvider).value ?? false;
    final color = incomeChartColor(scheme, colorBlindSafe: colorBlindSafe);
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final minMinor = series.points.fold<int>(
      0,
      (m, p) => math.min(m, p.netWorthMinor),
    );
    final maxMinor = series.points.fold<int>(
      0,
      (m, p) => math.max(m, p.netWorthMinor),
    );
    // Net worth can dip below zero; pad the range on both sides.
    final span = math.max(maxMinor - minMinor, 1);
    final minY = minMinor - span * 0.15;
    final maxY = (maxMinor + span * 0.15).clamp(1.0, 1e18);
    final monthFormat = DateFormat.MMM(locale);
    final latestMinor = series.points.last.netWorthMinor;
    return Column(
      children: [
        Semantics(
          // The trend line is positional (day, net worth) — announce a
          // summary and let the legend row carry the latest figure.
          label: l10n.reportsNetWorthSemantics(
            formatMinor(latestMinor, series.currencyCode, locale),
          ),
          excludeSemantics: true,
          child: ReportLineChart(
            maxY: maxY,
            minY: minY,
            height: reportChartHeight(context),
            labelInterval: (series.points.length / 6).ceil().clamp(1, 186),
            bottomLabel: (index) {
              final date = series.points[index].date;
              // Label the first day of each month with its month name.
              if (date.day != 1) return '';
              return monthFormat.format(date);
            },
            leftLabel: (value) => privacyMode
                ? privacyMaskedAmount
                : compactMinor(value.round(), series.currencyCode, locale),
            lines: [
              ReportLine(
                color: color,
                fill: true,
                spots: [
                  for (var i = 0; i < series.points.length; i++)
                    // Rendering boundary: ints → fl_chart doubles.
                    FlSpot(
                      i.toDouble(),
                      series.points[i].netWorthMinor.toDouble(),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        LegendRow(
          color: color,
          label: l10n.reportsNetWorthNow,
          minorUnits: series.points.last.netWorthMinor,
          currencyCode: series.currencyCode,
        ),
      ],
    );
  }
}
