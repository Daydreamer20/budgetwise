import 'dart:math' as math;

import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/reports/presentation/report_line_chart.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Line chart of daily spend for the current month.
///
/// Fed the pre-aggregated [DailySpendView] — this widget only maps the
/// view model to fl_chart spots.
class DailySpendChartCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(dailySpendViewProvider);
    return ReportCard(
      title: l10n.reportsDailySpendTitle,
      child: view.when(
        loading: () => const ChartLoading(),
        error: (_, _) => ChartEmpty(message: l10n.reportsLoadError),
        data: (vm) {
          if (vm == null || vm.isEmpty) {
            return ChartEmpty(message: l10n.reportsEmpty);
          }
          return _DailySpendBody(view: vm);
        },
      ),
    );
  }
}

class _DailySpendBody extends ConsumerWidget {
  const new({required this.view});

  final DailySpendView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final scheme = Theme.of(context).colorScheme;
    final colorBlindSafe =
        ref.watch(colorBlindSafeChartsProvider).value ?? false;
    final spendColor = expenseChartColor(
      scheme,
      colorBlindSafe: colorBlindSafe,
    );
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final maxMinor = view.points.fold<int>(
      0,
      (m, p) => math.max(m, p.spendMinor),
    );
    final maxY = maxMinor <= 0 ? 1.0 : maxMinor * 1.2;
    final totalMinor = view.points.fold<int>(0, (s, p) => s + p.spendMinor);
    return Column(
      children: [
        Semantics(
          // The line is positional (day, amount) — announce a summary
          // and let the legend total carry the figure.
          label: l10n.reportsDailySpendSemantics(
            formatMinor(totalMinor, view.currencyCode, locale),
          ),
          excludeSemantics: true,
          child: ReportLineChart(
            maxY: maxY,
            height: reportChartHeight(context),
            labelInterval: (view.points.length / 6).ceil().clamp(1, 31),
            bottomLabel: (index) => view.points[index].date.day.toString(),
            leftLabel: (value) => privacyMode
                ? privacyMaskedAmount
                : compactMinor(value.round(), view.currencyCode, locale),
            lines: [
              ReportLine(
                color: spendColor,
                fill: true,
                spots: [
                  for (var i = 0; i < view.points.length; i++)
                    // Rendering boundary: ints → fl_chart doubles.
                    FlSpot(i.toDouble(), view.points[i].spendMinor.toDouble()),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        LegendRow(
          color: spendColor,
          label: l10n.reportsTotal,
          minorUnits: totalMinor,
          currencyCode: view.currencyCode,
        ),
      ],
    );
  }
}
