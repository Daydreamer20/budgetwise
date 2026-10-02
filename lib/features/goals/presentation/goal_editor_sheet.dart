import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money_decimal.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/goals/data/goals_providers.dart';
import 'package:budgetwise/features/goals/data/goals_service.dart';
import 'package:budgetwise/features/goals/presentation/goal_format.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Add/edit sheet for one savings goal.
///
/// In add mode [goal] is null; in edit mode the form is prefilled.
/// The icon/color pickers follow the category-pack convention (icon
/// stored as a decimal codepoint string, color as `#RRGGBB`).
class GoalEditorSheet extends ConsumerStatefulWidget {
  /// Creates the editor; [goal] is null in add mode.
  const new({super.key, this.goal});

  /// The goal being edited, or null in add mode.
  final Goal? goal;

  @override
  ConsumerState<GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends ConsumerState<GoalEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late String _currencyCode;
  DateTime? _targetDate;
  String? _linkedAccountId;
  int? _iconCodePoint;
  String? _colorHex;
  bool _saving = false;
  String? _formError;

  int get _fractionDigits => Currencies.of(_currencyCode)?.fractionDigits ?? 2;

  @override
  void initState() {
    super.initState();
    final goal = widget.goal;
    _nameController = TextEditingController(text: goal?.name ?? '');
    _amountController = TextEditingController(
      text: goal == null
          ? ''
          : formatMinorUnits(
              goal.targetAmountMinor,
              Currencies.of(goal.currencyCode)?.fractionDigits ?? 2,
            ),
    );
    _currencyCode = goal?.currencyCode ?? 'USD';
    _targetDate = goal?.targetDate;
    _linkedAccountId = goal?.linkedAccountId;
    _iconCodePoint = goal == null ? null : int.tryParse(goal.icon ?? '');
    _colorHex = goal?.color;
  }

