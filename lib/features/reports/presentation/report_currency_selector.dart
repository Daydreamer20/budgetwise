import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Currency switcher shared by the reports screen and the calendar.
///
/// Reads and writes the shared [reportCurrencySelectionProvider], so a
/// pick on one screen drives the other. Hidden while loading or when a
/// single currency has data.
class ReportCurrencySelector extends ConsumerWidget {
  /// Creates the shared currency selector.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final currencies = ref.watch(reportCurrenciesProvider);
    return currencies.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (codes) {
        if (codes.length < 2) return const SizedBox.shrink();
        final selected = ref.watch(reportCurrencySelectionProvider);
        final effective = selected ?? codes.first;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Text(
                l10n.reportsCurrency,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SegmentedButton<String>(
                  segments: [
                    for (final code in codes)
                      ButtonSegment(value: code, label: Text(code)),
                  ],
                  selected: {effective},
                  onSelectionChanged: (selection) {
                    ref.read(reportCurrencySelectionProvider.notifier).state =
                        selection.single;
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
