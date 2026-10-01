import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/calendar/domain/calendar_heat.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Key prefix for tappable day cells: `calDay-2026-09-05`.
String calendarDayKey(DateTime day) =>
    'calDay-${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Month grid for the spending calendar.
///
/// One row per week (weeks start Monday, like [weeklyPeriod]), with
/// greyed-out filler cells for days outside the anchored month. Each day
/// cell shows its expense heat ([heatBucket] of the month's maximum) plus
/// one dot per transaction type present (expense, income, transfer).
/// Tapping a day calls [onDaySelected].
class CalendarMonthGrid extends StatelessWidget {
  /// Creates the month grid.
  const new({required this.view, required this.onDaySelected, super.key});

  /// The pre-aggregated month to render.
  final CalendarMonthView view;

  /// Called with the tapped day (local midnight).
  final void Function(DateTime day) onDaySelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);

    final leadingFill = (view.month.start.weekday - DateTime.monday) % 7;
    final gridStart = DateTime(
      view.month.start.year,
      view.month.start.month,
      view.month.start.day - leadingFill,
    );
    final totalCells = ((leadingFill + view.month.dayCount + 6) ~/ 7) * 7;
    final cells = List.generate(
      totalCells,
      (i) => DateTime(gridStart.year, gridStart.month, gridStart.day + i),
    );
    final byDay = {for (final d in view.days) dateOnly(d.day): d};
    final today = dateOnly(DateTime.now());
    final weekdayLabels = List.generate(
      7,
      (i) => DateFormat(
        'EEEEE',
        localeTag,
      ).format(DateTime(2026, 9, 7 + i)), // 2026-09-07 is a Monday.
    );

    return Column(
      children: [
        Row(
          children: [
            for (final label in weekdayLabels)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 0.8,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
          ),
          itemCount: cells.length,
          itemBuilder: (context, index) {
            final cellDay = cells[index];
            final day = byDay[dateOnly(cellDay)];
            if (day == null) {
              // Filler day from the adjacent month: visible but inert.
              return _DayCell(label: cellDay.day.toString(), dimmed: true);
            }
            final bucket = view.heatBucketFor(day);
            final isToday = dateOnly(cellDay) == today;
            return _DayCell(
              key: Key(calendarDayKey(day.day)),
              label: day.day.day.toString(),
              heatAlpha: bucket == 0 ? null : heatAlpha(bucket),
              isToday: isToday,
              todayLabel: isToday ? l10n.calendarToday : null,
              dots: [
                if (day.expenseCount > 0) theme.colorScheme.error,
                if (day.incomeCount > 0) theme.colorScheme.primary,
                if (day.transferCount > 0) theme.colorScheme.onSurfaceVariant,
              ],
              onTap: () => onDaySelected(day.day),
            );
          },
        ),
      ],
    );
  }
}

/// One grid cell: an optional heat wash, the day number, and dots.
class _DayCell extends StatelessWidget {
  const new({
    required this.label,
    this.dimmed = false,
    this.heatAlpha,
    this.isToday = false,
    this.todayLabel,
    this.dots = const [],
    this.onTap,
    super.key,
  });

  final String label;
  final bool dimmed;
  final int? heatAlpha;
  final bool isToday;
  final String? todayLabel;
  final List<Color> dots;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Integer-only channel extraction: the heat alpha from [heatAlpha] is
    // an int 0–255, so the whole heat color is built without doubles.
    final argb = theme.colorScheme.error.toARGB32();
    final background = heatAlpha == null
        ? theme.colorScheme.surfaceContainerLowest
        : Color.fromARGB(
            heatAlpha!,
            (argb >> 16) & 0xFF,
            (argb >> 8) & 0xFF,
            argb & 0xFF,
          );
    final content = Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: isToday
            ? Border.all(color: theme.colorScheme.primary, width: 2)
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: dimmed ? theme.colorScheme.outline : null,
              fontWeight: isToday ? FontWeight.bold : null,
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 6,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final color in dots)
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    final semanticsLabel = todayLabel == null ? label : '$label, $todayLabel';
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: content,
      ),
    );
  }
}
