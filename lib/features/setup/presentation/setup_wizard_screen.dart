import 'dart:async';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/accounts/presentation/account_format.dart';
import 'package:budgetwise/features/demo/presentation/demo_entry.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// First-launch setup wizard (Phase 1, Task 8).
///
/// Four steps: currency → month-start day → first account → category pack.
/// On completion the settings are persisted, categories are seeded (unless
/// the user chose the empty pack), the first account is created and the
/// `setupCompleted` flag is set — all inside one database transaction.
/// The router redirect then moves the user to the dashboard.
class SetupWizardScreen extends ConsumerStatefulWidget {
  /// Creates the setup wizard.
  const new({super.key});

  @override
  ConsumerState<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends ConsumerState<SetupWizardScreen> {
  static const int totalSteps = 4;

  int _step = 0;
  String _currencyCode = 'USD';
  String _currencyQuery = '';
  int _monthStartDay = 1;
  final _accountFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController();
  AccountType _accountType = AccountType.cash;
  bool _useDefaultPack = true;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  void _next() {
    if (_step == 2 && !(_accountFormKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_step < totalSteps - 1) {
      setState(() => _step++);
    } else {
      unawaited(_finish());
    }
  }

  void _back() {
    if (_step > 0) setState(() => _step--);
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final settings = ref.read(setupSettingsProvider);
      final seedService = ref.read(seedServiceProvider);
      final currencyCode = _currencyCode;
      final name = _nameController.text.trim();
      final balanceText = _balanceController.text.trim();
      final openingMinor = balanceText.isEmpty
          ? 0
          : Money.fromMajorUnits(balanceText, currencyCode).minorUnits;
      await db.transaction(() async {
        await settings.setDefaultCurrency(currencyCode);
        await settings.setMonthStartDay(_monthStartDay);
        if (_useDefaultPack) {
          await seedService.seedDefaultsIfNeeded();
        }
        await db.accountsDao.createAccount(
          name: name,
          type: _accountType,
          currencyCode: currencyCode,
          openingBalanceMinor: openingMinor,
        );
        await settings.setSetupComplete();
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    // Navigation is handled by the router redirect once the
    // setup-complete flag reaches the watched provider.
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.setupTitle),
        automaticallyImplyLeading: false,
        leading: _step > 0
            ? IconButton(
                key: const Key('setupBack'),
                tooltip: l10n.setupBack,
                icon: const Icon(Icons.arrow_back),
                onPressed: _saving ? null : _back,
              )
            : null,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Text(l10n.setupStepOf(_step + 1, totalSteps)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: LinearProgressIndicator(value: (_step + 1) / totalSteps),
            ),
            Expanded(child: _buildStep(l10n)),
            _buildBottomBar(l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(AppLocalizations l10n) {
    switch (_step) {
      case 0:
        return _currencyStep(l10n);
      case 1:
        return _monthDayStep(l10n);
      case 2:
        return _accountStep(l10n);
      default:
        return _packStep(l10n);
    }
  }

  Widget _buildBottomBar(AppLocalizations l10n) {
    final isLast = _step == totalSteps - 1;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (_step > 0)
                TextButton(
                  onPressed: _saving ? null : _back,
                  child: Text(l10n.setupBack),
                ),
              const Spacer(),
              FilledButton(
                key: Key(isLast ? 'setupGetStarted' : 'setupContinue'),
                onPressed: _saving ? null : _next,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(isLast ? l10n.setupGetStarted : l10n.setupContinue),
              ),
            ],
          ),
          // Kept out of the way: a quiet link for the curious, visible
          // only on the first step. Entering demo mode never touches the
          // real database.
          if (_step == 0)
            TextButton(
              key: const Key('setupExploreDemo'),
              onPressed: _saving ? null : () => enterDemoMode(context, ref),
              child: Text(l10n.setupExploreDemo),
            ),
        ],
      ),
    );
  }

  Widget _currencyStep(AppLocalizations l10n) {
    final query = _currencyQuery.trim().toLowerCase();
    final matches = Currencies.all
        .where(
          (currency) =>
              query.isEmpty ||
              currency.code.toLowerCase().contains(query) ||
              currency.name.toLowerCase().contains(query),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.setupCurrencyTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.setupCurrencyBody),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('setupCurrencySearch'),
                decoration: InputDecoration(
                  hintText: l10n.setupCurrencySearch,
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _currencyQuery = value),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            key: const Key('setupCurrencyList'),
            itemCount: matches.length,
            itemBuilder: (context, index) {
              final currency = matches[index];
              final selected = currency.code == _currencyCode;
              return ListTile(
                key: Key('setupCurrency-${currency.code}'),
                leading: Text(
                  currency.symbol,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                title: Text(currency.code),
                subtitle: Text(currency.name),
                trailing: selected
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                selected: selected,
                onTap: () => setState(() => _currencyCode = currency.code),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _monthDayStep(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.setupMonthDayTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(l10n.setupMonthDayBody),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const Key('setupMonthDayMinus'),
                icon: const Icon(Icons.remove_circle_outline),
                tooltip: l10n.stepperDecrease,
                onPressed: _monthStartDay > 1
                    ? () => setState(() => _monthStartDay--)
                    : null,
              ),
              SizedBox(
                width: 96,
                child: Text(
                  _monthStartDay.toString(),
                  key: const Key('setupMonthDayValue'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall,
                ),
              ),
              IconButton(
                key: const Key('setupMonthDayPlus'),
                icon: const Icon(Icons.add_circle_outline),
                tooltip: l10n.stepperIncrease,
                onPressed: _monthStartDay < 31
                    ? () => setState(() => _monthStartDay++)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Center(child: Text(l10n.setupMonthDaySummary(_monthStartDay))),
        ],
      ),
    );
  }

  Widget _accountStep(AppLocalizations l10n) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Form(
        key: _accountFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.setupAccountTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.setupAccountBody),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              key: const Key('setupAccountNameField'),
              controller: _nameController,
              decoration: InputDecoration(labelText: l10n.accountsName),
              textCapitalization: TextCapitalization.words,
              validator: (value) => value == null || value.trim().isEmpty
                  ? l10n.accountsNameRequired
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<AccountType>(
              key: const Key('setupAccountTypeField'),
              initialValue: _accountType,
              decoration: InputDecoration(labelText: l10n.accountsType),
              items: [
                for (final type in AccountType.values)
                  DropdownMenuItem(
                    value: type,
                    child: Text(accountTypeLabel(type, l10n)),
                  ),
              ],
              onChanged: (type) {
                if (type != null) setState(() => _accountType = type);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: l10n.setupAccountCurrency,
                    ),
                    child: Text(_currencyCode),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    key: const Key('setupAccountBalanceField'),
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
                      try {
                        Money.fromMajorUnits(text, _currencyCode);
                      } on FormatException {
                        return l10n.accountsOpeningBalanceInvalid;
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _packStep(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.setupPackTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(l10n.setupPackBody),
          const SizedBox(height: AppSpacing.md),
          RadioGroup<bool>(
            groupValue: _useDefaultPack,
            onChanged: (value) =>
                setState(() => _useDefaultPack = value ?? true),
            child: Column(
              children: [
                RadioListTile<bool>(
                  key: const Key('setupPackStandard'),
                  title: Text(l10n.setupPackStandard),
                  subtitle: Text(l10n.setupPackStandardBody),
                  value: true,
                ),
                RadioListTile<bool>(
                  key: const Key('setupPackEmpty'),
                  title: Text(l10n.setupPackEmpty),
                  subtitle: Text(l10n.setupPackEmptyBody),
                  value: false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
