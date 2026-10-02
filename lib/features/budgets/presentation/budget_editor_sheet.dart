import 'dart:async';
import 'dart:convert';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money_decimal.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/budgets/data/budgets_providers.dart';
import 'package:budgetwise/features/budgets/presentation/budget_format.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// One allocation row of the editor: a picked category plus an amount
/// field. Controllers are owned by the sheet state.
class _AllocationRow {
  new({required String amountText, this.categoryId})
    : amountController = TextEditingController(text: amountText);

  String? categoryId;
  final TextEditingController amountController;

  void dispose() => amountController.dispose();
}

/// Add/edit sheet for one budget.
///
/// Add mode ([view] and [template] null): blank form with sane defaults
/// (monthly period anchored today, overall scope, default currency).
/// Edit mode ([view] set): prefilled from [view]. Template mode
/// ([template] set): add mode prefilled from a [BudgetDraft] — the
/// "Use as template" flow for one-time budgets. All writes go through
/// [BudgetService] (validated, one DB transaction); service rejections
/// surface as [AppLocalizations] `budgetSaveFailed`.
class BudgetEditorSheet extends ConsumerStatefulWidget {
  /// Creates the sheet; null [view] means add mode.
  ///
  /// [view] and [template] are mutually exclusive.
  const new({this.view, this.template, super.key})
    : assert(
        view == null || template == null,
        'view and template are exclusive',
      );

  /// The budget being edited with its allocations, or null when adding.
  final BudgetView? view;

  /// A draft to prefill the add form with, or null for a blank form.
  final BudgetDraft? template;

  @override
  ConsumerState<BudgetEditorSheet> createState() => _BudgetEditorSheetState();
}

