import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money_decimal.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/goals/data/goals_providers.dart';
import 'package:budgetwise/features/goals/data/goals_service.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// How many recent transactions the link picker offers.
const int contributionLinkPickerLimit = 30;

/// What the contribution sheet is doing.
enum ContributionMode {
  /// Adding money to the goal (positive entry).
  contribute,

  /// Taking money out of the goal (negative entry).
  withdraw,

  /// Editing an existing entry (keeps its sign).
  edit,
}

/// Add/edit sheet for one goal contribution or withdrawal.
///
/// The optional transaction link mirrors the service-side rules in the
/// UI: the linked transaction must not be soft-deleted and its currency
/// must match the goal's; withdrawals are capped at the saved total.
class ContributionSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  ///
  /// [existing] is non-null in edit mode. [savedMinor] is the goal's
  /// current saved total, used to cap withdrawals.
  const new({
    required this.goal,
    required this.mode,
    required this.savedMinor,
    super.key,
    this.existing,
  });

  /// The goal the entry belongs to.
  final Goal goal;

  /// Whether this is a contribution, a withdrawal, or an edit.
  final ContributionMode mode;

  /// The goal's current saved total (minor units).
  final int savedMinor;

  /// The entry being edited, or null in add mode.
  final GoalContribution? existing;

  @override
  ConsumerState<ContributionSheet> createState() => _ContributionSheetState();
}

class _ContributionSheetState extends ConsumerState<ContributionSheet> {
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  DateTime _date = DateTime.now();
  Transaction? _linked;
  bool _saving = false;
  String? _formError;

  int get _fractionDigits =>
      Currencies.of(widget.goal.currencyCode)?.fractionDigits ?? 2;

