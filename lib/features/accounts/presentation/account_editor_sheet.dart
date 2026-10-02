import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/accounts/presentation/account_format.dart';
import 'package:budgetwise/features/import_export/presentation/statement_export.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Preset avatar colors (stored as `#RRGGBB`).
const List<String> _presetColors = [
  '#0B6E4F',
  '#2563EB',
  '#7C3AED',
  '#DB2777',
  '#EA580C',
  '#A16207',
  '#0891B2',
  '#475569',
];

/// Add/edit sheet for one account.
///
/// In add mode [account] is null; in edit mode the form is prefilled and a
/// delete action (with confirmation) is offered.
class AccountEditorSheet extends ConsumerStatefulWidget {
  /// Creates the sheet; null [account] means add mode.
  const new({this.account, super.key});

  /// The account being edited, or null when adding.
  final Account? account;

  @override
  ConsumerState<AccountEditorSheet> createState() => _AccountEditorSheetState();
}

class _AccountEditorSheetState extends ConsumerState<AccountEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _currencyController;
  late final TextEditingController _balanceController;
  late AccountType _type;
  late DateTime _openingDate;
  String? _colorHex;
  int? _iconIndex;

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    _nameController = TextEditingController(text: account?.name ?? '');
    _currencyController = TextEditingController(
      text: account?.currencyCode ?? '',
    );
    _balanceController = TextEditingController(
      text: account == null
          ? ''
          : Money(
              minorUnits: account.openingBalanceMinor,
              currencyCode: account.currencyCode,
            ).toMajorUnitsString(),
    );
    _type = account?.type ?? AccountType.cash;
    _openingDate = account?.openingDate ?? DateTime.now();
    _colorHex = account?.color;
    _iconIndex = int.tryParse(account?.icon ?? '');
    if (_iconIndex != null &&
        (_iconIndex! < 0 || _iconIndex! >= accountPresetIcons.length)) {
      _iconIndex = null;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currencyController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  String get _normalizedCurrency =>
      _currencyController.text.trim().toUpperCase();

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final dao = ref.read(accountsDaoProvider);
    final currencyCode = _normalizedCurrency;
    final balanceText = _balanceController.text.trim();
    final openingMinor = balanceText.isEmpty
        ? 0
        : Money.fromMajorUnits(balanceText, currencyCode).minorUnits;
    final name = _nameController.text.trim();
    final existing = widget.account;
    // Icons are stored by preset index; see [accountPresetIcons].
    final icon = _iconIndex?.toString();
    if (existing == null) {
      await dao.createAccount(
        name: name,
        type: _type,
        currencyCode: currencyCode,
        openingBalanceMinor: openingMinor,
        openingDate: _openingDate,
        color: _colorHex,
        icon: icon,
      );
    } else {
      await dao.updateAccount(
        existing.id,
        AccountsCompanion(
          name: Value(name),
          type: Value(_type),
          currencyCode: Value(currencyCode),
          openingBalanceMinor: Value(openingMinor),
          openingDate: Value(_openingDate),
          color: Value(_colorHex),
          icon: Value(icon),
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.accountsDeleteTitle),
        content: Text(l10n.accountsDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.accountsCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.accountsDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    unawaited(ref.read(appHapticsProvider).destructive());
    await ref.read(accountsDaoProvider).deleteAccount(widget.account!.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _openingDate,
      firstDate: DateTime(1970),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() => _openingDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final isEdit = widget.account != null;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? l10n.accountsEdit : l10n.accountsAdd,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (isEdit)
                    IconButton(
                      key: const Key('accountStatementExport'),
                      icon: const Icon(Icons.receipt_long_outlined),
                      tooltip: l10n.exportStatement,
                      onPressed: () => unawaited(
                        exportAccountStatement(
                          context: context,
                          ref: ref,
                          accountId: widget.account!.id,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('accountNameField'),
                controller: _nameController,
                decoration: InputDecoration(labelText: l10n.accountsName),
                textCapitalization: TextCapitalization.words,
                validator: (value) => value == null || value.trim().isEmpty
                    ? l10n.accountsNameRequired
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<AccountType>(
                initialValue: _type,
                decoration: InputDecoration(labelText: l10n.accountsType),
                items: [
                  for (final type in AccountType.values)
                    DropdownMenuItem(
                      value: type,
                      child: Text(accountTypeLabel(type, l10n)),
                    ),
                ],
                onChanged: (type) {
                  if (type != null) setState(() => _type = type);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      key: const Key('accountCurrencyField'),
                      controller: _currencyController,
                      decoration: InputDecoration(
                        labelText: l10n.accountsCurrency,
                        hintText: l10n.accountsCurrencyHint,
                      ),
                      textCapitalization: TextCapitalization.characters,
                      validator: (value) =>
                          Currencies.of((value ?? '').trim().toUpperCase()) ==
                              null
                          ? l10n.accountsCurrencyInvalid
                          : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      key: const Key('accountBalanceField'),
                      controller: _balanceController,
                      decoration: InputDecoration(
                        labelText: l10n.accountsOpeningBalance,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      validator: (value) {
                        final text = (value ?? '').trim();
                        if (text.isEmpty) return null;
                        final currency = Currencies.of(_normalizedCurrency);
                        if (currency == null) {
                          return l10n.accountsOpeningBalanceInvalid;
                        }
                        try {
                          Money.fromMajorUnits(text, currency.code);
                        } on FormatException {
                          return l10n.accountsOpeningBalanceInvalid;
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.accountsOpeningDate),
                trailing: Text(
                  DateFormat.yMd(localeTag).format(_openingDate),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                onTap: _pickDate,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.accountsColor,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final hex in _presetColors)
                    // The swatch has no text child, so the tooltip doubles
                    // as the screen-reader label; 48dp meets the minimum
                    // touch-target size.
                    Tooltip(
                      message: l10n.accountsColorOption(hex),
                      child: GestureDetector(
                        onTap: () => setState(() => _colorHex = hex),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _parseHex(hex),
                            shape: BoxShape.circle,
                            border: _colorHex == hex
                                ? Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    width: 3,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.accountsIcon,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (
                    var index = 0;
                    index < accountPresetIcons.length;
                    index++
                  )
                    // The icon alone does not describe the target, so the
                    // tooltip doubles as the screen-reader label; 48dp
                    // meets the minimum touch-target size.
                    Tooltip(
                      message: l10n.accountsIconOption(index + 1),
                      child: GestureDetector(
                        onTap: () => setState(() => _iconIndex = index),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _iconIndex == index
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest,
                          ),
                          child: Icon(accountPresetIcons[index], size: 22),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  if (isEdit)
                    TextButton.icon(
                      onPressed: _confirmDelete,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l10n.accountsDelete),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.accountsCancel),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: _save,
                    child: Text(l10n.accountsSave),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Parses a `#RRGGBB` hex string into an opaque [Color].
Color _parseHex(String hex) {
  final rgb = int.parse(hex.replaceFirst('#', ''), radix: 16);
  return Color(0xFF000000 | rgb);
}
