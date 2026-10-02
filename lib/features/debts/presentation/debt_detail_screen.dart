import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/debts/data/debts_providers.dart';
import 'package:budgetwise/features/debts/domain/debt_overdue.dart';
import 'package:budgetwise/features/debts/presentation/debt_editor_sheet.dart';
import 'package:budgetwise/features/debts/presentation/debt_format.dart';
import 'package:budgetwise/features/debts/presentation/record_payment_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Detail view for one person debt.
///
/// Reached at `/debts/:debtId`. Shows the debt header (principal, paid,
/// remaining, due date with overdue state, status), the payment history
/// with edit/delete, and the close/reopen actions. Closing is allowed
/// with a remaining balance — the confirm dialog calls out the forgiven
/// remainder explicitly (see DECISIONS.md).
class DebtDetailScreen extends ConsumerWidget {
  /// Creates the detail screen for [debtId].
  const new({required this.debtId, super.key});

  /// The debt's id.
  final String debtId;

  void _openPayment(
    BuildContext context, {
    required Debt debt,
    DebtPayment? existing,
  }) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => RecordPaymentSheet(debt: debt, existing: existing),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.debtDeleteTitle),
        content: Text(l10n.debtDeleteBody),
        actions: [
          TextButton(
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          TextButton(
            key: const Key('confirmDeleteDebtButton'),
            child: Text(l10n.debtDelete),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      unawaited(ref.read(appHapticsProvider).destructive());
      await ref.read(debtsServiceProvider).deleteDebt(debtId);
      if (context.mounted) {
        context.pop();
      }
    }
  }

  Future<void> _confirmClose(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    int remainingMinor,
    String currencyCode,
  ) async {
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final remaining = formatMoney(
      Money(minorUnits: remainingMinor, currencyCode: currencyCode),
      locale: localeTag,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.debtCloseTitle),
        content: Text(
          remainingMinor == 0
              ? l10n.debtCloseBody
              : l10n.debtCloseBodyWithRemainder(remaining),
        ),
        actions: [
          TextButton(
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          TextButton(
            key: const Key('confirmCloseDebtButton'),
            child: Text(l10n.debtClose),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(debtsServiceProvider).closeDebt(debtId);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final detailAsync = ref.watch(debtDetailProvider(debtId));
    return detailAsync.when(
      data: (detail) {
        if (detail == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(l10n.debtLoadFailed)),
          );
        }
        final debt = detail.debt;
        final isOpen = debt.status == DebtStatus.open;
        return Scaffold(
          appBar: AppBar(
            title: Text(debt.counterparty, key: const Key('debtDetailTitle')),
            actions: [
              PopupMenuButton<String>(
                key: const Key('debtDetailMenu'),
                onSelected: (value) async {
                  final service = ref.read(debtsServiceProvider);
                  switch (value) {
                    case 'edit':
                      unawaited(
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => DebtEditorSheet(
                            debt: debt,
                            hasPayments: detail.payments.isNotEmpty,
                          ),
                        ),
                      );
                    case 'close':
                      await _confirmClose(
                        context,
                        ref,
                        l10n,
                        detail.remainingMinor,
                        debt.currencyCode,
                      );
                    case 'reopen':
                      await service.reopenDebt(debt.id);
                    case 'delete':
                      await _confirmDelete(context, ref, l10n);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    key: const Key('debtMenuEdit'),
                    value: 'edit',
                    child: Text(l10n.debtEdit),
                  ),
                  PopupMenuItem(
                    key: Key(isOpen ? 'debtMenuClose' : 'debtMenuReopen'),
                    value: isOpen ? 'close' : 'reopen',
                    child: Text(isOpen ? l10n.debtClose : l10n.debtReopen),
                  ),
                  PopupMenuItem(
                    key: const Key('debtMenuDelete'),
                    value: 'delete',
                    child: Text(l10n.debtDelete),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _HeaderCard(detail: detail),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.debtHistory,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              _HistorySection(
                payments: detail.payments,
                debt: debt,
                onEdit: (payment) =>
                    _openPayment(context, debt: debt, existing: payment),
              ),
            ],
          ),
          bottomNavigationBar: isOpen
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: FilledButton.icon(
                      key: const Key('recordPaymentButton'),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.debtRecordPayment),
                      onPressed: () => _openPayment(context, debt: debt),
                    ),
                  ),
                )
              : null,
        );
      },
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.debtLoadFailed)),
      ),
    );
  }
}

