import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/calendar/data/calendar_providers.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/domain/transaction_groups.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_tile.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Bottom sheet for one calendar day.
///
/// Shows the day's income/expense/net totals (in the effective report
/// currency) plus the day's transactions as [TransactionTile]s — tapping
/// a tile opens the existing detail sheet, so the day sheet never
/// rebuilds row UI. Transfers appear in the list but are excluded from
/// the totals, matching [summarizeByCurrency].
class CalendarDaySheet extends ConsumerWidget {
  /// Creates the sheet for [day] (local date; time-of-day ignored).
  const new({required this.day, super.key});

  /// The day to show.
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final transactions = ref.watch(calendarDayTransactionsProvider(day));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: transactions.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => _DayTotalsError(l10n: l10n),
          data: (rows) {
            final totals = summarizeByCurrency(rows);
            final effective = ref.watch(effectiveReportCurrencyProvider);
            final currency = effective ?? totals.keys.firstOrNull ?? 'USD';
            final dayTotals = totals[currency] ?? const SignedTotals();
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        DateFormat.yMMMMEEEEd(localeTag).format(dateOnly(day)),
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      key: const Key('calDaySheetClose'),
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _TotalsRow(
                  l10n: l10n,
                  totals: dayTotals,
                  currencyCode: currency,
                  localeTag: localeTag,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.lg,
                    ),
                    child: Text(
                      l10n.calendarDayEmpty,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final transaction in rows)
                          _DayTransactionTile(transaction: transaction),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Income / expenses / net row for the sheet header.
class _TotalsRow extends StatelessWidget {
  const new({
    required this.l10n,
    required this.totals,
    required this.currencyCode,
    required this.localeTag,
  });

  final AppLocalizations l10n;
  final SignedTotals totals;
  final String currencyCode;
  final String localeTag;

  String _format(int minor) => formatMoney(
    Money(minorUnits: minor, currencyCode: currencyCode),
    locale: localeTag,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(String label, String value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        row(
          l10n.calendarDayIncome,
          _format(totals.incomeMinor),
          color: theme.colorScheme.primary,
        ),
        row(
          l10n.calendarDayExpenses,
          _format(totals.expenseMinor),
          color: theme.colorScheme.error,
        ),
        const Divider(),
        row(l10n.calendarDayNet, _format(totals.netMinor)),
      ],
    );
  }
}

/// One day-sheet row with the account/category lookup maps the
/// [TransactionTile] needs (same pattern as the transactions list).
class _DayTransactionTile extends ConsumerWidget {
  const new({required this.transaction});

  final Transaction transaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsById = {
      for (final a in ref.watch(accountsStreamProvider).value ?? <Account>[])
        a.id: a,
    };
    final categoriesById = {
      for (final c
          in ref.watch(categoriesStreamProvider(CategoryKind.expense)).value ??
              <Category>[])
        c.id: c,
      for (final c
          in ref.watch(categoriesStreamProvider(CategoryKind.income)).value ??
              <Category>[])
        c.id: c,
    };
    return TransactionTile(
      transaction: transaction,
      accountsById: accountsById,
      categoriesById: categoriesById,
    );
  }
}

/// Error state for the sheet body.
class _DayTotalsError extends StatelessWidget {
  const new({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.calendarLoadError),
          const SizedBox(height: AppSpacing.md),
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
        ],
      ),
    );
  }
}