  bool get _isEdit => widget.mode == ContributionMode.edit;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _amountController = TextEditingController(
      text: existing == null
          ? ''
          : formatMinorUnits(existing.amountMinor.abs(), _fractionDigits),
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
    _date = existing?.date ?? DateTime.now();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // In edit mode with a link, resolve the linked transaction once.
    final linkedId = widget.existing?.linkedTransactionId;
    if (linkedId != null && _linked == null) {
      final transactions = ref.read(transactionsStreamProvider);
      if (transactions is AsyncData<List<Transaction>>) {
        for (final tx in transactions.value) {
          if (tx.id == linkedId) {
            _linked = tx;
          }
        }
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// Parses the amount field; null when invalid.
  int? _parsedAmount() {
    try {
      final minor = parseMinorUnits(
        _amountController.text.trim(),
        _fractionDigits,
      );
      return minor > 0 ? minor : null;
    } on FormatException {
      return null;
    }
  }

  /// Client-side validation mirroring the service rules.
  String? _validate(AppLocalizations l10n) {
    final amount = _parsedAmount();
    if (amount == null) {
      return l10n.goalAmountInvalid;
    }
    if (widget.mode == ContributionMode.withdraw) {
      // Same cap as the service: the saved total excluding this entry
      // when editing a withdrawal (its amountMinor is negative, so it
      // adds back), or the full saved total when adding.
      final cap = _isEdit
          ? widget.savedMinor + widget.existing!.amountMinor
          : widget.savedMinor;
      if (amount > cap) {
        return l10n.goalWithdrawTooMuch;
      }
    }
    final linked = _linked;
    if (linked != null && linked.currencyCode != widget.goal.currencyCode) {
      return l10n.goalLinkCurrencyMismatch;
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null) {
      setState(() {
        _date = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _pickTransaction(AppLocalizations l10n) async {
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    await showModalBottomSheet<void>(
      context: context,
      // Watched (not read once) so the list rebuilds when the
      // transactions stream emits after the sheet opens. A snapshot via
      // ref.read would stay stuck on the loading spinner when the
      // provider is still cold (same repair as the debts link picker).
      builder: (context) => Consumer(
        builder: (context, ref, _) => ref
            .watch(transactionsStreamProvider)
            .when(
              data: (transactions) {
                final recent = transactions
                    .where(
                      (tx) =>
                          tx.currencyCode == widget.goal.currencyCode &&
                          tx.deletedAt == null,
                    )
                    .take(contributionLinkPickerLimit)
                    .toList();
                return ListView(
                  shrinkWrap: true,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        l10n.goalPickTransactionTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    for (final tx in recent)
                      ListTile(
                        key: Key('goalLinkTx-${tx.id}'),
                        title: Text(
                          tx.payee?.isNotEmpty == true
                              ? tx.payee!
                              : (tx.note ?? tx.id),
                        ),
                        subtitle: Text(
                          DateFormat.yMd(localeTag).format(tx.occurredAt),
                        ),
                        trailing: MoneyText(
                          minorUnits: tx.amountMinor,
                          currencyCode: tx.currencyCode,
                        ),
                        selected: _linked?.id == tx.id,
                        onTap: () {
                          setState(() => _linked = tx);
                          Navigator.of(context).pop();
                        },
                      ),
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Center(child: Text(l10n.goalLoadFailed)),
              ),
            ),
      ),
    );
  }

  Future<void> _save(AppLocalizations l10n) async {
    final error = _validate(l10n);
    if (error != null) {
      setState(() => _formError = error);
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    final amountMinor = _parsedAmount()!;
    final signed = widget.mode == ContributionMode.withdraw
        ? -amountMinor
        : _isEdit && widget.existing!.amountMinor < 0
        ? -amountMinor
        : amountMinor;
    final note = _noteController.text.trim();
    final draft = ContributionDraft(
      goalId: widget.goal.id,
      amountMinor: signed,
      date: _date,
      note: note.isEmpty ? null : note,
      linkedTransactionId: _linked?.id,
    );
    try {
      final service = ref.read(goalsServiceProvider);
      if (_isEdit) {
        await service.updateContribution(widget.existing!.id, draft);
      } else {
        await service.addContribution(draft);
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on GoalValidationException {
      if (mounted) {
        setState(() {
          _saving = false;
          _formError = l10n.goalSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final title = switch (widget.mode) {
      ContributionMode.contribute => l10n.goalContributeTitle,
      ContributionMode.withdraw => l10n.goalWithdrawTitle,
      ContributionMode.edit => l10n.goalEditContributionTitle,
    };

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('contributionAmountField'),
              controller: _amountController,
              decoration: InputDecoration(
                labelText: l10n.goalAmount,
                errorText: _formError != null && _parsedAmount() == null
                    ? l10n.goalAmountInvalid
                    : null,
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            ListTile(
              key: const Key('contributionDateRow'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.goalDate),
              trailing: Text(
                DateFormat.yMd(localeTag).format(_date),
                style: theme.textTheme.bodyLarge,
              ),
              onTap: _pickDate,
            ),
            TextField(
              key: const Key('contributionNoteField'),
              controller: _noteController,
              decoration: InputDecoration(labelText: l10n.goalNote),
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: AppSpacing.md),
            _LinkedTransactionRow(
              linked: _linked,
              onPick: () => _pickTransaction(l10n),
              onUnlink: () => setState(() => _linked = null),
            ),
            if (_formError != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _formError!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              key: const Key('contributionSaveButton'),
              onPressed: _saving ? null : () => _save(l10n),
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.goalSave),
            ),
          ],
        ),
      ),
    );
  }
}

/// The linked-transaction row: pick, change, or unlink.
class _LinkedTransactionRow extends StatelessWidget {
  const new({
    required this.linked,
    required this.onPick,
    required this.onUnlink,
  });

  final Transaction? linked;
  final VoidCallback onPick;
  final VoidCallback onUnlink;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final tx = linked;
    if (tx == null) {
      return OutlinedButton.icon(
        key: const Key('goalLinkTransactionButton'),
        icon: const Icon(Icons.link),
        label: Text(l10n.goalLinkTransaction),
        onPressed: onPick,
      );
    }
    return Row(
      children: [
        Expanded(
          child: ListTile(
            key: const Key('goalLinkedTransactionRow'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.link),
            title: Text(
              tx.payee?.isNotEmpty == true ? tx.payee! : (tx.note ?? tx.id),
            ),
            subtitle: Text(DateFormat.yMd(localeTag).format(tx.occurredAt)),
            trailing: MoneyText(
              minorUnits: tx.amountMinor,
              currencyCode: tx.currencyCode,
              style: theme.textTheme.bodyMedium,
            ),
            onTap: onPick,
          ),
        ),
        TextButton(
          key: const Key('goalUnlinkTransactionButton'),
          onPressed: onUnlink,
          child: Text(l10n.goalUnlinkTransaction),
        ),
      ],
    );
  }
}