/// Header card: direction + status, principal / paid / remaining,
/// due date with the overdue state.
/// Payment history with a cap + "show more".
///
/// A long-lived debt can accumulate thousands of payment rows; building
/// them all eagerly inside the detail [ListView] would jank the screen,
/// so only the newest [_historyPageSize] rows render until the user asks
/// for more. The stream still watches the full history (cheap in SQLite;
/// the widget build is the cost being capped).
class _HistorySection extends StatefulWidget {
  const new({required this.payments, required this.debt, required this.onEdit});

  final List<DebtPayment> payments;
  final Debt debt;
  final void Function(DebtPayment payment) onEdit;

  @override
  State<_HistorySection> createState() => _HistorySectionState();
}

/// Initial (and incremental) history page size.
const int _historyPageSize = 50;

class _HistorySectionState extends State<_HistorySection> {
  int _visibleCount = _historyPageSize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final payments = widget.payments;
    if (payments.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_outlined,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  l10n.debtHistoryEmpty,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final visible = payments.take(_visibleCount).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final payment in visible)
          _PaymentRow(
            payment: payment,
            debt: widget.debt,
            onEdit: () => widget.onEdit(payment),
          ),
        if (payments.length > _visibleCount)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: OutlinedButton(
              key: const Key('debtHistoryShowMore'),
              onPressed: () =>
                  setState(() => _visibleCount += _historyPageSize),
              child: Text(l10n.debtHistoryShowMore),
            ),
          ),
      ],
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const new({required this.detail});

  final DebtDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final debt = detail.debt;
    final now = DateTime.now();
    final overdue = isDebtOverdue(debt, now: now);
    final isOpen = debt.status == DebtStatus.open;

    Widget row(String label, int minorUnits, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          MoneyText(
            minorUnits: minorUnits,
            currencyCode: debt.currencyCode,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer
                      .withValues(alpha: 0.5),
                  child: Icon(
                    debtDirectionIcon(debt.direction),
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        debtDirectionLabel(debt.direction, l10n),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        debtStatusLabel(debt.status, l10n),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isOpen
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (overdue)
                  Chip(
                    key: const Key('debtOverdueChip'),
                    label: Text(l10n.debtOverdue),
                    backgroundColor: theme.colorScheme.errorContainer,
                    labelStyle: TextStyle(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            row(l10n.debtOriginal, debt.amountMinor),
            row(l10n.debtPaid, detail.paidMinor),
            row(
              l10n.debtRemaining,
              detail.remainingMinor,
              color: overdue ? theme.colorScheme.error : null,
            ),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l10n.debtDueDate, style: theme.textTheme.bodyMedium),
                Text(
                  debtDueLabel(
                    debt: debt,
                    now: now,
                    l10n: l10n,
                    localeTag: localeTag,
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: overdue ? theme.colorScheme.error : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One payment row: amount, date, note, linked badge, edit/delete.
class _PaymentRow extends ConsumerWidget {
  const new({required this.payment, required this.debt, required this.onEdit});

  final DebtPayment payment;
  final Debt debt;
  final VoidCallback onEdit;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.debtDeletePaymentTitle),
        content: Text(l10n.debtDeletePaymentBody),
        actions: [
          TextButton(
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          TextButton(
            key: const Key('confirmDeletePaymentButton'),
            child: Text(l10n.debtDelete),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(debtsServiceProvider).deletePayment(payment.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final note = payment.note;

    return Card(
      child: ListTile(
        key: Key('paymentRow-${payment.id}'),
        leading: const CircleAvatar(child: Icon(Icons.payments_outlined)),
        title: MoneyText(
          minorUnits: payment.amountMinor,
          currencyCode: debt.currencyCode,
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DateFormat.yMd(localeTag).format(payment.date)),
            if (note != null && note.isNotEmpty) Text(note),
            if (payment.linkedTransactionId != null)
              Row(
                children: [
                  const Icon(Icons.link, size: 14),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    l10n.debtLinked,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: Key('editPayment-${payment.id}'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.debtEditPaymentTitle,
              onPressed: onEdit,
            ),
            IconButton(
              key: Key('deletePayment-${payment.id}'),
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.debtDelete,
              onPressed: () => _confirmDelete(context, ref, l10n),
            ),
          ],
        ),
      ),
    );
  }
}
