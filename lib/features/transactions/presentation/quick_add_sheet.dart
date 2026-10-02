import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/haptics/haptics_providers.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_decimal.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/accounts/presentation/account_format.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/ai/domain/auto_categorizer.dart';
import 'package:budgetwise/features/ai/domain/nl_parser.dart';
import 'package:budgetwise/features/ai/domain/receipt_extraction.dart';
import 'package:budgetwise/features/ai/domain/receipt_scanner.dart';
import 'package:budgetwise/features/ai/presentation/receipt_source_dialog.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/data/transfer_service.dart';
import 'package:budgetwise/features/transactions/domain/amount_keypad.dart';
import 'package:budgetwise/features/transactions/domain/transfer_math.dart';
import 'package:budgetwise/features/transactions/presentation/amount_keypad.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Truncates [date] to local midnight (date part only).
DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Quick-add sheet for recording a transaction.
///
/// Add mode (no [transaction]/[duplicateOf]): a custom amount keypad, a
/// type switcher (expense/income/transfer), account pickers (from + to for
/// transfers), a category picker (expense/income only), date, payee and
/// note. Amounts are kept as integer minor units end-to-end — the keypad
/// accumulates raw digits and the currency's fraction digits fix the
/// implicit decimal point.
///
/// Edit mode ([transaction] set): the form is prefilled and saving updates
/// the row. Duplicate mode ([duplicateOf] set): the form is prefilled but
/// saving inserts a new row.
class QuickAddSheet extends ConsumerStatefulWidget {
  /// Creates the sheet; [transaction] and [duplicateOf] are mutually
  /// exclusive.
  const new({this.transaction, this.duplicateOf, super.key})
    : assert(
        transaction == null || duplicateOf == null,
        'edit and duplicate modes are mutually exclusive',
      );

  /// The transaction being edited, or null in add/duplicate mode.
  final Transaction? transaction;

  /// The transaction to prefill from when duplicating; null otherwise.
  final Transaction? duplicateOf;