class _BudgetEditorSheetState extends ConsumerState<BudgetEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _thresholdController;
  final List<_AllocationRow> _allocationRows = [];

  late String _currencyCode;
  bool _currencyTouched = false;
  late BudgetPeriodType _periodType;
  late DateTime _anchorDate;
  DateTime? _customEndDate;
  late int _monthStartDay;
  bool _useGlobalMonthDay = true;
  late BudgetScope _scope;
  late bool _rollover;
  String? _formError;

  @override
  void initState() {
    super.initState();
    // Template mode prefills from the draft; edit mode from the view;
    // add mode starts blank.
    final template = widget.template;
    final budget = widget.view?.budget;
    _currencyCode = template?.currencyCode ?? budget?.currencyCode ?? 'USD';
    final digits = Currencies.of(_currencyCode)?.fractionDigits ?? 2;
    _nameController = TextEditingController(
      text: template?.name ?? budget?.name ?? '',
    );
    final amountMinor = template?.amountMinor ?? budget?.amountMinor;
    _amountController = TextEditingController(
      text: amountMinor == null ? '' : formatMinorUnits(amountMinor, digits),
    );
    _thresholdController = TextEditingController(
      text: _firstThreshold(
        template?.alertThresholds,
        budget?.alertThresholdsJson,
      ),
    );
    _periodType =
        template?.periodType ?? budget?.periodType ?? BudgetPeriodType.monthly;
    _anchorDate = template != null
        ? dateOnly(template.anchorStartDate)
        : budget == null
        ? dateOnly(DateTime.now())
        : dateOnly(budget.anchorStartDate);
    final templateEnd = template?.customEndDate;
    _customEndDate = template != null
        ? (templateEnd == null ? null : dateOnly(templateEnd))
        : budget?.customEndDate == null
        ? null
        : dateOnly(budget!.customEndDate!);
    final monthStartDay = template?.monthStartDay ?? budget?.monthStartDay;
    _monthStartDay = monthStartDay ?? 1;
    _useGlobalMonthDay = monthStartDay == null;
    _scope = template?.scope ?? budget?.scope ?? BudgetScope.overall;
    _rollover = template?.rolloverEnabled ?? budget?.rolloverEnabled ?? false;
    if (template != null) {
      for (final allocation in template.allocations) {
        _allocationRows.add(
          _AllocationRow(
            categoryId: allocation.categoryId,
            amountText: formatMinorUnits(allocation.allocatedMinor, digits),
          ),
        );
      }
    } else {
      final view = widget.view;
      if (view != null && budget!.scope != BudgetScope.overall) {
        for (final entry in view.allocations) {
          _allocationRows.add(
            _AllocationRow(
              categoryId: entry.allocation.categoryId,
              amountText: formatMinorUnits(
                entry.allocation.allocatedMinor,
                digits,
              ),
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _thresholdController.dispose();
    for (final row in _allocationRows) {
      row.dispose();
    }
    super.dispose();
  }

  /// First alert threshold of the template draft or the stored JSON
  /// array, or '' when none.
  static String _firstThreshold(List<String>? thresholds, String? json) {
    if (thresholds != null && thresholds.isNotEmpty) {
      return thresholds.first;
    }
    if (json == null) return '';
    try {
      final decoded = jsonDecode(json);
      if (decoded is List && decoded.isNotEmpty) {
        return decoded.first.toString();
      }
    } on FormatException {
      // Corrupt JSON: treat as unset rather than crashing the editor.
    }
    return '';
  }

  int get _fractionDigits => Currencies.of(_currencyCode)?.fractionDigits ?? 2;

  Future<void> _pickDate({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) {
      setState(() {
        onPicked(dateOnly(picked));
        _formError = null;
      });
    }
  }

  Future<void> _pickCurrency() async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.budgetCurrency),
        children: [
          for (final currency in Currencies.all)
            SimpleDialogOption(
              key: Key('budgetCurrencyOption-${currency.code}'),
              onPressed: () => Navigator.of(dialogContext).pop(currency.code),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    child: Text(
                      currency.symbol,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(currency.code),
                        Text(
                          currency.name,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (currency.code == _currencyCode)
                    Icon(
                      Icons.check,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked != null) {
      setState(() {
        _currencyCode = picked;
        _currencyTouched = true;
        _formError = null;
      });
    }
  }

  /// Grouped expense-category picker; [excludeIds] hides already-picked
  /// categories for group scopes.
  Future<void> _pickCategory({
    required List<Category> categories,
    required Set<String> excludeIds,
    required ValueChanged<String> onPicked,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final parents = categories
        .where((c) => c.parentId == null && !excludeIds.contains(c.id))
        .toList();
    final childrenOf = <String, List<Category>>{};
    for (final category in categories) {
      final parentId = category.parentId;
      if (parentId != null && !excludeIds.contains(category.id)) {
        childrenOf.putIfAbsent(parentId, () => []).add(category);
      }
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.budgetSelectCategory),
        children: [
          for (final parent in parents) ...[
            SimpleDialogOption(
              key: Key('budgetCategoryOption-${parent.id}'),
              onPressed: () => Navigator.of(dialogContext).pop(parent.id),
              child: Row(
                children: [
                  Icon(categoryIconData(parent), size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      parent.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            for (final child in childrenOf[parent.id] ?? <Category>[])
              SimpleDialogOption(
                key: Key('budgetCategoryOption-${child.id}'),
                onPressed: () => Navigator.of(dialogContext).pop(child.id),
                child: Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.lg),
                  child: Row(
                    children: [
                      Icon(categoryIconData(child), size: 20),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: Text(child.name)),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
    if (picked != null) {
      setState(() {
        onPicked(picked);
        _formError = null;
      });
    }
  }

  void _setScope(BudgetScope scope) {
    setState(() {
      _scope = scope;
      _formError = null;
      if (scope == BudgetScope.overall) {
        for (final row in _allocationRows) {
          row.dispose();
        }
        _allocationRows.clear();
      } else if (_allocationRows.isEmpty) {
        _allocationRows.add(_AllocationRow(amountText: ''));
      } else if (scope == BudgetScope.category && _allocationRows.length > 1) {
        for (final row in _allocationRows.skip(1)) {
          row.dispose();
        }
        _allocationRows.removeRange(1, _allocationRows.length);
      }
    });
  }

  /// Validates the form; returns a localized error or null when valid.
  /// Mirrors [BudgetService]'s rules so rejections are caught here.
  String? _validate(AppLocalizations l10n) {
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) return l10n.budgetAmountRequired;
    try {
      if (parseMinorUnits(amountText, _fractionDigits) <= 0) {
        return l10n.budgetAmountRequired;
      }
    } on FormatException {
      return l10n.budgetAmountInvalid;
    }
    if (_periodType == BudgetPeriodType.custom) {
      final end = _customEndDate;
      // One-time budgets need an explicit range: end strictly after start.
      if (end == null || !dateOnly(end).isAfter(_anchorDate)) {
        return l10n.budgetEndBeforeStart;
      }
    }
    if (_scope != BudgetScope.overall) {
      if (_allocationRows.isEmpty) return l10n.budgetAllocationsRequired;
      for (final row in _allocationRows) {
        if (row.categoryId == null) return l10n.budgetCategoryRequired;
        final text = row.amountController.text.trim();
        if (text.isEmpty) return l10n.budgetAmountRequired;
        try {
          if (parseMinorUnits(text, _fractionDigits) <= 0) {
            return l10n.budgetAmountRequired;
          }
        } on FormatException {
          return l10n.budgetAmountInvalid;
        }
      }
    }
    final thresholdText = _thresholdController.text.trim();
    if (thresholdText.isNotEmpty &&
        !BudgetService.isValidAlertThreshold(thresholdText)) {
      return l10n.budgetAlertThresholdInvalid;
    }
    return null;
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final error = _validate(l10n);
    if (error != null) {
      setState(() => _formError = error);
      return;
    }
    final amountMinor = parseMinorUnits(
      _amountController.text.trim(),
      _fractionDigits,
    );
    final thresholdText = _thresholdController.text.trim();
    final name = _nameController.text.trim();
    final draft = BudgetDraft(
      name: name.isEmpty ? null : name,
      scope: _scope,
      amountMinor: amountMinor,
      currencyCode: _currencyCode,
      periodType: _periodType,
      anchorStartDate: _anchorDate,
      customEndDate: _periodType == BudgetPeriodType.custom
          ? dateOnly(_customEndDate!)
          : null,
      monthStartDay:
          _periodType == BudgetPeriodType.monthly && !_useGlobalMonthDay
          ? _monthStartDay
          : null,
      rolloverEnabled: _rollover,
      alertThresholds: thresholdText.isEmpty ? null : [thresholdText],
      allocations: [
        for (final row in _allocationRows)
          BudgetAllocationDraft(
            categoryId: row.categoryId!,
            allocatedMinor: parseMinorUnits(
              row.amountController.text.trim(),
              _fractionDigits,
            ),
          ),
      ],
    );
    try {
      final service = ref.read(budgetServiceProvider);
      final existing = widget.view;
      if (existing == null) {
        await service.createBudget(draft);
      } else {
        await service.updateBudget(existing.budget.id, draft);
      }
    } on BudgetValidationException {
      // Defensive: _validate mirrors the service's rules, so this only
      // fires if data changed between validation and save.
      if (mounted) setState(() => _formError = l10n.budgetSaveFailed);
      return;
    }
    unawaited(ref.read(appHapticsProvider).success());
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final isEdit = widget.view != null;
    // Adopt the default currency / month-start day until the user picks
    // their own (add mode only).
    if (!isEdit && !_currencyTouched) {
      final fallback = ref.watch(defaultCurrencyProvider).value;
      if (fallback != null) _currencyCode = fallback;
    }
    final globalMonthDay = ref.watch(monthStartDayProvider).value ?? 1;
    final categories =
        ref.watch(categoriesStreamProvider(CategoryKind.expense)).value ??
        const <Category>[];
    final categoriesById = {for (final c in categories) c.id: c};

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isEdit ? l10n.budgetEdit : l10n.budgetAdd,
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('budgetNameField'),
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: l10n.budgetName,
                  hintText: l10n.budgetNameHint,
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      key: const Key('budgetAmountField'),
                      controller: _amountController,
                      decoration: InputDecoration(labelText: l10n.budgetAmount),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      key: const Key('budgetCurrencyPicker'),
                      onPressed: _pickCurrency,
                      child: Text(_currencyCode),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(l10n.budgetPeriod, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<BudgetPeriodType>(
                key: const Key('budgetPeriodType'),
                segments: [
                  for (final type in BudgetPeriodType.values)
                    ButtonSegment(
                      value: type,
                      label: Text(budgetPeriodTypeLabel(type, l10n)),
                    ),
                ],
                selected: {_periodType},
                onSelectionChanged: (selected) => setState(() {
                  _periodType = selected.first;
                  _formError = null;
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                key: const Key('budgetStartDateRow'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.budgetStartDate),
                subtitle: _periodType == BudgetPeriodType.monthly
                    ? Text(l10n.budgetMonthlyAnchorHint)
                    : _periodType == BudgetPeriodType.weekly
                    ? Text(l10n.budgetWeeklyAnchorHint)
                    : Text(l10n.budgetOneTimeAnchorHint),
                trailing: Text(
                  DateFormat.yMd(localeTag).format(_anchorDate),
                  style: theme.textTheme.bodyLarge,
                ),
                onTap: () => _pickDate(
                  initial: _anchorDate,
                  onPicked: (date) => _anchorDate = date,
                ),
              ),
              if (_periodType == BudgetPeriodType.custom)
                ListTile(
                  key: const Key('budgetEndDateRow'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.budgetEndDate),
                  trailing: Text(
                    _customEndDate == null
                        ? l10n.budgetEndDate
                        : DateFormat.yMd(localeTag).format(_customEndDate!),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: _customEndDate == null
                          ? theme.colorScheme.onSurfaceVariant
                          : null,
                    ),
                  ),
                  onTap: () => _pickDate(
                    initial: _customEndDate ?? _anchorDate,
                    onPicked: (date) => _customEndDate = date,
                  ),
                ),
              if (_periodType == BudgetPeriodType.monthly) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.budgetMonthStartDay,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    IconButton(
                      key: const Key('budgetMonthDayMinus'),
                      icon: const Icon(Icons.remove_circle_outline),
                      tooltip: l10n.stepperDecrease,
                      onPressed: _useGlobalMonthDay || _monthStartDay <= 1
                          ? null
                          : () => setState(() => _monthStartDay--),
                    ),
                    Text(
                      _useGlobalMonthDay
                          ? globalMonthDay.toString()
                          : _monthStartDay.toString(),
                      key: const Key('budgetMonthDayValue'),
                      style: theme.textTheme.titleMedium,
                    ),
                    IconButton(
                      key: const Key('budgetMonthDayPlus'),
                      icon: const Icon(Icons.add_circle_outline),
                      tooltip: l10n.stepperIncrease,
                      onPressed: _useGlobalMonthDay || _monthStartDay >= 31
                          ? null
                          : () => setState(() => _monthStartDay++),
                    ),
                  ],
                ),
                SwitchListTile(
                  key: const Key('budgetUseGlobalMonthDay'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.budgetUseGlobalMonthDay),
                  value: _useGlobalMonthDay,
                  onChanged: (value) => setState(() {
                    _useGlobalMonthDay = value;
                    if (!value) _monthStartDay = globalMonthDay;
                  }),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.budgetScope, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<BudgetScope>(
                key: const Key('budgetScope'),
                segments: [
                  for (final scope in BudgetScope.values)
                    ButtonSegment(
                      value: scope,
                      label: Text(budgetScopeLabel(scope, l10n)),
                    ),
                ],
                selected: {_scope},
                onSelectionChanged: (selected) => _setScope(selected.first),
              ),
              if (_scope != BudgetScope.overall) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(l10n.budgetAllocations, style: theme.textTheme.titleSmall),
                for (var i = 0; i < _allocationRows.length; i++)
                  _AllocationEditorRow(
                    key: ValueKey('budgetAllocationRow-$i'),
                    index: i,
                    row: _allocationRows[i],
                    categoryName:
                        categoriesById[_allocationRows[i].categoryId]?.name,
                    canRemove: _scope == BudgetScope.group,
                    onPickCategory: () => _pickCategory(
                      categories: categories,
                      excludeIds: {
                        for (final r in _allocationRows)
                          if (r.categoryId != null) r.categoryId!,
                      },
                      onPicked: (id) => _allocationRows[i].categoryId = id,
                    ),
                    onRemove: () => setState(() {
                      _allocationRows[i].dispose();
                      _allocationRows.removeAt(i);
                    }),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('budgetAddAllocation'),
                    onPressed: _scope == BudgetScope.group
                        ? () => setState(
                            () => _allocationRows.add(
                              _AllocationRow(amountText: ''),
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.budgetAddAllocation),
                  ),
                ),
              ],
              SwitchListTile(
                key: const Key('budgetRollover'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.budgetRollover),
                subtitle: Text(l10n.budgetRolloverBody),
                value: _rollover,
                onChanged: (value) => setState(() => _rollover = value),
              ),
              TextField(
                key: const Key('budgetAlertThresholdField'),
                controller: _thresholdController,
                decoration: InputDecoration(
                  labelText: l10n.budgetAlertThreshold,
                  hintText: l10n.budgetAlertThresholdHint,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              if (_formError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _formError!,
                  key: const Key('budgetFormError'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.budgetCancel),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    key: const Key('budgetSaveButton'),
                    onPressed: _save,
                    child: Text(l10n.budgetSave),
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

/// One allocation row: category picker button + amount field + remove.
class _AllocationEditorRow extends StatelessWidget {
  const new({
    required this.index,
    required this.row,
    required this.categoryName,
    required this.canRemove,
    required this.onPickCategory,
    required this.onRemove,
    super.key,
  });

  final int index;
  final _AllocationRow row;
  final String? categoryName;
  final bool canRemove;
  final VoidCallback onPickCategory;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: OutlinedButton(
              key: Key('budgetAllocationCategory-$index'),
              onPressed: onPickCategory,
              child: Text(categoryName ?? l10n.budgetSelectCategory),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 2,
            child: TextField(
              key: Key('budgetAllocationAmount-$index'),
              controller: row.amountController,
              decoration: InputDecoration(labelText: l10n.budgetAmount),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ),
          if (canRemove)
            IconButton(
              key: Key('budgetAllocationRemove-$index'),
              icon: const Icon(Icons.remove_circle_outline),
              tooltip: l10n.budgetRemoveAllocation,
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}