  bool _currencyInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // In add mode, default to the setup-wizard currency (once, before the
    // user can change it).
    if (widget.goal == null && !_currencyInitialized) {
      _currencyInitialized = true;
      final defaultCurrency = ref.read(defaultCurrencyProvider);
      if (defaultCurrency is AsyncData<String>) {
        _currencyCode = defaultCurrency.value;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  String? _validateName(AppLocalizations l10n) =>
      _nameController.text.trim().isEmpty ? l10n.goalNameRequired : null;

  String? _validateAmount(AppLocalizations l10n) {
    final text = _amountController.text.trim();
    if (text.isEmpty) {
      return l10n.goalAmountInvalid;
    }
    try {
      if (parseMinorUnits(text, _fractionDigits) <= 0) {
        return l10n.goalAmountInvalid;
      }
    } on FormatException {
      return l10n.goalAmountInvalid;
    }
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null) {
      setState(() {
        _targetDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _save(AppLocalizations l10n) async {
    final nameError = _validateName(l10n);
    final amountError = _validateAmount(l10n);
    if (nameError != null || amountError != null) {
      setState(() {
        _formError = nameError ?? amountError;
      });
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      final targetMinor = parseMinorUnits(
        _amountController.text.trim(),
        _fractionDigits,
      );
      final service = ref.read(goalsServiceProvider);
      if (widget.goal == null) {
        await service.createGoal(
          GoalDraft(
            name: _nameController.text.trim(),
            targetAmountMinor: targetMinor,
            currencyCode: _currencyCode,
            targetDate: _targetDate,
            linkedAccountId: _linkedAccountId,
            icon: _iconCodePoint?.toString(),
            color: _colorHex,
          ),
        );
      } else {
        await service.updateGoal(
          widget.goal!.id,
          GoalDraft(
            name: _nameController.text.trim(),
            targetAmountMinor: targetMinor,
            currencyCode: _currencyCode,
            targetDate: _targetDate,
            linkedAccountId: _linkedAccountId,
            icon: _iconCodePoint?.toString(),
            color: _colorHex,
          ),
        );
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
    final accountsAsync = ref.watch(accountsStreamProvider);
    final isEdit = widget.goal != null;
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
              isEdit ? l10n.goalEdit : l10n.goalNew,
              style: theme.textTheme.titleLarge,
              key: const Key('goalEditorTitle'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('goalNameField'),
              controller: _nameController,
              decoration: InputDecoration(
                labelText: l10n.goalName,
                errorText: _validateName(l10n),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('goalTargetAmountField'),
              controller: _amountController,
              decoration: InputDecoration(
                labelText: l10n.goalTargetAmount,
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
              onChanged: (code) => setState(() => _currencyCode = code),
            ),
            const SizedBox(height: AppSpacing.md),
            ListTile(
              key: const Key('goalTargetDateRow'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.goalTargetDate),
              trailing: Text(
                _targetDate == null
                    ? l10n.goalNoTargetDate
                    : DateFormat.yMd(localeTag).format(_targetDate!),
                style: theme.textTheme.bodyLarge,
              ),
              onTap: _pickDate,
            ),
            if (_targetDate != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('goalClearDateButton'),
                  onPressed: () => setState(() => _targetDate = null),
                  child: Text(l10n.goalClearDate),
                ),
              ),
            accountsAsync.when(
              data: (accounts) => _LinkedAccountRow(
                accounts: accounts,
                linkedAccountId: _linkedAccountId,
                onChanged: (id) => setState(() => _linkedAccountId = id),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.goalIcon, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categorySeedIcons.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.xs),
                itemBuilder: (context, index) {
                  final icon = categorySeedIcons[index];
                  final selected = _iconCodePoint == icon.codePoint;
                  return IconButton(
                    key: Key('goalIcon-$index'),
                    icon: Icon(icon),
                    // The button has no text child, so the tooltip doubles
                    // as the screen-reader label for the tap target.
                    tooltip: l10n.goalIconOption(index + 1),
                    color: selected ? theme.colorScheme.primary : null,
                    style: selected
                        ? IconButton.styleFrom(
                            backgroundColor: theme.colorScheme.primaryContainer,
                          )
                        : null,
                    onPressed: () =>
                        setState(() => _iconCodePoint = icon.codePoint),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.goalColor, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final hex in goalPresetColors)
                  // The swatch has no text child, so the tooltip doubles
                  // as the screen-reader label; 48dp meets the minimum
                  // touch-target size.
                  Tooltip(
                    message: l10n.goalColorOption(hex),
                    child: GestureDetector(
                      key: Key('goalColor-$hex'),
                      onTap: () => setState(() => _colorHex = hex),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Color(
                            0xFF000000 | int.parse(hex.substring(1), radix: 16),
                          ),
                          shape: BoxShape.circle,
                          border: _colorHex == hex
                              ? Border.all(
                                  color: theme.colorScheme.primary,
                                  width: 3,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
              ],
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
              key: const Key('goalSaveButton'),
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

/// Currency picker row (bottom-sheet style like the budget editor).
class _CurrencyRow extends StatelessWidget {
  const new({required this.currencyCode, required this.onChanged});

  final String currencyCode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListTile(
      key: const Key('goalCurrencyRow'),
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.goalCurrency),
      trailing: Text(
        Currencies.of(currencyCode)?.name ?? currencyCode,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      onTap: () async {
        final picked = await showModalBottomSheet<String>(
          context: context,
          builder: (context) => ListView(
            shrinkWrap: true,
            children: [
              for (final currency in Currencies.all)
                ListTile(
                  key: Key('goalCurrency-${currency.code}'),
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
      },
    );
  }
}

/// Linked-account picker row; null means "no linked account".
class _LinkedAccountRow extends StatelessWidget {
  const new({
    required this.accounts,
    required this.linkedAccountId,
    required this.onChanged,
  });

  final List<Account> accounts;
  final String? linkedAccountId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final linked = accounts.where((a) => a.id == linkedAccountId);
    return ListTile(
      key: const Key('goalLinkedAccountRow'),
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.goalLinkedAccount),
      trailing: Text(
        linked.isEmpty ? l10n.goalNoLinkedAccount : linked.first.name,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      onTap: () async {
        // The "none" sentinel is `''` so dismissing the sheet (null)
        // keeps the current selection instead of clearing it.
        final picked = await showModalBottomSheet<String>(
          context: context,
          builder: (context) => ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                key: const Key('goalLinkedAccountNone'),
                title: Text(l10n.goalNoLinkedAccount),
                onTap: () => Navigator.of(context).pop(''),
              ),
              for (final account in accounts)
                ListTile(
                  key: Key('goalLinkedAccount-${account.id}'),
                  title: Text(account.name),
                  selected: account.id == linkedAccountId,
                  onTap: () => Navigator.of(context).pop(account.id),
                ),
            ],
          ),
        );
        if (picked != null) {
          onChanged(picked.isEmpty ? null : picked);
        }
      },
    );
  }
}