  @override
  ConsumerState<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<QuickAddSheet> {
  late TransactionType _type;
  String _digits = '';
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;

  /// Whether the user picked a category through the picker dialog this
  /// session (as opposed to accepting an auto-categorization suggestion).
  /// Only an explicit pick can record a frequency-model correction, and an
  /// explicit choice is never overridden by a suggestion.
  bool _categoryTouched = false;
  late DateTime _date;
  late final TextEditingController _noteController;
  late final TextEditingController _payeeController;
  late final TextEditingController _rateController;
  late final TextEditingController _feeController;
  String? _formError;

  /// Whether a scan notice is shown; set after a successful receipt scan
  /// and dismissed by the user.
  bool _scanNotice = false;

  /// Whether the natural-language input panel replaces the form (PLAN.md
  /// Phase 8, Task 3). Add mode only.
  bool _nlMode = false;
  late final TextEditingController _nlController;

  /// Error shown under the natural-language field when parsing fails.
  String? _nlError;

  /// The last successfully parsed draft, shown as a review notice after
  /// the form is prefilled. Never auto-saves: the user still taps Save.
  NlDraft? _nlDraft;

  @override
  void initState() {
    super.initState();
    final source = widget.transaction ?? widget.duplicateOf;
    _type = source?.type ?? TransactionType.expense;
    _digits = source == null ? '' : source.amountMinor.toString();
    _accountId = source?.accountId;
    _toAccountId = source?.toAccountId;
    _categoryId = source?.categoryId;
    final occurredAt = source?.occurredAt;
    _date = occurredAt == null
        ? _dateOnly(DateTime.now())
        : _dateOnly(occurredAt);
    _noteController = TextEditingController(text: source?.note ?? '');
    _payeeController = TextEditingController(text: source?.payee ?? '');
    _nlController = TextEditingController();
    _rateController = TextEditingController(text: source?.exchangeRate ?? '');
    final feeMinor = source?.transferFeeMinor;
    final feeFractionDigits =
        Currencies.of(source?.currencyCode ?? '')?.fractionDigits ?? 2;
    _feeController = TextEditingController(
      text: feeMinor == null
          ? ''
          : formatMinorUnits(feeMinor, feeFractionDigits),
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    _payeeController.dispose();
    _nlController.dispose();
    _rateController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  /// The account the amount is entered against: the chosen one, falling
  /// back to the first account when the user has not picked yet.
  Account _effectiveAccount(List<Account> accounts) {
    final id = _accountId;
    if (id != null) {
      for (final account in accounts) {
        if (account.id == id) return account;
      }
    }
    return accounts.first;
  }

  String _title(AppLocalizations l10n) {
    if (widget.transaction != null) return l10n.txEditTransaction;
    if (widget.duplicateOf != null) return l10n.txDuplicateTransaction;
    return l10n.txQuickAdd;
  }

  Future<void> _pickAccount({
    required List<Account> accounts,
    required bool isDestination,
    required String? excludeId,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final options = excludeId == null
        ? accounts
        : accounts.where((a) => a.id != excludeId).toList();
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.txSelectAccount),
        children: [
          if (options.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(l10n.txNoAccounts),
            ),
          for (final account in options)
            SimpleDialogOption(
              key: Key('account-option-${account.id}'),
              onPressed: () => Navigator.of(dialogContext).pop(account.id),
              child: Row(
                children: [
                  Icon(accountIconData(account)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(account.name)),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked != null) {
      setState(() {
        if (isDestination) {
          _toAccountId = picked;
          // A rate only makes sense across currencies; drop it when the
          // new destination shares the source account's currency.
          Account? destination;
          for (final account in accounts) {
            if (account.id == picked) destination = account;
          }
          if (destination == null ||
              destination.currencyCode ==
                  _effectiveAccount(accounts).currencyCode) {
            _rateController.clear();
          }
        } else {
          _accountId = picked;
        }
        _formError = null;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = _dateOnly(picked));
  }

  /// Scans a receipt and prefills the form from the extracted fields.
  ///
  /// Never saves: the sheet stays open and the user must review and tap
  /// Save. Scan failures degrade to the unchanged manual flow with a
  /// localized message; backing out of the picker does nothing at all.
  Future<void> _scanReceipt() async {
    final l10n = AppLocalizations.of(context)!;
    final source = await showReceiptSourceDialog(context);
    if (source == null || !mounted) return;
    final scanFuture = ref.read(receiptScannerProvider).scan(source);
    if (!mounted) return;
    // The scan dialog is modal and non-dismissible, so the sheet cannot
    // unmount beneath it; the flag still guards the pop for safety.
    var dialogOpen = true;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: Dialog(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(width: AppSpacing.md),
                  Text(l10n.receiptScanScanning),
                ],
              ),
            ),
          ),
        ),
      ).then((_) => dialogOpen = false),
    );
    void closeProgress() {
      if (dialogOpen && mounted) {
        Navigator.of(context).pop();
        dialogOpen = false;
      }
    }

    try {
      final result = await scanFuture;
      closeProgress();
      if (!mounted) return;
      if (result.ocrText.trim().isEmpty) {
        setState(() => _formError = l10n.receiptScanNoText);
        return;
      }
      final extraction = extractReceipt(result.ocrText);
      setState(() {
        if (extraction.amountMinor != null) {
          _digits = extraction.amountMinor.toString();
        }
        if (extraction.date != null) {
          _date = _dateOnly(extraction.date!);
        }
        final merchant = extraction.merchant;
        if (merchant != null && merchant.isNotEmpty) {
          _payeeController.text = merchant;
        }
        _formError = null;
        _scanNotice = true;
      });
    } on ReceiptScanException catch (e) {
      closeProgress();
      if (!mounted) return;
      if (e.failure == ReceiptScanFailure.cancelled) return;
      setState(() {
        _formError = switch (e.failure) {
          ReceiptScanFailure.permissionDenied =>
            l10n.receiptScanPermissionDenied,
          ReceiptScanFailure.unavailable => l10n.receiptScanUnavailable,
          ReceiptScanFailure.ocrFailed => l10n.receiptScanFailed,
          ReceiptScanFailure.cancelled => null,
        };
      });
    }
  }

  /// Parses the natural-language field and prefills the form from the
  /// draft (PLAN.md N3).
  ///
  /// Never saves: the sheet returns to the form with the fields filled
  /// and a review notice, and the user must still tap Save. When parsing
  /// fails, an error is shown and the raw text is kept so it can be used
  /// as the note instead.
  void _parseNl() {
    final l10n = AppLocalizations.of(context)!;
    final result = parseNlTransaction(_nlController.text, now: DateTime.now());
    final draft = result.draft;
    if (draft == null) {
      setState(() => _nlError = l10n.nlQuickAddCouldNotUnderstand);
      return;
    }
    setState(() {
      _digits = draft.amountMinor.toString();
      _date = draft.date;
      _type = draft.type == NlTransactionType.income
          ? TransactionType.income
          : TransactionType.expense;
      _payeeController.text = draft.merchant ?? '';
      _noteController.text = draft.note ?? '';
      _nlMode = false;
      _nlError = null;
      _nlDraft = draft;
      _formError = null;
    });
  }

  /// Falls back to manual entry with the unparseable raw text preserved
  /// in the note field.
  void _useNlAsNote() {
    setState(() {
      _noteController.text = _nlController.text.trim();
      _nlMode = false;
      _nlError = null;
    });
  }

  /// The natural-language input panel replacing the form while [_nlMode].
  Widget _buildNlPanel(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Card(
      key: const Key('quickAddNlPanel'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('quickAddNlField'),
              controller: _nlController,
              decoration: InputDecoration(hintText: l10n.nlQuickAddHint),
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _parseNl(),
            ),
            if (_nlError != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _nlError!,
                key: const Key('quickAddNlError'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('quickAddNlCancel'),
                    onPressed: () => setState(() {
                      _nlMode = false;
                      _nlError = null;
                    }),
                    child: Text(l10n.nlQuickAddBackToForm),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton(
                    key: const Key('quickAddNlParse'),
                    onPressed: _parseNl,
                    child: Text(l10n.nlQuickAddParse),
                  ),
                ),
              ],
            ),
            if (_nlError != null)
              TextButton(
                key: const Key('quickAddNlUseAsNote'),
                onPressed: _useNlAsNote,
                child: Text(l10n.nlQuickAddUseAsNote),
              ),
          ],
        ),
      ),
    );
  }

  /// Review notice shown after a successful parse: what was understood,
  /// as chips, with a dismiss action. The form below holds the prefilled
  /// values; nothing is saved until the user taps Save.
  Widget _buildNlNotice(
    AppLocalizations l10n,
    NlDraft draft,
    String currencyCode,
    String localeTag,
  ) {
    return Card(
      key: const Key('nlParsedNotice'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Text(l10n.nlQuickAddReviewTitle)),
                IconButton(
                  key: const Key('nlParsedNoticeDismiss'),
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _nlDraft = null),
                ),
              ],
            ),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                Chip(label: Text(transactionTypeLabel(_type, l10n))),
                Chip(
                  label: MoneyText(
                    minorUnits: draft.amountMinor,
                    currencyCode: currencyCode,
                  ),
                ),
                Chip(label: Text(DateFormat.yMd(localeTag).format(draft.date))),
                if (draft.merchant != null) Chip(label: Text(draft.merchant!)),
                if (draft.categoryName != null)
                  Chip(label: Text(draft.categoryName!)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Validates the form; returns a localized error or null when valid.
  ///
  /// [effectiveCategoryId] is the category that will be saved: the user's
  /// explicit pick, or the auto-categorization suggestion when they never
  /// picked one.
  String? _validate(
    List<Account> accounts,
    AppLocalizations l10n,
    String? effectiveCategoryId,
  ) {
    final account = _effectiveAccount(accounts);
    final fractionDigits =
        Currencies.of(account.currencyCode)?.fractionDigits ?? 2;
    final keypad = AmountKeypad(
      fractionDigits: fractionDigits,
      digits: _digits,
    );
    if (keypad.minorUnits <= 0) return l10n.txAmountRequired;
    if (_type == TransactionType.transfer) {
      if (_toAccountId == null) return l10n.txToAccountRequired;
      if (_toAccountId == account.id) return l10n.txSameAccount;
      Account? destination;
      for (final a in accounts) {
        if (a.id == _toAccountId) destination = a;
      }
      final feeText = _feeController.text.trim();
      if (feeText.isNotEmpty) {
        try {
          parseMinorUnits(feeText, fractionDigits);
        } on FormatException {
          return l10n.txInvalidFee;
        }
      }
      if (destination != null &&
          destination.currencyCode != account.currencyCode) {
        final rateText = _rateController.text.trim();
        if (rateText.isEmpty) return l10n.txRateRequired;
        if (!isValidExchangeRate(rateText)) return l10n.txInvalidRate;
      }
      return null;
    }
    if (effectiveCategoryId == null) return l10n.txCategoryRequired;
    return null;
  }

  /// Resolves the auto-categorization suggestion for the current form state
  /// (Phase 8, Task 2): keyword rules first, then the learned frequency
  /// model. Null when the feature is disabled, the transaction is a
  /// transfer, or nothing matches.
  Future<String?> _resolveSuggestion() async {
    if (_type == TransactionType.transfer) return null;
    if (!(ref.read(autoCategorizationEnabledProvider).value ?? true)) {
      return null;
    }
    final kind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final categories = await ref.read(categoriesStreamProvider(kind).future);
    final nameToId = <String, String>{
      for (final category in categories) category.name: category.id,
    };
    final keywordName = suggestKeywordCategoryName(
      '${_payeeController.text} ${_noteController.text}',
      kind: kind,
    );
    final keywordId = keywordName == null ? null : nameToId[keywordName];
    if (keywordId != null) return keywordId;
    final key = transactionCategorizationKey(
      payee: _payeeController.text,
      note: _noteController.text,
    );
    if (key.isEmpty) return null;
    final counts = await ref.read(correctionsForKeywordProvider(key).future);
    return suggestLearnedCategoryId(counts);
  }

  Future<void> _save(List<Account> accounts) async {
    final l10n = AppLocalizations.of(context)!;
    final isTransfer = _type == TransactionType.transfer;
    // Auto-categorization: the suggestion fills the category only when the
    // user never picked one — an explicit choice is never overridden.
    final suggestion = await _resolveSuggestion();
    final categoryId = _categoryId ?? suggestion;
    final error = _validate(accounts, l10n, categoryId);
    if (error != null) {
      setState(() => _formError = error);
      return;
    }
    final account = _effectiveAccount(accounts);
    final fractionDigits =
        Currencies.of(account.currencyCode)?.fractionDigits ?? 2;
    final minorUnits = AmountKeypad(
      fractionDigits: fractionDigits,
      digits: _digits,
    ).minorUnits;
    final note = _noteController.text.trim();
    final payee = _payeeController.text.trim();
    final existing = widget.transaction;
    try {
      if (isTransfer) {
        await _saveTransfer(
          accounts: accounts,
          account: account,
          fractionDigits: fractionDigits,
          minorUnits: minorUnits,
          payee: payee.isEmpty ? null : payee,
          note: note.isEmpty ? null : note,
          existing: existing,
        );
      } else if (existing == null) {
        final dao = ref.read(transactionsDaoProvider);
        final db = ref.read(appDatabaseProvider);
        // Single-row insert, wrapped in a DB transaction for atomicity.
        await db.transaction(
          () => dao.createTransaction(
            type: _type,
            amountMinor: minorUnits,
            currencyCode: account.currencyCode,
            accountId: account.id,
            occurredAt: _date,
            categoryId: categoryId,
            payee: payee.isEmpty ? null : payee,
            note: note.isEmpty ? null : note,
          ),
        );
      } else {
        final dao = ref.read(transactionsDaoProvider);
        await dao.updateTransaction(
          existing.id,
          TransactionsCompanion(
            type: Value(_type),
            amountMinor: Value(minorUnits),
            currencyCode: Value(account.currencyCode),
            accountId: Value(account.id),
            occurredAt: Value(_date),
            toAccountId: const Value(null),
            categoryId: Value(categoryId),
            exchangeRate: const Value(null),
            transferFeeMinor: const Value(null),
            payee: Value(payee.isEmpty ? null : payee),
            note: Value(note.isEmpty ? null : note),
          ),
        );
      }
    } on TransferValidationException catch (_) {
      // Defensive: _validate mirrors the service's checks, so this only
      // fires if the accounts changed between validation and save.
      if (mounted) setState(() => _formError = l10n.txSaveFailed);
      return;
    }
    // A correction for the frequency model (N2): the user explicitly picked
    // a category that differs from what was suggested. Accepted suggestions
    // and untouched categories never bump the model.
    if (!isTransfer &&
        _categoryTouched &&
        categoryId != null &&
        categoryId != suggestion) {
      final key = transactionCategorizationKey(payee: payee, note: note);
      if (key.isNotEmpty) {
        await ref
            .read(categoryLearningDaoProvider)
            .recordCorrection(keyword: key, categoryId: categoryId);
      }
    }
    unawaited(ref.read(appHapticsProvider).success());
    if (mounted) Navigator.of(context).pop();
  }

  /// Persists a transfer through [TransferService] so validation and the
  /// atomic write stay in one place.
  Future<void> _saveTransfer({
    required List<Account> accounts,
    required Account account,
    required int fractionDigits,
    required int minorUnits,
    required String? payee,
    required String? note,
    required Transaction? existing,
  }) async {
    final destinationId = _toAccountId!;
    Account? destination;
    for (final a in accounts) {
      if (a.id == destinationId) destination = a;
    }
    final crossCurrency =
        destination != null && destination.currencyCode != account.currencyCode;
    final rateText = _rateController.text.trim();
    final feeText = _feeController.text.trim();
    final request = TransferRequest(
      amountMinor: minorUnits,
      fromAccountId: account.id,
      toAccountId: destinationId,
      occurredAt: _date,
      exchangeRate: crossCurrency && rateText.isNotEmpty ? rateText : null,
      transferFeeMinor: feeText.isEmpty
          ? null
          : parseMinorUnits(feeText, fractionDigits),
      payee: payee,
      note: note,
    );
    final service = ref.read(transferServiceProvider);
    if (existing == null) {
      await service.createTransfer(request);
    } else {
      await service.updateTransfer(existing.id, request);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accountsAsync = ref.watch(accountsStreamProvider);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: accountsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Center(child: Text(l10n.accountsLoadError)),
          ),
          data: (accounts) {
            if (accounts.isEmpty) {
              return _NoAccounts(l10n: l10n);
            }
            return _buildForm(context, l10n, accounts);
          },
        ),
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    AppLocalizations l10n,
    List<Account> accounts,
  ) {
    final account = _effectiveAccount(accounts);
    final currencyCode = account.currencyCode;
    final fractionDigits = Currencies.of(currencyCode)?.fractionDigits ?? 2;
    final keypad = AmountKeypad(
      fractionDigits: fractionDigits,
      digits: _digits,
    );
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final isTransfer = _type == TransactionType.transfer;
    final categoryKind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final theme = Theme.of(context);

    // Auto-categorization suggestion for display (Phase 8, Task 2):
    // keyword rules resolve against the watched categories, then the
    // learned frequency model. Re-evaluated on every rebuild, so it tracks
    // the payee/note fields as the user types.
    final aiEnabled =
        ref.watch(autoCategorizationEnabledProvider).value ?? true;
    String? suggestedCategoryId;
    if (!isTransfer && aiEnabled) {
      final suggestionCategories = ref
          .watch(categoriesStreamProvider(categoryKind))
          .value;
      if (suggestionCategories != null) {
        final nameToId = <String, String>{
          for (final category in suggestionCategories)
            category.name: category.id,
        };
        final keywordName = suggestKeywordCategoryName(
          '${_payeeController.text} ${_noteController.text}',
          kind: categoryKind,
        );
        suggestedCategoryId = keywordName == null
            ? null
            : nameToId[keywordName];
        if (suggestedCategoryId == null) {
          final key = transactionCategorizationKey(
            payee: _payeeController.text,
            note: _noteController.text,
          );
          final learnedCounts = key.isEmpty
              ? null
              : ref.watch(correctionsForKeywordProvider(key)).value;
          if (learnedCounts != null) {
            suggestedCategoryId = suggestLearnedCategoryId(learnedCounts);
          }
        }
      }
    }
    // The effective selection: an explicit user pick always wins; the
    // suggestion only fills the gap.
    final effectiveCategoryId = _categoryId ?? suggestedCategoryId;

    Account? destination;
    if (isTransfer && _toAccountId != null) {
      for (final a in accounts) {
        if (a.id == _toAccountId) destination = a;
      }
    }
    final crossCurrency =
        isTransfer &&
        destination != null &&
        destination.currencyCode != currencyCode;

    // Converted-amount preview for cross-currency transfers, computed with
    // the same exact math the balance use case applies. Masked like every
    // other amount while privacy mode is on.
    String? receivedPreview;
    final rateText = _rateController.text.trim();
    if (crossCurrency &&
        isValidExchangeRate(rateText) &&
        keypad.minorUnits > 0) {
      final received = AccountBalance.convertMinorUnits(
        keypad.minorUnits,
        rateText,
      );
      final privacyMode = ref.watch(privacyModeProvider).value ?? false;
      receivedPreview = l10n.txReceives(
        privacyMode
            ? privacyMaskedAmount
            : formatMoney(
                Money(
                  minorUnits: received,
                  currencyCode: destination.currencyCode,
                ),
                locale: localeTag,
              ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _title(l10n),
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_nlMode) _buildNlPanel(l10n),
          if (!_nlMode) ...[
            // Receipt scan: add mode only, behind the AI feature flag. The
            // scan never saves — the user always reviews and taps Save.
            if (widget.transaction == null &&
                widget.duplicateOf == null &&
                (ref.watch(receiptScanEnabledProvider).value ?? true))
              Center(
                child: TextButton.icon(
                  key: const Key('quickAddScanReceipt'),
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: Text(l10n.receiptScan),
                  onPressed: _scanReceipt,
                ),
              ),
            // Natural-language quick-add: add mode only, behind the AI
            // feature flag. Parsing prefills the form below; it never
            // saves — the user reviews and taps Save.
            if (widget.transaction == null &&
                widget.duplicateOf == null &&
                (ref.watch(nlQuickAddEnabledProvider).value ?? true))
              Center(
                child: TextButton.icon(
                  key: const Key('quickAddNlToggle'),
                  icon: const Icon(Icons.keyboard_outlined),
                  label: Text(l10n.nlQuickAddTypeIt),
                  onPressed: () => setState(() => _nlMode = true),
                ),
              ),
            if (_scanNotice)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Card(
                  key: const Key('receiptScanNotice'),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: Text(l10n.receiptScanPrefilled),
                    trailing: IconButton(
                      key: const Key('receiptScanNoticeDismiss'),
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _scanNotice = false),
                    ),
                  ),
                ),
              ),
            if (_nlDraft != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _buildNlNotice(l10n, _nlDraft!, currencyCode, localeTag),
              ),
            MoneyText(
              minorUnits: keypad.minorUnits,
              currencyCode: currencyCode,
              key: const Key('quickAddAmount'),
              style: theme.textTheme.displaySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            AmountKeypadWidget(
              onDigit: (digit) => setState(() {
                _digits = keypad.addDigit(digit).digits;
                _formError = null;
              }),
              onBackspace: () => setState(() {
                _digits = keypad.backspace().digits;
                _formError = null;
              }),
              onClear: () => setState(() {
                _digits = keypad.clear().digits;
                _formError = null;
              }),
            ),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<TransactionType>(
              segments: [
                for (final type in TransactionType.values)
                  ButtonSegment(
                    value: type,
                    label: Text(transactionTypeLabel(type, l10n)),
                    icon: Icon(transactionTypeIcon(type)),
                  ),
              ],
              selected: {_type},
              onSelectionChanged: (selection) => setState(() {
                _type = selection.first;
                _formError = null;
                if (_type == TransactionType.transfer) {
                  _categoryId = null;
                } else {
                  _toAccountId = null;
                }
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              key: const Key('quickAddAccountRow'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(accountIconData(account)),
              title: Text(isTransfer ? l10n.txFromAccount : l10n.txAccount),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [Text(account.name), const Icon(Icons.chevron_right)],
              ),
              onTap: () => _pickAccount(
                accounts: accounts,
                isDestination: false,
                excludeId: null,
              ),
            ),
            if (isTransfer)
              ListTile(
                key: const Key('quickAddToAccountRow'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.swap_horiz),
                title: Text(l10n.txToAccount),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      destination?.name ?? l10n.txSelectAccount,
                      style: destination == null
                          ? TextStyle(color: theme.colorScheme.onSurfaceVariant)
                          : null,
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => _pickAccount(
                  accounts: accounts,
                  isDestination: true,
                  excludeId: account.id,
                ),
              ),
            if (isTransfer) ...[
              TextFormField(
                key: const Key('quickAddFeeField'),
                controller: _feeController,
                decoration: InputDecoration(
                  labelText: l10n.txFee,
                  helperText: l10n.txFeeHelper(currencyCode),
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() => _formError = null),
              ),
              if (crossCurrency) ...[
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  key: const Key('quickAddRateField'),
                  controller: _rateController,
                  decoration: InputDecoration(
                    labelText: l10n.txExchangeRate,
                    helperText: l10n.txExchangeRateHint(
                      account.currencyCode,
                      destination.currencyCode,
                    ),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() => _formError = null),
                ),
                if (receivedPreview != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      receivedPreview,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.sm),
            ],
            if (!isTransfer)
              _CategoryRow(
                kind: categoryKind,
                selectedId: effectiveCategoryId,
                suggested:
                    aiEnabled &&
                    _categoryId == null &&
                    suggestedCategoryId != null,
                onChanged: (id) => setState(() {
                  _categoryId = id;
                  _categoryTouched = true;
                  _formError = null;
                }),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.txDate),
              trailing: Text(
                DateFormat.yMd(localeTag).format(_date),
                style: theme.textTheme.bodyLarge,
              ),
              onTap: _pickDate,
            ),
            TextFormField(
              key: const Key('quickAddPayeeField'),
              controller: _payeeController,
              decoration: InputDecoration(
                labelText: l10n.txPayee,
                hintText: l10n.txPayeeHint,
              ),
              textCapitalization: TextCapitalization.words,
              // Rebuild so the auto-categorization suggestion tracks typing.
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const Key('quickAddNoteField'),
              controller: _noteController,
              decoration: InputDecoration(
                labelText: l10n.txNote,
                hintText: l10n.txNoteHint,
              ),
              textCapitalization: TextCapitalization.sentences,
              // Rebuild so the auto-categorization suggestion tracks typing.
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_formError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  _formError!,
                  key: const Key('quickAddError'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            FilledButton(
              key: const Key('quickAddSave'),
              onPressed: () => _save(accounts),
              child: Text(l10n.txSave),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

/// Category picker row: shows the chosen category, opens a grouped dialog.
///
/// When the selection came from auto-categorization (rather than an
/// explicit user pick), a localized "Suggested" badge marks it as such.
class _CategoryRow extends ConsumerWidget {
  /// Creates the row for categories of [kind].
  const new({
    required this.kind,
    required this.selectedId,
    required this.suggested,
    required this.onChanged,
  });

  /// Which categories to offer (matches the transaction type).
  final CategoryKind kind;

  /// Currently selected category id, if any.
  final String? selectedId;

  /// Whether the current selection is an auto-categorization suggestion.
  final bool suggested;

  /// Called with the picked category id.
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final categoriesAsync = ref.watch(categoriesStreamProvider(kind));
    return categoriesAsync.when(
      loading: () => const ListTile(
        contentPadding: EdgeInsets.zero,
        title: SizedBox.shrink(),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (categories) {
        Category? selected;
        for (final category in categories) {
          if (category.id == selectedId) selected = category;
        }
        return ListTile(
          key: const Key('quickAddCategoryRow'),
          contentPadding: EdgeInsets.zero,
          leading: selected == null
              ? const Icon(Icons.label_outline)
              : Icon(categoryIconData(selected)),
          title: Text(l10n.txCategory),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (suggested)
                Container(
                  key: const Key('quickAddSuggestedBadge'),
                  margin: const EdgeInsets.only(right: AppSpacing.xs),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    l10n.aiSuggested,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              Text(
                selected?.name ?? l10n.txNoCategory,
                style: selected == null
                    ? TextStyle(color: theme.colorScheme.onSurfaceVariant)
                    : null,
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
          onTap: () => _pick(context, l10n, categories),
        );
      },
    );
  }

  Future<void> _pick(
    BuildContext context,
    AppLocalizations l10n,
    List<Category> categories,
  ) async {
    final parents = categories.where((c) => c.parentId == null).toList();
    final childrenOf = <String, List<Category>>{};
    for (final category in categories) {
      final parentId = category.parentId;
      if (parentId != null) {
        childrenOf.putIfAbsent(parentId, () => []).add(category);
      }
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.txSelectCategory),
        children: [
          for (final parent in parents) ...[
            SimpleDialogOption(
              key: Key('category-option-${parent.id}'),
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
                key: Key('category-option-${child.id}'),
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
    if (picked != null) onChanged(picked);
  }
}

/// Empty state when the user has no accounts yet.
class _NoAccounts extends StatelessWidget {
  /// Creates the empty state.
  const new({required this.l10n});

  /// Localizations.
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 48,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.txCreateAccountFirst,
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.txClose),
              ),
              const SizedBox(width: AppSpacing.sm),
              FilledButton(
                onPressed: () {
                  final router = GoRouter.of(context)..pop();
                  unawaited(router.push('/accounts'));
                },
                child: Text(l10n.accountsManage),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
