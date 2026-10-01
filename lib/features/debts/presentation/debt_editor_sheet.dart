import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money_decimal.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/debts/data/debts_providers.dart';
import 'package:budgetwise/features/debts/data/debts_service.dart';
import 'package:budgetwise/features/debts/presentation/debt_format.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Add/edit sheet for one person debt.
///
/// In add mode [debt] is null; in edit mode the form is prefilled.
/// The currency is immutable once the debt has payments (the service
/// enforces it) — the currency row is disabled in that case.
class DebtEditorSheet extends ConsumerStatefulWidget {
  /// Creates the editor; [debt] is null in add mode.
  const new({super.key, this.debt, this.hasPayments = false});

  /// The debt being edited, or null in add mode.
  final Debt? debt;

  /// Whether the debt already has payments (currency then locked).
  final bool hasPayments;

  @override
  ConsumerState<DebtEditorSheet> createState() => _DebtEditorSheetState();
}

class _DebtEditorSheetState extends ConsumerState<DebtEditorSheet> {
  late final TextEditingController _counterpartyController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late DebtDirection _direction;
  late String _currencyCode;
  late DateTime _date;
  DateTime? _dueDate;
  bool _saving = false;
  String? _formError;

  int get _fractionDigits => Currencies.of(_currencyCode)?.fractionDigits ?? 2;

  @override
  void initState() {
    super.initState();
    final debt = widget.debt;
    _counterpartyController = TextEditingController(
      text: debt?.counterparty ?? '',
    );
    _amountController = TextEditingController(
      text: debt == null
          ? ''
          : formatMinorUnits(
              debt.amountMinor,
              Currencies.of(debt.currencyCode)?.fractionDigits ?? 2,
            ),
    );
    _noteController = TextEditingController(text: debt?.note ?? '');
    _direction = debt?.direction ?? DebtDirection.lent;
    _currencyCode = debt?.currencyCode ?? 'USD';
    final debtDate = debt?.date;
    _date = debtDate == null
        ? DateTime.now()
        : DateTime(debtDate.year, debtDate.month, debtDate.day);
    final debtDue = debt?.dueDate;
    _dueDate = debtDue == null
        ? null
        : DateTime(debtDue.year, debtDue.month, debtDue.day);
  }

