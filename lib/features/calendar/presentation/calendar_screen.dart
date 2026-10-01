import 'dart:async';

import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/calendar/data/calendar_providers.dart';
import 'package:budgetwise/features/calendar/domain/calendar_heat.dart';
import 'package:budgetwise/features/calendar/presentation/calendar_day_sheet.dart';
import 'package:budgetwise/features/calendar/presentation/calendar_month_grid.dart';
import 'package:budgetwise/features/reports/presentation/report_currency_selector.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Spending calendar: a month grid with per-day expense heat and
/// transaction dots; tapping a day opens the day sheet.
///
/// The month is the month-start-day-anchored period (like the dashboard
/// and the transaction list), navigated with the prev/next chevrons; the
/// next chevron is disabled on the current month so the calendar never
/// shows the future. Data arrives as a pre-aggregated
/// [CalendarMonthView] — the grid only formats and lays out.
class CalendarScreen extends ConsumerWidget {
  /// Creates the calendar screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(calendarMonthViewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.calendarTitle)),
      body: view.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.calendarLoadError)),
        data: (monthView) => _CalendarBody(
          hasData: monthView != null && monthView.hasTransactions,
          grid: monthView == null || !monthView.hasTransactions
              ? null
              : CalendarMonthGrid(
                  view: monthView,
                  onDaySelected: (day) => unawaited(
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => CalendarDaySheet(day: day),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Screen body: month navigator, the shared currency selector, then the
/// grid or the empty state.
class _CalendarBody extends ConsumerWidget {
  const new({required this.hasData, required this.grid});

  final bool hasData;
  final CalendarMonthGrid? grid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      children: [
        const _MonthNavigator(),
        const ReportCurrencySelector(),
        const SizedBox(height: AppSpacing.sm),
        if (hasData && grid != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: grid,
          )
        else
          const _CalendarEmptyState(),
      ],
    );
  }
}

/// Prev/next chevrons around the anchored month label.
///
/// The next chevron disables on the current month (offset 0) — the
/// calendar never navigates into the future.
class _MonthNavigator extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final month = ref.watch(calendarMonthProvider);
    final offset = ref.watch(calendarMonthOffsetProvider);
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(
          key: const Key('calPrevMonth'),
          tooltip: l10n.calendarPreviousMonth,
          onPressed: () =>
              ref.read(calendarMonthOffsetProvider.notifier).state = offset - 1,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Center(
            child: Text(
              DateFormat.yMMMM(localeTag).format(month.start),
              style: theme.textTheme.titleLarge,
            ),
          ),
        ),
        IconButton(
          key: const Key('calNextMonth'),
          tooltip: l10n.calendarNextMonth,
          onPressed: offset >= 0
              ? null
              : () => ref.read(calendarMonthOffsetProvider.notifier).state =
                    offset + 1,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// Empty state: no transactions in the month (or no currency has data at
/// all). The CTA opens the quick-add sheet.
class _CalendarEmptyState extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl * 2),
      child: Column(
        children: [
          Icon(
            Icons.calendar_month_outlined,
            size: 64,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(l10n.calendarEmptyTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.calendarEmptyBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            key: const Key('calEmptyAdd'),
            onPressed: () => unawaited(
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const QuickAddSheet(),
              ),
            ),
            icon: const Icon(Icons.add),
            label: Text(l10n.txAddTransaction),
          ),
        ],
      ),
    );
  }
}
