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
  String get budgetTitle => 'Budgets';

  @override
  String get budgetEmptyTitle => 'No budgets yet';

  @override
  String get budgetEmptyBody =>
      'Create a budget to track your spending against a monthly, weekly, or one-time period.';

  @override
  String get budgetAdd => 'New budget';

  @override
  String get budgetEdit => 'Edit budget';

  @override
  String get budgetLoadError => 'Couldn\'t load budgets';

  @override
  String get budgetArchive => 'Archive';

  @override
  String get budgetArchived => 'Archived budgets';

  @override
  String get budgetArchivedEmpty => 'No archived budgets';

  @override
  String get budgetUnarchive => 'Unarchive';

  @override
  String get budgetUnnamed => 'Untitled budget';

  @override
  String get budgetOver => 'Over budget';

  @override
  String budgetDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left',
      one: '1 day left',
      zero: 'Ends today',
    );
    return '$_temp0';
  }

  @override
  String budgetSpentOf(String spent, String budget) {
    return '$spent of $budget';
  }

  @override
  String budgetThresholdReached(String name, String percent) {
    return 'Budget \'$name\' reached $percent';
  }

  @override
  String budgetThresholdMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more alerts',
      one: '1 more alert',
    );
    return '$_temp0';
  }

  @override
  String get budgetThresholdDismiss => 'Dismiss';

  @override
  String budgetPeriodRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get budgetName => 'Name';

  @override
  String get budgetNameHint => 'e.g. Groceries';

  @override
  String get budgetAmount => 'Amount';

  @override
  String get budgetAmountRequired => 'Enter an amount greater than zero';

  @override
  String get budgetAmountInvalid => 'Enter a valid amount';

  @override
  String get budgetCurrency => 'Currency';

  @override
  String get budgetPeriod => 'Period';

  @override
  String get budgetPeriodMonthly => 'Monthly';

  @override
  String get budgetPeriodWeekly => 'Weekly';

  @override
  String get budgetPeriodOneTime => 'One-time';

  @override
  String get budgetStartDate => 'Start date';

  @override
  String get budgetMonthlyAnchorHint =>
      'Covers the whole month containing this date.';

  @override
  String get budgetWeeklyAnchorHint => 'Covers 7 days starting on this date.';

  @override
  String get budgetEndDate => 'End date';

  @override
  String get budgetEndBeforeStart =>
      'The end date must be after the start date.';

  @override
  String budgetOneTimeRange(Object range) {
    return 'One-time · $range';
  }

  @override
  String get budgetOneTimeAnchorHint => 'Covers this explicit date range only.';

  @override
  String get budgetUseAsTemplate => 'Use as template';

  @override
  String get budgetCopyAlreadyExists =>
      'A budget for the next period already exists';

  @override
  String get budgetMonthStartDay => 'Month starts on day';

  @override
  String get budgetUseGlobalMonthDay => 'Use the global month-start day';

  @override
  String get budgetScope => 'Covers';

  @override
  String get budgetScopeOverall => 'Everything';

  @override
  String get budgetScopeCategory => 'One category';

  @override
  String get budgetScopeGroup => 'Category group';

  @override
  String get budgetAllocations => 'Allocations';

  @override
  String get budgetAddAllocation => 'Add category';

  @override
  String get budgetSelectCategory => 'Choose a category';

  @override
  String get budgetAllocationsRequired => 'Add at least one category';

  @override
  String get budgetCategoryRequired => 'Choose a category for every allocation';

  @override
  String get budgetRollover => 'Rollover';

  @override
  String get budgetRolloverBody =>
      'Leftover amounts carry into the next period; overspending reduces it.';

  @override
  String get budgetAlertThreshold => 'Alert at';

  @override
  String get budgetAlertThresholdHint => 'e.g. 0.8 alerts at 80%';

  @override
  String get budgetAlertThresholdInvalid =>
      'Enter a decimal above 0 and at most 1';

  @override
  String get budgetSave => 'Save';

  @override
  String get budgetCancel => 'Cancel';

  @override
  String get budgetSaveFailed =>
      'Couldn\'t save the budget. Check the fields and try again.';

  @override
  String get budgetHistoryTitle => 'Period history';

  @override
  String budgetHistoryRemaining(Object amount) {
    return 'Remaining: $amount';
  }

  @override
  String get budgetSpent => 'Spent';

  @override
  String get budgetRemaining => 'Remaining';

  @override
  String get budgetAvailable => 'Available';

  @override
  String get budgetProjected => 'Projected';

  @override
  String get budgetExpected => 'Expected by now';

  @override
  String get budgetCarryIn => 'Carried in';

  @override
  String get budgetPacingOnTrack => 'On track';

  @override
  String get budgetPacingAhead => 'Ahead of pace';

  @override
  String get budgetPacingBehind => 'Behind pace';

  @override
  String get budgetMenu => 'Budget actions';

  @override
  String get budgetCopyNext => 'Start next period';

  @override
  String get budgetCopied => 'Next period started';

  @override
  String get budgetDelete => 'Delete';

  @override
  String get budgetDeleteTitle => 'Delete this budget?';

  @override
  String get budgetDeleteBody =>
      'Its history will be removed. This can\'t be undone.';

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
  String get reportsTitle => 'Reports';

  @override
  String get reportsDonutTitle => 'Spending by category';

  @override
  String get reportsIncomeExpenseTitle => 'Income vs expenses';

  @override
  String get reportsDailySpendTitle => 'Daily spending';

  @override
  String get reportsBudgetOverlayTitle => 'Budget vs actual';

  @override
  String get reportsNetWorthTitle => 'Net worth';

  @override
  String get reportsInsightsTitle => 'Insights';

  @override
  String get reportsInsightsAvgDaily => 'Avg daily spend';

  @override
  String get reportsInsightsBiggestExpense => 'Biggest expense';

  @override
  String get reportsInsightsTopCategory => 'Top category';

  @override
  String get reportsInsightsBusiestDay => 'Busiest day';

  @override
  String get reportsSavingsRateTitle => 'Net savings rate';

  @override
  String get reportsSavingsRateOverall => 'Overall';

  @override
  String get reportsEmpty => 'No data for this period yet.';

  @override
  String get reportsCalendarTitle => 'Spending calendar';

  @override
  String get reportsCalendarSubtitle => 'Daily heatmap of your spending';

  @override
  String get reportsLoadError => 'Couldn\'t load the report.';

  @override
  String get reportsNoBudgets => 'Create a budget to see spend against it.';

  @override
  String get reportsSelectBudget => 'Budget';

  @override
  String get reportsUnnamedBudget => 'Unnamed budget';

  @override
  String get reportsIncome => 'Income';

  @override
  String get reportsExpense => 'Expenses';

  @override
  String get reportsSpent => 'Spent';

  @override
  String get reportsBudget => 'Budget';

  @override
  String get reportsTotal => 'Total';

  @override
  String get reportsUncategorized => 'Uncategorized';

  @override
  String get reportsNetWorthNow => 'Current';

  @override
  String get reportsCurrency => 'Currency';

  @override
  String get reportsPeriodThisMonth => 'This month';

  @override
  String get reportsPeriodLastMonth => 'Last month';

  @override
  String get reportsPeriodLast3Months => 'Last 3 months';

  @override
  String get reportsPeriodLast6Months => 'Last 6 months';

  @override
  String get reportsPeriodYearToDate => 'Year to date';

  @override
  String get reportsPeriodLastYear => 'Last year';

  @override
  String get reportsPeriodAllTime => 'All time';

  @override
  String get reportsPeriodCustom => 'Custom';

  @override
  String reportsPeriodStartValue(String date) {
    return 'Start: $date';
  }

  @override
  String reportsPeriodEndValue(String date) {
    return 'End: $date';
  }

  @override
  String get reportsCompareTitle => 'Period comparison';

  @override
  String get reportsCompareMoM => 'MoM';

  @override
  String get reportsCompareYoY => 'YoY';

  @override
  String get reportsCompareMetric => 'Metric';

  @override
  String get reportsCompareCurrent => 'Current';

  @override
  String get reportsComparePrevious => 'Previous';

  @override
  String get reportsCompareChange => 'Change';

  @override
  String reportsCompareVsPeriod(String period) {
    return 'vs $period';
  }

  @override
  String get reportsCompareUndefined => '—';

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
  String get dashBudgetsTitle => 'Budgets';

  @override
  String get dashSafeToSpendTitle => 'Safe to spend today';

  @override
  String get dashRemaining => 'Remaining';

  @override
  String get dashSeeAllBudgets => 'See all budgets';

  @override
  String get dashNoBudgetsTitle => 'No budgets yet';

  @override
  String get dashNoBudgetsBody =>
      'Create a budget to track your spending against a plan.';

  @override
  String get dashCreateBudget => 'Create your first budget';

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
  String get txNoSelectionTitle => 'Select a transaction';

  @override
  String get txNoSelectionBody =>
      'Tap a transaction in the list to see its details here.';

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

  @override
  String get demoBannerMessage => 'Demo mode — you\'re exploring sample data';

  @override
  String get demoExit => 'Exit demo';

  @override
  String get demoPreparing => 'Preparing demo data…';

  @override
  String get demoSeedFailed => 'Couldn\'t prepare demo data. Please try again.';

  @override
  String get settingsDemoTitle => 'Explore demo data';

  @override
  String get settingsDemoSubtitle =>
      'Try the app with 6 months of sample data — your real data stays untouched';

  @override
  String get setupExploreDemo => 'Just looking around? Explore with demo data';

  @override
  String get budgetReportMenu => 'Budget vs actual';

  @override
  String get budgetReportTitle => 'Budget vs actual';

  @override
  String get budgetReportCategory => 'Category';

  @override
  String get budgetReportBudgeted => 'Budgeted';

  @override
  String get budgetReportActual => 'Actual';

  @override
  String get budgetReportVariance => 'Variance';

  @override
  String get budgetReportPercentUsed => '% used';

  @override
  String get budgetReportTotal => 'Total';

  @override
  String get budgetReportEmpty => 'No spending in this period yet.';

  @override
  String get budgetReportLoadError => 'Couldn\'t load the report.';

  @override
  String get calendarTitle => 'Calendar';

  @override
  String get calendarPreviousMonth => 'Previous month';

  @override
  String get calendarNextMonth => 'Next month';

  @override
  String get calendarEmptyTitle => 'No transactions this month';

  @override
  String get calendarEmptyBody =>
      'Add a transaction to start seeing your spending heatmap.';

  @override
  String get calendarLoadError => 'Couldn\'t load the calendar.';

  @override
  String get calendarToday => 'Today';

  @override
  String get calendarDayEmpty => 'No transactions on this day.';

  @override
  String get calendarDayIncome => 'Income';

  @override
  String get calendarDayExpenses => 'Expenses';

  @override
  String get calendarDayNet => 'Net';

  @override
  String get reportsExportMenu => 'Export';

  @override
  String get reportsExportPdf => 'Export as PDF';

  @override
  String get reportsExportCsv => 'Export as CSV';

  @override
  String get reportsExporting => 'Preparing your export…';

  @override
  String get reportsExportFailed =>
      'Couldn\'t create the export. Please try again.';

  @override
  String get reportsExportPdfTitle => 'Spending report';

  @override
  String get reportsExportSummary => 'Summary';

  @override
  String get reportsExportNet => 'Net';

  @override
  String get reportsExportCategory => 'Category';

  @override
  String get reportsExportAmount => 'Amount';

  @override
  String get reportsExportShare => 'Share';

  @override
  String get reportsExportCharts => 'Charts';

  @override
  String get nlQuickAddTypeIt => 'Type it instead';

  @override
  String get nlQuickAddHint =>
      'Describe it, e.g. “coffee 4.50 at Starbucks yesterday”';

  @override
  String get nlQuickAddParse => 'Parse';

  @override
  String get nlQuickAddBackToForm => 'Back to form';

  @override
  String get nlQuickAddCouldNotUnderstand =>
      'Couldn\'t understand that. Try including an amount, like “coffee 4.50”.';

  @override
  String get nlQuickAddUseAsNote => 'Use text as note';

  @override
  String get nlQuickAddReviewTitle =>
      'Got it — review the details, then tap Save.';

  @override
  String get settingsNlQuickAddTitle => 'Natural-language quick add';

  @override
  String get settingsNlQuickAddSubtitle =>
      'Type “coffee 4.50 at Starbucks yesterday” to prefill a transaction. Parsing is grammar-based and fully offline — nothing is ever uploaded.';

  @override
  String get notifTitle => 'Notifications';

  @override
  String get notifMaster => 'Notifications';

  @override
  String get notifMasterSubtitle =>
      'Allow BudgetWise to send reminders and alerts';

  @override
  String get notifTypesSection => 'Notification types';

  @override
  String get notifBillReminders => 'Bill reminders';

  @override
  String get notifBillRemindersSubtitle => 'Reminders before bills are due';

  @override
  String get notifBudgetAlerts => 'Budget alerts';

  @override
  String get notifBudgetAlertsSubtitle =>
      'Alerts when budgets cross thresholds';

  @override
  String get notifDigest => 'Spending digest';

  @override
  String get notifDigestSubtitle => 'A summary of your spending';

  @override
  String get notifRecurringPosted => 'Recurring transactions';

  @override
  String get notifRecurringPostedSubtitle =>
      'Notices when recurring transactions post';

  @override
  String get notifQuietHoursSection => 'Quiet hours';

  @override
  String get notifQuietHours => 'Quiet hours';

  @override
  String get notifQuietHoursSubtitle =>
      'Shift notifications to the end of quiet hours';

  @override
  String get notifQuietHoursStart => 'Starts';

  @override
  String get notifQuietHoursEnd => 'Ends';

  @override
  String get notifDigestSection => 'Digest';

  @override
  String get notifDigestTime => 'Digest time';

  @override
  String get notifBillReminderSection => 'Bill reminders';

  @override
  String get notifBillReminderDaysTitle => 'Remind me';

  @override
  String notifBillReminderDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days before',
      one: '1 day before',
      zero: 'Same day',
    );
    return '$_temp0';
  }

  @override
  String get notifBillReminderTime => 'Reminder time';

  @override
  String get notifDigestFrequency => 'Frequency';

  @override
  String get notifDigestDaily => 'Daily';

  @override
  String get notifDigestWeekly => 'Weekly';

  @override
  String get notifBillReminderDefaultTitle => 'Bill reminder';

  @override
  String notifBillReminderBodyToday(String amount) {
    return '$amount due today';
  }

  @override
  String notifBillReminderBodyTomorrow(String amount) {
    return '$amount due tomorrow';
  }

  @override
  String notifBillReminderBodyDays(String amount, int days) {
    return '$amount due in $days days';
  }

  @override
  String get notifBudgetAlertTitle => 'Budget alert';

  @override
  String notifBudgetAlertBody(String name, String percent) {
    return 'Budget \'$name\' reached $percent';
  }

  @override
  String get notifUnnamedBudget => 'Untitled budget';

  @override
  String get notifDigestTitleDaily => 'Daily digest';

  @override
  String get notifDigestTitleWeekly => 'Weekly digest';

  @override
  String notifDigestSpend(String spend) {
    return 'Yesterday you spent $spend';
  }

  @override
  String get notifDigestNoSpend => 'No spending yesterday';

  @override
  String notifDigestBudgetRemaining(String name, String amount) {
    return '$name: $amount remaining';
  }

  @override
  String notifDigestBudgetOver(String name, String amount) {
    return '$name: $amount over budget';
  }

  @override
  String get notifRecurringPostedTitle => 'Recurring transactions posted';

  @override
  String notifRecurringPostedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recurring transactions were posted',
      one: '1 recurring transaction was posted',
    );
    return '$_temp0';
  }

  @override
  String get notifAskFirstSummaryTitle => 'Confirm recurring transactions';

  @override
  String notifAskFirstSummaryBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions need your confirmation',
      one: '1 transaction needs your confirmation',
    );
    return '$_temp0';
  }

  @override
  String get notifPermissionDenied => 'Notification permission was denied';

  @override
  String get notifOpenSettings => 'Open settings';

  @override
  String get notifChannelBillReminders => 'Bill reminders';

  @override
  String get notifChannelBillRemindersDesc => 'Reminders for upcoming bills';

  @override
  String get notifChannelBudgetAlerts => 'Budget alerts';

  @override
  String get notifChannelBudgetAlertsDesc =>
      'Alerts when a budget crosses a threshold';

  @override
  String get notifChannelDigest => 'Spending digest';

  @override
  String get notifChannelDigestDesc => 'Daily or weekly spending summary';

  @override
  String get notifChannelRecurringPosted => 'Recurring transactions';

  @override
  String get notifChannelRecurringPostedDesc =>
      'Notices when a recurring transaction is posted';

  @override
  String get notifChannelAutoBackup => 'Automatic backups';

  @override
  String get notifChannelAutoBackupDesc => 'Weekly automatic-backup reminders';

  @override
  String get notifAutoBackup => 'Automatic backups';

  @override
  String get notifAutoBackupSubtitle => 'Weekly backup reminders';

  @override
  String get notifAutoBackupTitle => 'Time for your weekly backup';

  @override
  String get notifAutoBackupBody => 'Open BudgetWise to back up your data';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsNotificationsTitle => 'Notifications';

  @override
  String get settingsNotificationsSubtitle =>
      'Reminders, alerts and quiet hours';

  @override
  String get privacyToggleOn => 'Hide amounts';

  @override
  String get privacyToggleOff => 'Show amounts';

  @override
  String get privacyToggleDescription =>
      'Hide all money amounts in the app. Tap again to show them.';

  @override
  String get billsTitle => 'Upcoming bills';

  @override
  String get billsOverdue => 'Overdue';

  @override
  String get billsUpcoming => 'Upcoming';

  @override
  String get billsPaid => 'Paid';

  @override
  String get billsMarkPaid => 'Mark paid';

  @override
  String get billsMarkedPaid => 'Marked as paid';

  @override
  String get billsDueToday => 'Due today';

  @override
  String get billsDueTomorrow => 'Due tomorrow';

  @override
  String billsDueInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count days',
    );
    return '$_temp0';
  }

  @override
  String billsOverdueByDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days overdue',
      one: '1 day overdue',
    );
    return '$_temp0';
  }

  @override
  String billsDueOn(String date) {
    return 'Due $date';
  }

  @override
  String billsPaidOn(String date) {
    return 'Paid $date';
  }

  @override
  String get billsUnnamedRule => 'Unnamed bill';

  @override
  String get billsEmptyNoRulesTitle => 'No recurring bills';

  @override
  String get billsEmptyNoRulesBody =>
      'Bills you set up as recurring rules will appear here with their due dates.';

  @override
  String get billsEmptyCaughtUpTitle => 'All caught up';

  @override
  String get billsEmptyCaughtUpBody => 'No bills due in the next 30 days.';

  @override
  String get billsLoadError => 'Couldn\'t load bills';

  @override
  String get subTitle => 'Subscriptions';

  @override
  String get subMonthlyBurn => 'Monthly burn';

  @override
  String get subYearlyBurn => 'Yearly burn';

  @override
  String get subMonthlyGroup => 'Monthly';

  @override
  String get subYearlyGroup => 'Yearly';

  @override
  String get subOtherGroup => 'Other';

  @override
  String get subOtherRules => 'Other recurring rules';

  @override
  String get subSubscriptionSwitch => 'Subscription';

  @override
  String get subUnnamedRule => 'Unnamed subscription';

  @override
  String get subDaily => 'Daily';

  @override
  String get subWeekly => 'Weekly';

  @override
  String get subMonthly => 'Monthly';

  @override
  String get subYearly => 'Yearly';

  @override
  String subEveryNDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count days',
    );
    return '$_temp0';
  }

  @override
  String subEveryNWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks',
    );
    return '$_temp0';
  }

  @override
  String subEveryNMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count months',
    );
    return '$_temp0';
  }

  @override
  String subEveryNYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count years',
    );
    return '$_temp0';
  }

  @override
  String get subEmptyNoRulesTitle => 'No recurring rules';

  @override
  String get subEmptyNoRulesBody =>
      'Recurring rules you create will appear here. Flag them as subscriptions to track what they cost.';

  @override
  String get subEmptyNoSubscriptionsTitle => 'No subscriptions yet';

  @override
  String get subEmptyNoSubscriptionsBody =>
      'Turn on the Subscription switch on a recurring rule below to see its monthly and yearly cost here.';

  @override
  String get subLoadError => 'Couldn\'t load subscriptions';

  @override
  String get goalTitle => 'Savings goals';

  @override
  String get goalAdd => 'New goal';

  @override
  String get goalArchived => 'Archived goals';

  @override
  String get goalEmptyTitle => 'No savings goals yet';

  @override
  String get goalEmptyBody =>
      'Create a goal to start tracking your savings progress.';

  @override
  String get goalLoadFailed => 'Couldn\'t load goals';

  @override
  String goalOf(String saved, String target) {
    return '$saved of $target';
  }

  @override
  String goalTargetDateLabel(String date) {
    return 'Target: $date';
  }

  @override
  String get goalComplete => 'Goal reached';

  @override
  String goalRemainingToGo(String amount) {
    return '$amount to go';
  }

  @override
  String goalOverTarget(String amount) {
    return '$amount over target';
  }

  @override
  String get goalName => 'Goal name';

  @override
  String get goalNameRequired => 'Enter a name for the goal';

  @override
  String get goalTargetAmount => 'Target amount';

  @override
  String get goalAmountInvalid => 'Enter a valid amount greater than zero';

  @override
  String get goalCurrency => 'Currency';

  @override
  String get goalTargetDate => 'Target date';

  @override
  String get goalNoTargetDate => 'No target date';

  @override
  String get goalClearDate => 'Clear date';

  @override
  String get goalLinkedAccount => 'Linked account';

  @override
  String get goalNoLinkedAccount => 'No linked account';

  @override
  String get goalIcon => 'Icon';

  @override
  String get goalColor => 'Color';

  @override
  String get goalSave => 'Save goal';

  @override
  String get goalSaveFailed =>
      'Couldn\'t save the goal. Check the values and try again.';

  @override
  String get goalEdit => 'Edit goal';

  @override
  String get goalNew => 'New goal';

  @override
  String get goalHistory => 'History';

  @override
  String get goalHistoryEmpty => 'No contributions yet.';

  @override
  String get goalHistoryShowMore => 'Show more';

  @override
  String get goalContribute => 'Contribute';

  @override
  String get goalWithdraw => 'Withdraw';

  @override
  String get goalArchive => 'Archive goal';

  @override
  String get goalUnarchive => 'Unarchive goal';

  @override
  String get goalDelete => 'Delete goal';

  @override
  String get goalDeleteTitle => 'Delete this goal?';

  @override
  String get goalDeleteBody =>
      'This permanently deletes the goal and all of its contributions.';

  @override
  String get goalDeleteContributionTitle => 'Delete this entry?';

  @override
  String get goalDeleteContributionBody =>
      'This permanently deletes the contribution.';

  @override
  String get goalLinked => 'Linked';

  @override
  String get goalContributeTitle => 'Add contribution';

  @override
  String get goalWithdrawTitle => 'Withdraw';

  @override
  String get goalEditContributionTitle => 'Edit entry';

  @override
  String get goalAmount => 'Amount';

  @override
  String get goalDate => 'Date';

  @override
  String get goalNote => 'Note (optional)';

  @override
  String get goalLinkTransaction => 'Link a transaction';

  @override
  String get goalChangeTransaction => 'Change transaction';

  @override
  String get goalUnlinkTransaction => 'Unlink';

  @override
  String get goalPickTransactionTitle => 'Choose a transaction';

  @override
  String get goalLinkCurrencyMismatch =>
      'That transaction uses a different currency than the goal.';

  @override
  String get goalWithdrawTooMuch =>
      'You can\'t withdraw more than the saved amount.';

  @override
  String get goalProjectionTitle => 'On-track projection';

  @override
  String get goalRequiredMonthly => 'Needed per month';

  @override
  String get goalActualPace => 'Your pace';

  @override
  String get goalProjectedCompletion => 'Projected completion';

  @override
  String get goalOnTrack => 'On track';

  @override
  String get goalOffTrack => 'Off track';

  @override
  String get goalNoPace => 'No saving history yet';

  @override
  String get goalNoTargetDateHint =>
      'Add a target date to see the required monthly saving.';

  @override
  String get goalPastDue => 'Past the target date';

  @override
  String get goalFunded => 'Funded';

  @override
  String get notifGoalMilestones => 'Goal milestones';

  @override
  String get notifGoalMilestonesSubtitle =>
      'Alerts when a savings goal reaches 25%, 50%, 75% or 100%';

  @override
  String get notifChannelGoalMilestones => 'Goal milestones';

  @override
  String get notifChannelGoalMilestonesDesc =>
      'Milestone alerts for savings goals';

  @override
  String get notifGoalMilestoneTitle => 'Savings goal milestone';

  @override
  String notifGoalMilestoneBody(String name, String percent) {
    return 'Goal \'$name\' reached $percent';
  }

  @override
  String get dashGoalsTitle => 'Savings goals';

  @override
  String get dashGoalsViewAll => 'View all goals';

  @override
  String get dashGoalsEmpty => 'No savings goals yet';

  @override
  String get dashGoalsCreate => 'Create a goal';

  @override
  String get goalArchivedEmpty => 'No archived goals.';

  @override
  String get debtTitle => 'Debts';

  @override
  String get debtAdd => 'Add debt';

  @override
  String get debtEmptyTitle => 'No open debts';

  @override
  String get debtEmptyBody =>
      'Record money you lent to someone or borrowed from them, and track repayments here.';

  @override
  String get debtClosedEmptyTitle => 'No closed debts';

  @override
  String get debtClosedEmptyBody => 'Debts you close stay here for history.';

  @override
  String get debtLoadFailed => 'Could not load debts.';

  @override
  String get debtFilterOpen => 'Open';

  @override
  String get debtFilterClosed => 'Closed';

  @override
  String get debtFilterAll => 'All';

  @override
  String get debtFilterLent => 'Lent';

  @override
  String get debtFilterBorrowed => 'Borrowed';

  @override
  String get debtLent => 'Lent';

  @override
  String get debtBorrowed => 'Borrowed';

  @override
  String get debtStatusOpen => 'Open';

  @override
  String get debtStatusClosed => 'Closed';

  @override
  String get debtOverdue => 'Overdue';

  @override
  String get debtNew => 'New debt';

  @override
  String get debtEdit => 'Edit debt';

  @override
  String get debtSave => 'Save debt';

  @override
  String get debtSaveFailed =>
      'Could not save the debt. Check the amount and try again.';

  @override
  String get debtCounterparty => 'Counterparty';

  @override
  String get debtCounterpartyRequired => 'Enter who the debt is with';

  @override
  String get debtAmount => 'Amount';

  @override
  String get debtAmountInvalid => 'Enter a valid positive amount';

  @override
  String get debtCurrency => 'Currency';

  @override
  String get debtDate => 'Date';

  @override
  String get debtDueDate => 'Due date';

  @override
  String get debtNoDueDate => 'No due date';

  @override
  String get debtNoDueDateLabel => 'No due date';

  @override
  String get debtClearDueDate => 'Clear due date';

  @override
  String get debtNote => 'Note';

  @override
  String get debtRemaining => 'Remaining';

  @override
  String get debtOriginal => 'Principal';

  @override
  String get debtPaid => 'Paid';

  @override
  String debtDueOn(String date) {
    return 'Due $date';
  }

  @override
  String get debtDueToday => 'Due today';

  @override
  String debtOverdueByDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days overdue',
      one: '1 day overdue',
    );
    return '$_temp0';
  }

  @override
  String get debtClose => 'Close debt';

  @override
  String get debtReopen => 'Reopen debt';

  @override
  String get debtCloseTitle => 'Close this debt?';

  @override
  String get debtCloseBody =>
      'The debt will be kept for history. You can reopen it later.';

  @override
  String debtCloseBodyWithRemainder(String amount) {
    return 'The remaining $amount will be marked as forgiven. The debt will be kept for history, and you can reopen it later.';
  }

  @override
  String get debtDelete => 'Delete debt';

  @override
  String get debtDeleteTitle => 'Delete this debt?';

  @override
  String get debtDeleteBody =>
      'The debt and all of its payments will be permanently deleted.';

  @override
  String get debtRecordPayment => 'Record payment';

  @override
  String get debtPaymentTitle => 'Record payment';

  @override
  String get debtEditPaymentTitle => 'Edit payment';

  @override
  String get debtPaymentAmount => 'Payment amount';

  @override
  String get debtPaymentDate => 'Payment date';

  @override
  String get debtPaymentNote => 'Note';

  @override
  String get debtLinkTransaction => 'Link a transaction';

  @override
  String get debtPickTransactionTitle => 'Link a transaction';

  @override
  String get debtLinked => 'Linked';

  @override
  String get debtUnlinkTransaction => 'Unlink';

  @override
  String get debtLinkCurrencyMismatch =>
      'The linked transaction must use the debt\'s currency';

  @override
  String get debtDeletePaymentTitle => 'Delete this payment?';

  @override
  String get debtDeletePaymentBody =>
      'The payment will be removed and the remaining balance recalculated.';

  @override
  String get debtHistory => 'Payment history';

  @override
  String get debtHistoryEmpty => 'No payments recorded yet.';

  @override
  String get debtHistoryShowMore => 'Show more';

  @override
  String get dashDebtsTitle => 'Debts';

  @override
  String get dashDebtsLent => 'Lent out';

  @override
  String get dashDebtsBorrowed => 'Borrowed';

  @override
  String get dashDebtsViewAll => 'View all debts';

  @override
  String get dashDebtsEmpty => 'No debts tracked';

  @override
  String get dashDebtsCreate => 'Record a debt';

  @override
  String get settingsImportTitle => 'Import CSV';

  @override
  String get settingsImportSubtitle =>
      'Import transactions from a bank CSV file';

  @override
  String get importTitle => 'Import transactions';

  @override
  String get importStepFile => 'File';

  @override
  String get importStepMapping => 'Columns';

  @override
  String get importStepPreview => 'Preview';

  @override
  String get importStepDuplicates => 'Duplicates';

  @override
  String get importStepReview => 'Review';

  @override
  String get importPickFile => 'Choose CSV file';

  @override
  String get importNoFile => 'No file chosen yet.';

  @override
  String importFileRows(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count data rows',
      one: '1 data row',
      zero: 'No data rows',
    );
    return '$_temp0';
  }

  @override
  String importFileColumns(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columns',
      one: '1 column',
      zero: 'No columns',
    );
    return '$_temp0';
  }

  @override
  String importDetectedDelimiter(Object delimiter) {
    return 'Detected delimiter: $delimiter';
  }

  @override
  String get importSuggestedMapping =>
      'Column mapping was guessed from the header row - check it on the next step.';

  @override
  String get importFileTooLarge =>
      'The file is too large to import (10 MB max).';

  @override
  String get importFileUnreadable =>
      'The file could not be read as a CSV file.';

  @override
  String get importDelimiter => 'Delimiter';

  @override
  String get importDelimiterAuto => 'Auto-detect';

  @override
  String get importDelimiterComma => 'Comma (,)';

  @override
  String get importDelimiterSemicolon => 'Semicolon (;)';

  @override
  String get importDelimiterTab => 'Tab';

  @override
  String get importHasHeader => 'First row is a header';

  @override
  String get importTargetAccount => 'Target account';

  @override
  String get importTargetAccountHint =>
      'Imported transactions go into this account.';

  @override
  String get importSelectAccount => 'Select account';

  @override
  String get importDateFormat => 'Date format';

  @override
  String get importDateFormatCustom => 'Custom pattern...';

  @override
  String get importCustomPattern => 'Custom date pattern';

  @override
  String get importCustomPatternHint => 'e.g. yyyy-MM-dd';

  @override
  String get importAmountMode => 'Amount format';

  @override
  String get importAmountModeDecimal => 'Decimal (12.50)';

  @override
  String get importAmountModeMinor => 'Minor units (1250)';

  @override
  String get importDecimalSeparator => 'Decimal separator';

  @override
  String get importThousandsSeparator => 'Thousands separator';

  @override
  String get importThousandsNone => 'None';

  @override
  String get importThousandsSpace => 'Space';

  @override
  String get importThousandsApostrophe => 'Apostrophe (\')';

  @override
  String get importSignConvention => 'Amount sign convention';

  @override
  String get importSignSigned => 'Signed (negative = expense)';

  @override
  String get importSignDebitCredit => 'Debit / credit columns';

  @override
  String get importSignPositive => 'Always positive';

  @override
  String get importTypeSource => 'Transaction type';

  @override
  String get importTypeFixed => 'Same type for all rows';

  @override
  String get importTypeColumn => 'From a column';

  @override
  String get importTypeExpense => 'Expense';

  @override
  String get importTypeIncome => 'Income';

  @override
  String get importTypeValueUnmapped => 'Not mapped';

  @override
  String get importColumnDate => 'Date column';

  @override
  String get importColumnAmount => 'Amount column';

  @override
  String get importColumnDebit => 'Debit column';

  @override
  String get importColumnCredit => 'Credit column';

  @override
  String get importColumnType => 'Type column';

  @override
  String get importColumnPayee => 'Payee column';

  @override
  String get importColumnNote => 'Note column';

  @override
  String get importColumnCategory => 'Category column';

  @override
  String get importColumnAccount => 'Account column';

  @override
  String get importNoColumn => '-';

  @override
  String importColumnNumbered(Object number) {
    return 'Column $number';
  }

  @override
  String get importSampleRows => 'Sample rows';

  @override
  String importPreviewValid(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count valid rows',
      one: '1 valid row',
      zero: 'No valid rows',
    );
    return '$_temp0';
  }

  @override
  String importPreviewErrors(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows with errors',
      one: '1 row with errors',
      zero: 'No errors',
    );
    return '$_temp0';
  }

  @override
  String importPreviewDuplicates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duplicates',
      one: '1 duplicate',
      zero: 'No duplicates',
    );
    return '$_temp0';
  }

  @override
  String get importPreviewHint => 'Rows with errors are skipped automatically.';

  @override
  String get importNoErrors => 'All rows parsed cleanly.';

  @override
  String importRowNumber(Object number) {
    return 'Row $number';
  }

  @override
  String get importPreviewShowMore => 'Show more';

  @override
  String importRowErrorEmptyDate(Object row) {
    return 'Row $row: date is blank.';
  }

  @override
  String importRowErrorInvalidDate(Object row) {
    return 'Row $row: date does not match the selected format.';
  }

  @override
  String importRowErrorEmptyAmount(Object row) {
    return 'Row $row: amount is blank.';
  }

  @override
  String importRowErrorInvalidAmount(Object row) {
    return 'Row $row: amount is not a number.';
  }

  @override
  String importRowErrorZeroAmount(Object row) {
    return 'Row $row: amount is zero.';
  }

  @override
  String importRowErrorNegativeAmount(Object row) {
    return 'Row $row: amount is negative.';
  }

  @override
  String importRowErrorAmbiguousAmount(Object row) {
    return 'Row $row: both debit and credit have amounts.';
  }

  @override
  String importRowErrorEmptyType(Object row) {
    return 'Row $row: type is blank.';
  }

  @override
  String importRowErrorUnmappedType(Object row) {
    return 'Row $row: type value is not mapped to expense or income.';
  }

  @override
  String importRowErrorTransferNotSupported(Object row) {
    return 'Row $row: transfers cannot be imported.';
  }

  @override
  String importRowErrorUnknownAccount(Object row) {
    return 'Row $row: the account does not exist.';
  }

  @override
  String importRowWarningUnknownCategory(Object name, Object row) {
    return 'Row $row: category \"$name\" is unknown - imports uncategorized.';
  }

  @override
  String get importDuplicatesHint =>
      'These rows look like transactions you already have. Unchecked rows are skipped.';

  @override
  String get importDuplicatesEmpty => 'No duplicates found.';

  @override
  String get importDuplicateExisting => 'Already in BudgetWise';

  @override
  String get importDuplicateWithinFile => 'Duplicate within this file';

  @override
  String get importIncludeDuplicate => 'Import anyway';

  @override
  String importReviewSummary(Object account, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows',
      one: '1 row',
      zero: 'No rows',
    );
    return '$_temp0 will be imported into $account.';
  }

  @override
  String importReviewSkipped(Object count) {
    return '$count rows will be skipped.';
  }

  @override
  String get importButton => 'Import';

  @override
  String get importImporting => 'Importing...';

  @override
  String get importDone => 'Done';

  @override
  String get importStartOver => 'Import another file';

  @override
  String importResult(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions imported',
      one: '1 transaction imported',
      zero: 'No transactions imported',
    );
    return '$_temp0';
  }

  @override
  String importResultSkipped(Object count) {
    return '$count skipped.';
  }

  @override
  String get importFailed => 'Import failed. Please try again.';

  @override
  String get importContinue => 'Continue';

  @override
  String get importBack => 'Back';

  @override
  String get importConfigErrorDateColumnRequired => 'Select a date column.';

  @override
  String get importConfigErrorAmountColumnRequired =>
      'Select an amount column.';

  @override
  String get importConfigErrorDebitCreditColumnsRequired =>
      'Select a debit or a credit column.';

  @override
  String get importConfigErrorTypeColumnRequired => 'Select a type column.';

  @override
  String get importConfigErrorSeparatorConflict =>
      'Decimal and thousands separators must differ.';

  @override
  String get importConfigErrorDateFormatRequired =>
      'Enter a date format pattern.';

  @override
  String get importConfigErrorColumnOutOfRange =>
      'A mapped column is outside the file.';

  @override
  String get importConfigErrorTargetAccountRequired =>
      'Select a target account.';

  @override
  String get importConfigErrorNoDataRows => 'The file contains no data rows.';

  @override
  String get importPreviewFailed =>
      'Could not build the preview. Please try again.';

  @override
  String get importSectionFormat => 'File format';

  @override
  String get importSectionColumns => 'Column mapping';

  @override
  String importFileChosen(Object name) {
    return 'File: $name';
  }

  @override
  String importDuplicateSubtitle(Object date, Object reason, Object type) {
    return '$date · $type · $reason';
  }

  @override
  String get exportCsv => 'Export as CSV';

  @override
  String get exportStatement => 'Export statement';

  @override
  String get exporting => 'Exporting…';

  @override
  String get exportFailed => 'Export failed. Please try again.';

  @override
  String get stmtTitle => 'Account statement';

  @override
  String get stmtAccount => 'Account';

  @override
  String get stmtCurrency => 'Currency';

  @override
  String get stmtDate => 'Date';

  @override
  String get stmtDescription => 'Description';

  @override
  String get stmtType => 'Type';

  @override
  String get stmtAmount => 'Amount';

  @override
  String get stmtBalance => 'Balance';

  @override
  String get stmtOpeningBalance => 'Opening balance';

  @override
  String get stmtClosingBalance => 'Closing balance';

  @override
  String get stmtNoTransactions => 'No transactions in this period.';

  @override
  String get settingsBackupTitle => 'Backup & restore';

  @override
  String get settingsBackupSubtitle => 'Back up or restore your data';

  @override
  String get backupTitle => 'Backup & restore';

  @override
  String get backupNow => 'Back up now';

  @override
  String get backupNowSubtitle =>
      'Save your database and attachments to a single file';

  @override
  String get backupEncrypt => 'Encrypt with password';

  @override
  String get backupEncryptSubtitle =>
      'Protect the backup with AES-256 encryption';

  @override
  String get backupPassword => 'Password';

  @override
  String get backupPasswordConfirm => 'Confirm password';

  @override
  String get backupPasswordsMismatch => 'Passwords do not match';

  @override
  String get backupPasswordRequired => 'Enter a password';

  @override
  String get backupSave => 'Save to files';

  @override
  String get backupShare => 'Share';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String get backupShared => 'Backup shared';

  @override
  String backupFailedDetail(String reason) {
    return 'Backup failed: $reason';
  }

  @override
  String get backupCancel => 'Cancel';

  @override
  String get restoreSectionTitle => 'Restore';

  @override
  String get restoreSubtitle => 'Restore from a backup file';

  @override
  String get restorePick => 'Choose backup file';

  @override
  String get restorePasswordTitle => 'Enter backup password';

  @override
  String get restorePasswordSubtitle => 'This backup is encrypted';

  @override
  String get restoreUnlock => 'Unlock';

  @override
  String get restoreConfirmTitle => 'Restore this backup?';

  @override
  String restoreConfirmCreated(String date) {
    return 'Created $date';
  }

  @override
  String restoreConfirmSchema(int version) {
    return 'Schema version $version';
  }

  @override
  String get restoreConfirmEncrypted => 'Encrypted backup';

  @override
  String get restoreConfirmUnencrypted => 'Unencrypted backup';

  @override
  String get restoreSafetyNote =>
      'Your current data will be replaced. A safety copy is kept automatically.';

  @override
  String get restoreConfirm => 'Restore';

  @override
  String get restoreSuccess => 'Restore complete';

  @override
  String restoreFailedDetail(String reason) {
    return 'Restore failed: $reason';
  }

  @override
  String get backupErrorNotABackup => 'This file is not a BudgetWise backup.';

  @override
  String get backupErrorNeedsPassword =>
      'This backup is encrypted. Enter the password.';

  @override
  String get backupErrorWrongPasswordOrCorrupt =>
      'Wrong password, or the backup file is damaged.';

  @override
  String get backupErrorCorrupt =>
      'This backup file is damaged and cannot be restored.';

  @override
  String get backupErrorNewerSchema =>
      'This backup was made by a newer version of BudgetWise. Update the app to restore it.';

  @override
  String get backupErrorIo => 'A file error interrupted the operation.';

  @override
  String get backupAutoTitle => 'Automatic backups';

  @override
  String get backupAutoSubtitle => 'Weekly backups to a folder you choose';

  @override
  String get autoBackupStateOn => 'On';

  @override
  String get autoBackupStateOff => 'Off';

  @override
  String get autoBackupEnabled => 'Automatic backup';

  @override
  String get autoBackupEnabledSubtitle =>
      'Back up your data automatically every week';

  @override
  String get autoBackupUnencryptedNote =>
      'Automatic backups are stored unencrypted.';

  @override
  String get autoBackupDay => 'Day';

  @override
  String get autoBackupTime => 'Time';

  @override
  String get autoBackupFolder => 'Backup folder';

  @override
  String get autoBackupFolderDefault => 'Default folder';

  @override
  String get autoBackupFolderChange => 'Change';

  @override
  String get autoBackupPickFolder => 'Choose backup folder';

  @override
  String get autoBackupKeepCount => 'Backups to keep';

  @override
  String get autoBackupKeepCountHint =>
      'Older automatic backups are deleted automatically';

  @override
  String get autoBackupLastBackup => 'Last backup';

  @override
  String get autoBackupNextBackup => 'Next backup';

  @override
  String get autoBackupNever => 'Never';

  @override
  String get autoBackupRunNow => 'Back up now';

  @override
  String get autoBackupRunning => 'Creating backup…';

  @override
  String get autoBackupDone => 'Backup saved';

  @override
  String get autoBackupErrorBackupFailed =>
      'The automatic backup could not be created. Automatic backups stay on — try again later.';

  @override
  String get autoBackupErrorUnknown =>
      'Automatic backup failed for an unknown reason.';

  @override
  String get autoBackupErrorFolderUnwritable =>
      'The backup folder can’t be written to. Automatic backups were turned off — choose a folder you can write to, then turn them back on.';

  @override
  String get autoBackupReminderNeedsNotifications =>
      'The weekly reminder needs notifications turned on.';

  @override
  String get backupWorking => 'Working…';

  @override
  String get lockSubtitle => 'Enter your PIN to unlock BudgetWise';

  @override
  String get lockWrongPin => 'Wrong PIN — try again';

  @override
  String get lockForgotPin => 'Forgot PIN?';

  @override
  String get lockUseBiometrics => 'Use biometrics';

  @override
  String get lockBiometricReason => 'Unlock BudgetWise';

  @override
  String lockPinDotsLabel(Object entered, Object total) {
    return '$entered of $total digits entered';
  }

  @override
  String get lockSetPinTitle => 'Set a PIN';

  @override
  String get lockSetPinSubtitle => 'Choose a 6-digit PIN to protect the app';

  @override
  String get lockConfirmPinTitle => 'Confirm your PIN';

  @override
  String get lockConfirmPinSubtitle => 'Enter the same PIN again';

  @override
  String get lockPinsMismatch => 'PINs don’t match — try again';

  @override
  String get lockVerifyPinTitle => 'Enter your PIN';

  @override
  String get lockVerifyPinSubtitle => 'Enter your current PIN to continue';

  @override
  String get lockChangePin => 'Change PIN';

  @override
  String get lockForgotTitle => 'Forgot your PIN?';

  @override
  String get lockForgotBody1 =>
      'The only way back in is to erase all BudgetWise data on this device and start over. Transactions, budgets, goals, backups stored on this device, and settings will be permanently deleted.';

  @override
  String get lockForgotContinue => 'Erase everything';

  @override
  String get lockForgotTitle2 => 'Erase all data?';

  @override
  String get lockForgotBody2 =>
      'This is the last warning — there is no undo. Erase everything and return to the setup wizard?';

  @override
  String get lockForgotConfirm => 'Yes, erase everything';

  @override
  String get lockWiping => 'Erasing…';

  @override
  String get settingsSecurityTitle => 'App lock & security';

  @override
  String get settingsSecuritySubtitle => 'PIN, biometrics, and auto-lock';

  @override
  String get securityLockEnabled => 'App lock';

  @override
  String get securityLockEnabledSubtitle => 'Require a PIN to open the app';

  @override
  String get securityAutoLock => 'Lock automatically';

  @override
  String get securityAutoLockImmediate => 'Immediately';

  @override
  String securityAutoLockMinutes(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String get securityBiometrics => 'Biometric unlock';

  @override
  String get securityBiometricsSubtitle =>
      'Use fingerprint or face unlock instead of typing the PIN';

  @override
  String get securityBiometricsUnavailable =>
      'No biometrics set up on this device';

  @override
  String get securityChangePin => 'Change PIN';

  @override
  String get securityForgotPin => 'Forgot PIN';

  @override
  String get securityForgotPinSubtitle => 'Erase all app data and start over';

  @override
  String get notifLockedTitle => 'BudgetWise reminder';

  @override
  String get notifLockedBody => 'Unlock to view the details';

  @override
  String get securityDatabaseEncryption => 'Database encryption';

  @override
  String get securityDatabaseEncryptionOn =>
      'On — the database file is encrypted';

  @override
  String get securityDatabaseEncryptionOff =>
      'Off — the database file is stored as plain SQLite';

  @override
  String get securityEncryptConfirmTitle => 'Encrypt database?';

  @override
  String get securityEncryptConfirmBody =>
      'BudgetWise will encrypt the on-device database with SQLCipher. The encryption key is kept in your device\'s secure storage. This takes a few seconds — keep the app open.';

  @override
  String get securityEncryptConfirmButton => 'Encrypt';

  @override
  String get securityDecryptConfirmTitle => 'Remove encryption?';

  @override
  String get securityDecryptConfirmBody =>
      'The database will be converted back to plain SQLite. Anyone with access to the database file could read it.';

  @override
  String get securityDecryptConfirmButton => 'Remove encryption';

  @override
  String get securityEncryptionWorking => 'Updating database encryption…';

  @override
  String get securityEncryptionEnabled => 'Database encryption enabled';

  @override
  String get securityEncryptionDisabled => 'Database encryption removed';

  @override
  String get securityEncryptionErrorCannotOpen =>
      'The database file can\'t be opened and no encryption key is stored. Restore from a backup to recover.';

  @override
  String get securityEncryptionErrorKeyMismatch =>
      'The stored encryption key doesn\'t open the database. Restore from a backup to recover.';

  @override
  String get securityEncryptionErrorExport =>
      'The database export failed, so encryption was not changed. The original database is untouched.';

  @override
  String get securityEncryptionErrorVerification =>
      'The migrated database failed its integrity check, so encryption was not changed. The original database is untouched.';

  @override
  String get securityEncryptionErrorSwap =>
      'The database file swap failed. The original database was restored where possible — check your data before retrying.';

  @override
  String get securityEncryptionErrorGeneric =>
      'Could not update database encryption. The original database is untouched.';

  @override
  String get settingsGeneralSection => 'General';

  @override
  String get settingsAppearanceSection => 'Appearance';

  @override
  String get settingsDataSection => 'Data';

  @override
  String get settingsAboutSection => 'About';

  @override
  String get settingsPrivacySecuritySection => 'Privacy & security';

  @override
  String get settingsDangerSection => 'Danger zone';

  @override
  String get settingsProfileNameTitle => 'Profile name';

  @override
  String get settingsProfileNameNotSet => 'Not set';

  @override
  String get settingsProfileNameDialogTitle => 'Profile name';

  @override
  String get settingsProfileNameFieldLabel => 'Name';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsLanguageDialogTitle => 'Language';

  @override
  String get settingsLanguageSystem => 'Follow system';

  @override
  String get settingsLocaleNameEn => 'English';

  @override
  String get settingsNumberFormatTitle => 'Number format';

  @override
  String get settingsNumberFormatDialogTitle => 'Number format';

  @override
  String get settingsNumberFormatFollow => 'Follow system';

  @override
  String get settingsNumberFormatUs => '1,234.56';

  @override
  String get settingsNumberFormatEuropean => '1.234,56';

  @override
  String get settingsNumberFormatSpace => '1 234,56';

  @override
  String get settingsMonthStartDayTitle => 'Month start day';

  @override
  String get settingsMonthStartDayDialogTitle => 'Month start day';

  @override
  String settingsMonthStartDayValue(int day) {
    return 'Day $day';
  }

  @override
  String get settingsDefaultCurrencyTitle => 'Default currency';

  @override
  String get settingsDefaultCurrencyDialogTitle => 'Default currency';

  @override
  String get settingsDefaultCurrencySearch => 'Search currencies';

  @override
  String get settingsAppearanceTitle => 'Appearance';

  @override
  String get settingsThemeModeTitle => 'Theme';

  @override
  String get settingsThemeModeSystem => 'System';

  @override
  String get settingsThemeModeLight => 'Light';

  @override
  String get settingsThemeModeDark => 'Dark';

  @override
  String get settingsDynamicColorTitle => 'Dynamic colors';

  @override
  String get settingsDynamicColorSubtitle =>
      'Match your wallpaper colors (Android 12 and up)';

  @override
  String get settingsSeedColorTitle => 'App color';

  @override
  String get settingsSeedColorSubtitle =>
      'Choose the color used across the app';

  @override
  String get settingsPrivacyModeTitle => 'Privacy mode';

  @override
  String get settingsPrivacyModeSubtitle => 'Mask all money amounts in the app';

  @override
  String get settingsCrashReportingTitle => 'Crash reports';

  @override
  String get settingsCrashReportingSubtitle =>
      'Record app crashes on this device to help fix bugs. Off by default.';

  @override
  String get settingsCrashReportingPrivacyNote =>
      'Privacy: reports are stored only on this phone. Nothing is sent anywhere automatically — you choose what to share.';

  @override
  String get settingsCrashReportsRowTitle => 'View crash reports';

  @override
  String get settingsCrashReportsRowSubtitle =>
      'Review, share, or clear saved reports';

  @override
  String get crashReportsTitle => 'Crash reports';

  @override
  String get crashReportsEmptyTitle => 'No crash reports';

  @override
  String get crashReportsEmptyBody =>
      'When crash reporting is on and the app crashes, a report is saved here.';

  @override
  String get crashReportsShare => 'Share';

  @override
  String get crashReportsClear => 'Clear all';

  @override
  String get crashReportsCancel => 'Cancel';

  @override
  String get crashReportsClearTitle => 'Clear crash reports?';

  @override
  String get crashReportsClearBody =>
      'This permanently deletes all saved crash reports from this device.';

  @override
  String get crashReportsCleared => 'Crash reports cleared';

  @override
  String get crashReportsDetails => 'Details';

  @override
  String crashReportSummary(String errorType, String message) {
    return '$errorType: $message';
  }

  @override
  String get settingsAboutTitle => 'About';

  @override
  String get settingsAboutVersion => 'Version';

  @override
  String get settingsAboutLicenses => 'Open-source licenses';

  @override
  String get settingsAboutPrivacyPolicy => 'Privacy policy';

  @override
  String get settingsPrivacyPolicyTitle => 'Privacy policy';

  @override
  String get settingsPrivacyPolicyP1 =>
      'BudgetWise is offline-first: your accounts, transactions, budgets, and settings are stored only on this device. There are no user accounts and nothing is uploaded anywhere.';

  @override
  String get settingsPrivacyPolicyP2 =>
      'The app collects no analytics and includes no tracking SDKs. It never records how you use the app, and no usage data leaves your device.';

  @override
  String get settingsPrivacyPolicyP3 =>
      'Backups and exports only happen when you start them, and the resulting files stay wherever you choose to save or share them. You can protect a manual backup with a password you choose; scheduled automatic backups are saved as plain files in a folder you pick on this device.';

  @override
  String get settingsPrivacyPolicyP4 =>
      'Optional protections — the app lock PIN and the database encryption key — are kept in your device\'s secure storage and never leave it.';

  @override
  String get settingsPrivacyPolicyP5 =>
      'Crash reporting is off by default. If you switch it on under Settings > Privacy & security, the app keeps a short journal of recent crashes on this device only. Nothing is sent anywhere automatically — you choose whether to share a report.';

  @override
  String get settingsPrivacyPolicyP6 =>
      'The optional AI chat is off by default. If you enable it, you supply your own API endpoint and key, and only then do your questions leave this device — to the provider you configured. Everything else, including receipt scanning, categorization, and insights, runs on this device.';

  @override
  String get settingsEraseDataTitle => 'Erase all data';

  @override
  String get settingsEraseDataSubtitle =>
      'Delete every account, transaction, and setting';

  @override
  String get settingsEraseDialogTitle => 'Erase all data?';

  @override
  String get settingsEraseDialogBody =>
      'This permanently deletes all of your accounts, transactions, budgets, goals, debts, and settings from this device. This cannot be undone.';

  @override
  String get settingsEraseContinue => 'Continue';

  @override
  String get settingsEraseDialogTitle2 => 'Are you absolutely sure?';

  @override
  String get settingsEraseDialogBody2 =>
      'There is no way to recover your data afterwards. If you want to keep a copy, back up first.';

  @override
  String get settingsEraseConfirm => 'Erase everything';

  @override
  String get settingsEraseWorking => 'Erasing data…';

  @override
  String settingsDefaultCurrencyValue(String code, String name) {
    return '$code — $name';
  }

  @override
  String get settingsAboutSubtitle => 'Version, licenses, privacy policy';

  @override
  String get keypadBackspace => 'Backspace';

  @override
  String get keypadClear => 'Clear';

  @override
  String get backupShowPassword => 'Show password';

  @override
  String get backupHidePassword => 'Hide password';

  @override
  String get stepperDecrease => 'Decrease';

  @override
  String get stepperIncrease => 'Increase';

  @override
  String get budgetRemoveAllocation => 'Remove category';

  @override
  String goalIconOption(int index) {
    return 'Icon $index';
  }

  @override
  String goalColorOption(String hex) {
    return 'Color $hex';
  }

  @override
  String reportsDonutSemantics(String total) {
    return 'Spending by category chart. Total $total.';
  }

  @override
  String reportsBarsSemantics(String income, String expense) {
    return 'Income versus expenses chart. Total income $income, total expenses $expense.';
  }

  @override
  String reportsDailySpendSemantics(String total) {
    return 'Daily spending chart. Total $total.';
  }

  @override
  String reportsOverlaySemantics(String spent, String budget) {
    return 'Budget progress chart. Spent $spent of $budget.';
  }

  @override
  String reportsNetWorthSemantics(String latest) {
    return 'Net worth trend chart. Latest $latest.';
  }

  @override
  String get settingsColorBlindChartsTitle => 'Color-blind-safe charts';

  @override
  String get settingsColorBlindChartsSubtitle =>
      'Use a palette readable with color vision deficiency';

  @override
  String settingsSeedColorOption(int index) {
    return 'App color $index';
  }

  @override
  String accountsColorOption(String hex) {
    return 'Color $hex';
  }

  @override
  String accountsIconOption(int index) {
    return 'Icon $index';
  }

  @override
  String get lockPinBackspace => 'Delete last digit';

  @override
  String get accountsArchivedEmpty => 'No archived accounts';

  @override
  String get accountsArchivedEmptyBody =>
      'Accounts you archive will appear here.';

  @override
  String get budgetArchivedEmptyBody => 'Budgets you archive will appear here.';

  @override
  String get goalArchivedEmptyBody => 'Goals you archive will appear here.';

  @override
  String get settingsHapticsTitle => 'Haptic feedback';

  @override
  String get settingsHapticsSubtitle =>
      'Subtle vibrations on taps, saves, and confirmations';

  @override
  String get tipBudgetsTitle => 'Spend against a plan';

  @override
  String get tipBudgetsBody =>
      'Budgets track your spending against a plan — tap + to create one.';

  @override
  String get tipReportsTitle => 'See where your money goes';

  @override
  String get tipReportsBody =>
      'Reports turn your transactions into charts — try different periods to explore.';

  @override
  String get tipBillsTitle => 'Never miss a bill';

  @override
  String get tipBillsBody =>
      'Create a recurring rule and BudgetWise will remind you before each payment is due.';

  @override
  String get tipThresholdTitle => 'Budget alerts are on';

  @override
  String get tipThresholdBody =>
      'You will be notified when spending crosses the thresholds you set on a budget.';

  @override
  String get budgetReportEmptyTitle => 'No data for this period';

  @override
  String get receiptScan => 'Scan receipt';

  @override
  String get receiptScanSourceTitle => 'Get the receipt from';

  @override
  String get receiptScanCamera => 'Take photo';

  @override
  String get receiptScanGallery => 'Choose from gallery';

  @override
  String get receiptScanScanning => 'Scanning receipt…';

  @override
  String get receiptScanPrefilled =>
      'Receipt scanned — review the details, then tap Save.';

  @override
  String get receiptScanNoText =>
      'Couldn\'t read any text from that image. Try a clearer photo, or enter the details manually.';

  @override
  String get receiptScanPermissionDenied =>
      'Camera or photo permission was denied. Allow it in your device Settings and try again, or enter the details manually.';

  @override
  String get receiptScanUnavailable =>
      'This device can\'t capture or read an image right now. You can still enter the details manually.';

  @override
  String get receiptScanFailed =>
      'Something went wrong while reading the receipt. You can still enter the details manually.';

  @override
  String get settingsAiSection => 'AI features';

  @override
  String get settingsReceiptScanTitle => 'Receipt scanning';

  @override
  String get settingsReceiptScanSubtitle =>
      'Prefill new transactions from receipt photos. All processing happens on your device — photos never leave your phone.';

  @override
  String get settingsAutoCategorizeTitle => 'Auto-categorization';

  @override
  String get settingsAutoCategorizeSubtitle =>
      'Suggest categories from merchant keywords and learn from your corrections. All learning happens on this phone — nothing is ever uploaded.';

  @override
  String get aiSuggested => 'Suggested';

  @override
  String get settingsInsightsV2Title => 'Smart insights';

  @override
  String get settingsInsightsV2Subtitle =>
      'Detect unusual spending and summarize each month with on-device statistics. Fully offline — nothing is ever uploaded.';

  @override
  String get aiInsightsTitle => 'Smart insights';

  @override
  String get aiInsightsOnDeviceNote =>
      'On-device analysis — your data never leaves this phone.';

  @override
  String get aiInsightsUnusualSpending => 'Unusual spending';

  @override
  String get aiInsightsNoAnomalies => 'No unusual spending this month.';

  @override
  String get aiInsightsFlatBadge => 'above usual';

  @override
  String aiSummaryMore(
    String total,
    String month,
    int pct,
    int months,
    String average,
  ) {
    return 'You spent $total in $month, $pct% more than your $months-month average of $average.';
  }

  @override
  String aiSummaryLess(
    String total,
    String month,
    int pct,
    int months,
    String average,
  ) {
    return 'You spent $total in $month, $pct% less than your $months-month average of $average.';
  }

  @override
  String aiSummarySame(String total, String month, int months) {
    return 'You spent $total in $month, about the same as your $months-month average.';
  }

  @override
  String aiSummaryNoBaseline(String total, String month) {
    return 'You spent $total in $month.';
  }

  @override
  String aiSummaryNoData(int months) {
    return 'Not enough spending history yet — insights will appear after $months months of spending.';
  }

  @override
  String aiSummaryAnomaly(String category, String amount, String sigma) {
    return 'Biggest anomaly: $category at $amount ($sigmaσ above usual).';
  }

  @override
  String aiSummaryAnomalyFlat(String category, String amount, String usual) {
    return 'Biggest anomaly: $category at $amount (usually $usual).';
  }

  @override
  String get settingsRemoteChatTitle => 'Chat assistant';

  @override
  String get settingsRemoteChatOffSubtitle =>
      'Ask questions — answers stay on this device until you opt in to remote chat.';

  @override
  String get settingsRemoteChatOnSubtitle =>
      'Remote chat is on — messages are sent to your endpoint.';

  @override
  String get settingsOpenChatTitle => 'Open chat';

  @override
  String get chatTitle => 'Chat assistant';

  @override
  String get chatSetupTitle => 'Remote chat setup';

  @override
  String get chatSetupWarning =>
      'Remote chat sends your messages to a server you choose. Anything you type — including amounts, payees, and account names — leaves this device and is processed remotely. BudgetWise never sees your data; your endpoint provider\'s privacy policy applies. Only enable this if you trust the endpoint.';

  @override
  String get chatSetupOptInLabel =>
      'I understand my messages will leave this device and be processed by my configured endpoint.';

  @override
  String get chatSetupEndpointLabel => 'Endpoint URL';

  @override
  String get chatSetupEndpointHint => 'https://example.com/chat';

  @override
  String get chatSetupEndpointError => 'Enter a valid https:// URL.';

  @override
  String get chatSetupApiKeyLabel => 'API key';

  @override
  String get chatSetupApiKeyHint => 'Stored securely on this device';

  @override
  String get chatSetupTest => 'Test connection';

  @override
  String get chatSetupTestOk => 'Connected — the endpoint replied.';

  @override
  String get chatSetupTestFailedNetwork =>
      'Connection failed: the endpoint could not be reached. Check your connection and the URL.';

  @override
  String chatSetupTestFailedServer(int statusCode) {
    return 'Connection failed: the endpoint answered with an error (status $statusCode).';
  }

  @override
  String get chatSetupTestFailedInvalid =>
      'Connection failed: the endpoint\'s reply was not in the expected format.';

  @override
  String get chatSetupSave => 'Save and enable';

  @override
  String get chatSetupDisable => 'Disable remote chat';

  @override
  String get chatRemoteBanner =>
      'Remote mode — messages are sent to your endpoint and processed off-device.';

  @override
  String get chatLocalBanner =>
      'Local mode — answers are generated on this device. Nothing is sent anywhere.';

  @override
  String get chatInputHint => 'Ask a question…';

  @override
  String get chatSend => 'Send';

  @override
  String get chatThinking => 'Thinking…';

  @override
  String get chatRemoteError =>
      'The remote chat failed. Check your connection and endpoint, or keep chatting locally.';

  @override
  String get chatEmptyTitle => 'Ask me about BudgetWise';

  @override
  String get chatEmptyBody =>
      'I can explain features like budgets, recurring bills, or backups.';

  @override
  String get chatFaqUnknown =>
      'I\'m not sure about that yet. Try asking about budgets, bills, backups, or adding a transaction.';

  @override
  String get chatFaqAddTransaction =>
      'To add a transaction, tap the + button, pick expense, income, or transfer, enter the amount with the keypad, choose an account and a category, and save. You can also scan a receipt or type it in plain words from the same sheet.';

  @override
  String get chatFaqBudgets =>
      'Budgets live on the Budgets tab. Create one with an amount, a period (monthly, weekly, or one-time), and optional per-category allocations. The progress bar tracks spending, and you can copy a budget into its next period from its detail screen.';

  @override
  String get chatFaqBills =>
      'Recurring rules post your repeating transactions automatically or ask you to confirm first. Bills due soon appear on the Upcoming bills screen, and anything you flag as a subscription shows up under Subscriptions with its monthly and yearly cost.';

  @override
  String get chatFaqBackup =>
      'Backups live under Settings > Data > Back up & restore. A backup saves your whole database to a .bwbackup file, optionally encrypted with a password. Keep the file somewhere safe — restoring replaces everything currently in the app.';

  @override
  String get chatFaqImport =>
      'You can import transactions from a CSV file under Settings > Data > Import, and export the current transaction list or an account statement as CSV from the Transactions screen. CSV amounts are stored in minor units with a currency column.';

  @override
  String get chatFaqPrivacy =>
      'Privacy mode hides every amount in the app behind •••. Toggle it from the eye icon on the dashboard. Exports and the local chat never reveal amounts while it is on — except CSV exports, which are raw data for re-importing.';

  @override
  String get chatFaqLock =>
      'App lock protects BudgetWise with a PIN and optionally your biometrics. Set it up under Settings > Privacy & security. After a few wrong PIN attempts you can wipe the app data as a last resort.';

  @override
  String get chatFaqReports =>
      'The Reports tab shows where your money goes: a category donut, income-vs-expenses bars, daily spending, budget overlays, and net worth over time. Pick any period at the top, compare month-over-month, or open the calendar heatmap.';
}
