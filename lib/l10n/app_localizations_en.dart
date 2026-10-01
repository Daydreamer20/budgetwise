// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get accountsAdd => 'Add account';

  @override
  String get accountsArchive => 'Archive';

  @override
  String get accountsArchived => 'Archived';

  @override
  String get accountsCancel => 'Cancel';

  @override
  String get accountsColor => 'Color';

  @override
  String get accountsCurrency => 'Currency';

  @override
  String get accountsCurrencyHint => 'PHP';

  @override
  String get accountsCurrencyInvalid => 'Enter a valid 3-letter currency code';

  @override
  String get accountsDelete => 'Delete';

  @override
  String get accountsDeleteBody =>
      'This permanently removes the account. Its transactions are kept as history.';

  @override
  String get accountsDeleteTitle => 'Delete account?';

  @override
  String get accountsEdit => 'Edit account';

  @override
  String get accountsEmpty => 'No accounts yet';

  @override
  String get accountsEmptyHint =>
      'Add your first account to start tracking your money.';

  @override
  String get accountsIcon => 'Icon';

  @override
  String get accountsLoadError => 'Couldn\'t load accounts';

  @override
  String get accountsManage => 'Manage accounts';

  @override
  String get accountsName => 'Name';

  @override
  String get accountsNameRequired => 'Please enter a name';

  @override
  String get accountsNetWorth => 'Net worth';

  @override
  String get accountsOpeningBalance => 'Opening balance';

  @override
  String get accountsOpeningBalanceInvalid => 'Enter a valid amount';

  @override
  String get accountsOpeningDate => 'Opening date';

  @override
  String get accountsSave => 'Save';

  @override
  String get accountsTitle => 'Accounts';

  @override
  String get accountsType => 'Account type';

  @override
  String get accountsTypeBank => 'Bank';

  @override
  String get accountsTypeCash => 'Cash';

  @override
  String get accountsTypeCreditCard => 'Credit card';

  @override
  String get accountsTypeEwallet => 'E-wallet';

  @override
  String get accountsTypeInvestment => 'Investment';

  @override
  String get accountsTypeLoan => 'Loan';

  @override
  String get accountsUnarchive => 'Unarchive';

  @override
  String get appTitle => 'BudgetWise';

  @override
  String get navAdd => 'Add';

  @override
  String get navBudgets => 'Budgets';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navReports => 'Reports';

  @override
  String get navTransactions => 'Transactions';

  @override
  String get placeholderComingSoon => 'Coming in a later phase.';

  @override
  String get screenLocked => 'Locked';

  @override
  String get dashRecentTitle => 'Recent transactions';

  @override
  String get dashSeeAll => 'See all';

  @override
  String get dashNoAccountsTitle => 'Add your first account';

  @override
  String get dashNoAccountsBody =>
      'Add a cash, bank, or card account to start tracking your money.';

  @override
  String get dashNoTransactionsTitle => 'No transactions yet';

  @override
  String get dashNoTransactionsBody =>
      'Record your first expense or income to see it here.';

  @override
  String get dashLoadFailed =>
      'Couldn\'t load the dashboard — please try again';

  @override
  String get txQuickAdd => 'Quick add';

  @override
  String get txEditTransaction => 'Edit transaction';

  @override
  String get txDuplicateTransaction => 'Duplicate transaction';

  @override
  String get txTransactionDetails => 'Transaction';

  @override
  String get txType => 'Type';

  @override
  String get txExpense => 'Expense';

  @override
  String get txIncome => 'Income';

  @override
  String get txTransfer => 'Transfer';

  @override
  String get txAmount => 'Amount';

  @override
  String get txAccount => 'Account';

  @override
  String get txFromAccount => 'From account';

  @override
  String get txToAccount => 'To account';

  @override
  String get txSelectAccount => 'Select account';

  @override
  String get txNoAccounts => 'No accounts yet';

  @override
  String get txCreateAccountFirst =>
      'Add an account before recording transactions.';

  @override
  String get txCategory => 'Category';

  @override
  String get txSelectCategory => 'Select category';

  @override
  String get txNoCategory => 'No category';

  @override
  String get txDate => 'Date';

  @override
  String get txNote => 'Note';

  @override
  String get txNoteHint => 'Add a note';

  @override
  String get txPayee => 'Payee';

  @override
  String get txPayeeHint => 'Who was it with?';

  @override
  String get txSave => 'Save';

  @override
  String get txSaveFailed => 'Couldn\'t save — please try again';

  @override
  String get txCancel => 'Cancel';

  @override
  String get txClose => 'Close';

  @override
  String get txEdit => 'Edit';

  @override
  String get txDelete => 'Delete';

  @override
  String get txDuplicate => 'Duplicate';

  @override
  String get txAmountRequired => 'Enter an amount greater than zero';

  @override
  String get txAccountRequired => 'Select an account';

  @override
  String get txCategoryRequired => 'Select a category';

  @override
  String get txToAccountRequired => 'Select the destination account';

  @override
  String get txSameAccount => 'Pick a different destination account';

  @override
  String get txExchangeRate => 'Exchange rate';

  @override
  String txExchangeRateHint(String from, String to) {
    return '1 $from = ? $to';
  }

  @override
  String get txRateRequired => 'Enter the exchange rate';

  @override
  String get txInvalidRate => 'Enter a valid exchange rate';

  @override
  String get txFee => 'Fee';

  @override
  String txFeeHelper(String currency) {
    return 'Charged in $currency';
  }

  @override
  String get txInvalidFee => 'Enter a valid fee amount';

  @override
  String txReceives(String amount) {
    return 'Receives $amount';
  }

  @override
  String get txDeleteTitle => 'Delete transaction?';

  @override
  String get txDeleteBody =>
      'The transaction will be hidden but kept. You can undo this right away.';

  @override
  String get txDeleted => 'Transaction deleted';

  @override
  String get txUndo => 'Undo';

  @override
  String get txMonthIncome => 'Income';

  @override
  String get txMonthExpenses => 'Expenses';

  @override
  String get txMonthNet => 'Net';

  @override
  String get txToday => 'Today';

  @override
  String get txYesterday => 'Yesterday';

  @override
  String get txLoadOlder => 'Load older';

  @override
  String get txEmptyTitle => 'No transactions yet';

  @override
  String get txEmptyBody =>
      'Your transactions will appear here. Record your first one to get started.';

  @override
  String get txAddTransaction => 'Add transaction';

  @override
  String get txLoadFailed => 'Couldn\'t load transactions';

  @override
  String get txPreviousMonth => 'Previous month';

  @override
  String get txNextMonth => 'Next month';

  @override
  String txTransferAccounts(String from, String to) {
    return '$from → $to';
  }

  @override
  String get setupTitle => 'Set up BudgetWise';

  @override
  String setupStepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get setupBack => 'Back';

  @override
  String get setupContinue => 'Continue';

  @override
  String get setupGetStarted => 'Get started';

  @override
  String get setupCurrencyTitle => 'Choose your currency';

  @override
  String get setupCurrencyBody =>
      'This becomes the default currency for new accounts.';

  @override
  String get setupCurrencySearch => 'Search currencies';

  @override
  String get setupMonthDayTitle => 'When does your month start?';

  @override
  String get setupMonthDayBody =>
      'Reports and the dashboard group your transactions by this month definition.';

  @override
  String setupMonthDaySummary(int day) {
    return 'Months start on day $day.';
  }

  @override
  String get setupAccountTitle => 'Create your first account';

  @override
  String get setupAccountBody => 'You can add more accounts any time.';

  @override
  String get setupAccountCurrency => 'Currency';

  @override
  String get setupPackTitle => 'Choose your categories';

  @override
  String get setupPackBody =>
      'Categories organize your transactions. Start with the standard set or a blank slate.';

  @override
  String get setupPackStandard => 'Standard pack';

  @override
  String get setupPackStandardBody =>
      '16 expense groups with subcategories and 7 income categories, ready to use.';

  @override
  String get setupPackEmpty => 'Start empty';

  @override
  String get setupPackEmptyBody => 'Add your own categories later.';
}
