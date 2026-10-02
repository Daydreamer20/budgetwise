import 'dart:async';

import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/domain/report_periods.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Shared period picker for the reports feature.
///
/// A horizontally scrollable row of preset chips ([ReportPeriodPreset])
/// plus start/end date pickers for the custom range. The selection lives
/// in [reportPeriodSelectionProvider]; every chart view-model provider
/// watches the resolved window, so picking a period re-runs them all.
///
/// Designed for reuse by future Phase 3 screens (e.g. the calendar): it
/// takes no arguments and only reads reports providers.
class ReportPeriodPicker extends ConsumerWidget {
  /// Creates the picker.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final selection = ref.watch(reportPeriodSelectionProvider);
    final window = ref.watch(reportWindowProvider);
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              for (final preset in ReportPeriodPreset.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    key: Key('reportPeriodChip-${preset.name}'),
                    label: Text(_presetLabel(l10n, preset)),
                    selected: selection.preset == preset,
                    onSelected: (_) => _selectPreset(ref, preset),
                  ),
                ),
            ],
          ),
        ),
        if (selection.preset == ReportPeriodPreset.custom)
          _CustomRangeRow(selection: selection),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            0,
          ),
          child: Text(
            key: const Key('reportPeriodRange'),
            reportRangeLabel(window, localeTag, l10n),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  /// Applies a preset pick. Entering custom defaults the range to the
  /// current month-start-day month so far (start of month .. today).
  void _selectPreset(WidgetRef ref, ReportPeriodPreset preset) {
    final notifier = ref.read(reportPeriodSelectionProvider.notifier);
    unawaited(ref.read(appHapticsProvider).selection());
    if (preset == ReportPeriodPreset.custom) {
      final monthStartDay = ref.read(reportsMonthStartDayProvider);
      final today = dateOnly(DateTime.now());
      final month = monthlyPeriod(today, monthStartDay: monthStartDay);
      notifier.state = ReportPeriodSelection(
        preset: preset,
        customStart: month.start,
        customEnd: today,
      );
    } else {
      notifier.state = ReportPeriodSelection(preset: preset);
    }
  }
}

String _presetLabel(AppLocalizations l10n, ReportPeriodPreset preset) =>
    switch (preset) {
      ReportPeriodPreset.thisMonth => l10n.reportsPeriodThisMonth,
      ReportPeriodPreset.lastMonth => l10n.reportsPeriodLastMonth,
      ReportPeriodPreset.last3Months => l10n.reportsPeriodLast3Months,
      ReportPeriodPreset.last6Months => l10n.reportsPeriodLast6Months,
      ReportPeriodPreset.yearToDate => l10n.reportsPeriodYearToDate,
      ReportPeriodPreset.lastYear => l10n.reportsPeriodLastYear,
      ReportPeriodPreset.allTime => l10n.reportsPeriodAllTime,
      ReportPeriodPreset.custom => l10n.reportsPeriodCustom,
    };

/// Localized "start – end" label for the resolved window; "All time"
/// when the window is unbounded.
///
/// Public so the PDF export renders the same period label the picker
/// shows.
String reportRangeLabel(
  DatePeriod? window,
  String localeTag,
  AppLocalizations l10n,
) {
  if (window == null) return l10n.reportsPeriodAllTime;
  final format = DateFormat.yMMMd(localeTag);
  return '${format.format(window.start)} – ${format.format(window.end)}';
}

/// Start/end date buttons for the custom preset.
///
/// Picking a date that would invert the range moves the other end along
/// so the range stays valid (the range can never be empty).
class _CustomRangeRow extends ConsumerWidget {
  const new({required this.selection});

  final ReportPeriodSelection selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final format = DateFormat.yMMMd(localeTag);
    // Non-null by construction: the custom preset is only reachable with
    // both dates set (see ReportPeriodPicker._selectPreset and _pickDate).
    final start = selection.customStart!;
    final end = selection.customEnd!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('reportPeriodCustomStart'),
              icon: const Icon(Icons.calendar_today),
              label: Text(l10n.reportsPeriodStartValue(format.format(start))),
              onPressed: () => _pickDate(context, ref, isStart: true),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('reportPeriodCustomEnd'),
              icon: const Icon(Icons.calendar_today),
              label: Text(l10n.reportsPeriodEndValue(format.format(end))),
              onPressed: () => _pickDate(context, ref, isStart: false),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(
    BuildContext context,
    WidgetRef ref, {
    required bool isStart,
  }) async {
    final start = selection.customStart!;
    final end = selection.customEnd!;
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? start : end,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final date = dateOnly(picked);
    final newStart = isStart ? date : start;
    final newEnd = isStart ? end : date;
    // Clamp the other end instead of rejecting the pick.
    final clampedStart = newStart.isAfter(newEnd) ? newEnd : newStart;
    final clampedEnd = newEnd.isBefore(newStart) ? newStart : newEnd;
    ref
        .read(reportPeriodSelectionProvider.notifier)
        .state = ReportPeriodSelection(
      preset: ReportPeriodPreset.custom,
      customStart: clampedStart,
      customEnd: clampedEnd,
    );
  }
}
