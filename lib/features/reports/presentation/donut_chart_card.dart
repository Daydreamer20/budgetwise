import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/report_view_models.dart';
import 'package:budgetwise/features/reports/presentation/chart_format.dart';
import 'package:budgetwise/features/reports/presentation/report_card.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Donut chart of spending by category for the reports window.
///
/// Fed the pre-aggregated [DonutView] — this widget only maps the view
/// model to fl_chart sections (the `double` conversion happens here, at
/// the rendering boundary).
class DonutChartCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(donutViewProvider);
    return ReportCard(
      title: l10n.reportsDonutTitle,
      child: view.when(
        loading: () => const ChartLoading(),
        error: (_, _) => ChartEmpty(message: l10n.reportsLoadError),
        data: (vm) {
          if (vm == null || vm.isEmpty) {
            return ChartEmpty(message: l10n.reportsEmpty);
          }
          return _DonutBody(view: vm);
        },
      ),
    );
  }
}

class _DonutBody extends ConsumerWidget {
  const new({required this.view});

  final DonutView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final scheme = Theme.of(context).colorScheme;
    final colorBlindSafe =
        ref.watch(colorBlindSafeChartsProvider).value ?? false;
    final palette = chartPalette(
      scheme,
      view.slices.length,
      colorBlindSafe: colorBlindSafe,
    );
    return Column(
      children: [
        Semantics(
          // The pie slices render their percent labels as painted text
          // (invisible to screen readers); announce the chart as one
          // labeled region and let the legend rows below carry the
          // per-category detail.
          label: l10n.reportsDonutSemantics(
            formatMinor(view.totalMinor, view.currencyCode, locale),
          ),
          excludeSemantics: true,
          child: SizedBox(
            height: 220,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 52,
                pieTouchData: PieTouchData(enabled: false),
                sections: [
                  for (var i = 0; i < view.slices.length; i++)
                    _section(view.slices[i], palette[i], context),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        MoneyText(
          minorUnits: view.totalMinor,
          currencyCode: view.currencyCode,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < view.slices.length; i++)
          LegendRow(
            color: palette[i],
            label: view.slices[i].categoryName ?? l10n.reportsUncategorized,
            minorUnits: view.slices[i].totalMinor,
            currencyCode: view.currencyCode,
          ),
      ],
    );
  }

  PieChartSectionData _section(
    DonutSlice slice,
    Color color,
    BuildContext context,
  ) {
    // Percent label built in a local so no literal touches a Text widget.
    final percentLabel = '${(slice.shareBasisPoints / 100).round()}%';
    final onSlice = color.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;
    return PieChartSectionData(
      // fl_chart coordinates are doubles; the view model stays integer.
      value: slice.totalMinor.toDouble(),
      color: color,
      title: percentLabel,
      radius: 56,
      titleStyle: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: onSlice, fontWeight: FontWeight.w700),
      showTitle: slice.shareBasisPoints >= 500,
    );
  }
}