  bool _currencyInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // In add mode, default to the setup-wizard currency (once, before the
    // user can change it).
    if (widget.debt == null && !_currencyInitialized) {
      _currencyInitialized = true;
      final defaultCurrency = ref.read(defaultCurrencyProvider);
      if (defaultCurrency is AsyncData<String>) {
        _currencyCode = defaultCurrency.value;
      }
    }
  }

  @override
  void dispose() {
    _counterpartyController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String? _validateCounterparty(AppLocalizations l10n) =>
      _counterpartyController.text.trim().isEmpty
      ? l10n.debtCounterpartyRequired
      : null;

  String? _validateAmount(AppLocalizations l10n) {
    final text = _amountController.text.trim();
    if (text.isEmpty) {
      return l10n.debtAmountInvalid;
    }
    try {
      if (parseMinorUnits(text, _fractionDigits) <= 0) {
        return l10n.debtAmountInvalid;
      }
    } on FormatException {
      return l10n.debtAmountInvalid;
    }
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null) {
      setState(() {
        _date = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? _date,
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null) {
      setState(() {
        _dueDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _save(AppLocalizations l10n) async {
    final counterpartyError = _validateCounterparty(l10n);
    final amountError = _validateAmount(l10n);
    if (counterpartyError != null || amountError != null) {
      setState(() {
        _formError = counterpartyError ?? amountError;
      });
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      final amountMinor = parseMinorUnits(
        _amountController.text.trim(),
        _fractionDigits,
      );
      final note = _noteController.text.trim();
      final draft = DebtDraft(
        direction: _direction,
        counterparty: _counterpartyController.text.trim(),
        amountMinor: amountMinor,
        currencyCode: _currencyCode,
        date: _date,
        dueDate: _dueDate,
        note: note.isEmpty ? null : note,
      );
      final service = ref.read(debtsServiceProvider);
      if (widget.debt == null) {
        await service.createDebt(draft);
      } else {
        await service.updateDebt(widget.debt!.id, draft);
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on DebtValidationException {
      if (mounted) {
        setState(() {
          _saving = false;
          _formError = l10n.debtSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final isEdit = widget.debt != null;
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEdit ? l10n.debtEdit : l10n.debtNew,
              style: theme.textTheme.titleLarge,
              key: const Key('debtEditorTitle'),
            ),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<DebtDirection>(
              key: const Key('debtDirectionSegmented'),
              segments: [
                ButtonSegment(
                  value: DebtDirection.lent,
                  label: Text(l10n.debtLent),
                  icon: Icon(debtDirectionIcon(DebtDirection.lent)),
                ),
                ButtonSegment(
                  value: DebtDirection.borrowed,
                  label: Text(l10n.debtBorrowed),
                  icon: Icon(debtDirectionIcon(DebtDirection.borrowed)),
                ),
              ],
              selected: {_direction},
              onSelectionChanged: (selected) =>
                  setState(() => _direction = selected.first),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('debtCounterpartyField'),
              controller: _counterpartyController,
              decoration: InputDecoration(
                labelText: l10n.debtCounterparty,
                errorText: _validateCounterparty(l10n),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('debtAmountField'),
              controller: _amountController,
              decoration: InputDecoration(
                labelText: l10n.debtAmount,
                errorText: _validateAmount(l10n),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: AppSpacing.md),
            _CurrencyRow(
              currencyCode: _currencyCode,
              enabled: !(isEdit && widget.hasPayments),
              onChanged: (code) => setState(() => _currencyCode = code),
            ),
            ListTile(
              key: const Key('debtDateRow'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.debtDate),
              trailing: Text(
                DateFormat.yMd(localeTag).format(_date),
                style: theme.textTheme.bodyLarge,
              ),
              onTap: _pickDate,
            ),
            ListTile(
              key: const Key('debtDueDateRow'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.debtDueDate),
              trailing: Text(
                _dueDate == null
                    ? l10n.debtNoDueDate
                    : DateFormat.yMd(localeTag).format(_dueDate!),
                style: theme.textTheme.bodyLarge,
              ),
              onTap: _pickDueDate,
            ),
            if (_dueDate != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('debtClearDueDateButton'),
                  onPressed: () => setState(() => _dueDate = null),
                  child: Text(l10n.debtClearDueDate),
                ),
              ),
            TextField(
              key: const Key('debtNoteField'),
              controller: _noteController,
              decoration: InputDecoration(labelText: l10n.debtNote),
              textInputAction: TextInputAction.done,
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
              key: const Key('debtSaveButton'),
              onPressed: _saving ? null : () => _save(l10n),
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.debtSave),
            ),
          ],
        ),
      ),
    );
  }
}

/// Currency picker row; disabled when the debt already has payments
/// (the service forbids the currency change then).
class _CurrencyRow extends StatelessWidget {
  const new({
    required this.currencyCode,
    required this.enabled,
    required this.onChanged,
  });

  final String currencyCode;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListTile(
      key: const Key('debtCurrencyRow'),
      contentPadding: EdgeInsets.zero,
      enabled: enabled,
      title: Text(l10n.debtCurrency),
      trailing: Text(
        Currencies.of(currencyCode)?.name ?? currencyCode,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      onTap: enabled
          ? () async {
              final picked = await showModalBottomSheet<String>(
                context: context,
                builder: (context) => ListView(
                  shrinkWrap: true,
                  children: [
                    for (final currency in Currencies.all)
                      ListTile(
                        key: Key('debtCurrency-${currency.code}'),
                        title: Text(currency.code),
                        subtitle: Text(currency.name),
                        selected: currency.code == currencyCode,
                        onTap: () => Navigator.of(context).pop(currency.code),
                      ),
                  ],
                ),
              );
              if (picked != null) {
                onChanged(picked);
              }
            }
          : null,
    );
  }
}
