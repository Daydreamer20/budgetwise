import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Title of the add-account sheet and FAB tooltip
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get accountsAdd;

  /// Tooltip of the archive button on an account row
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get accountsArchive;

  /// Title of the archived-accounts screen
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get accountsArchived;

  /// Cancel button in dialogs
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get accountsCancel;

  /// Label of the account color picker
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get accountsColor;

  /// Label of the currency code field
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get accountsCurrency;

  /// Example placeholder in the currency code field
  ///
  /// In en, this message translates to:
  /// **'PHP'**
  String get accountsCurrencyHint;

  /// Validation error for an unknown currency code
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 3-letter currency code'**
  String get accountsCurrencyInvalid;

  /// Delete button in the account editor
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get accountsDelete;

  /// Body of the delete-account confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'This permanently removes the account. Its transactions are kept as history.'**
  String get accountsDeleteBody;

  /// Title of the delete-account confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get accountsDeleteTitle;

  /// Title of the edit-account sheet
  ///
  /// In en, this message translates to:
  /// **'Edit account'**
  String get accountsEdit;

  /// Title shown when there are no accounts
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get accountsEmpty;

  /// Subtitle shown when there are no accounts
  ///
  /// In en, this message translates to:
  /// **'Add your first account to start tracking your money.'**
  String get accountsEmptyHint;

  /// Label of the account icon picker
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get accountsIcon;

  /// Error text when the accounts stream fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load accounts'**
  String get accountsLoadError;

  /// Button on the dashboard opening the accounts screen
  ///
  /// In en, this message translates to:
  /// **'Manage accounts'**
  String get accountsManage;

  /// Label of the account name field
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get accountsName;

  /// Validation error when the account name is empty
  ///
  /// In en, this message translates to:
  /// **'Please enter a name'**
  String get accountsNameRequired;

  /// Header label above the per-currency net-worth totals
  ///
  /// In en, this message translates to:
  /// **'Net worth'**
  String get accountsNetWorth;

  /// Label of the opening balance field
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get accountsOpeningBalance;

  /// Validation error for a malformed amount
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get accountsOpeningBalanceInvalid;

  /// Label of the opening date row
  ///
  /// In en, this message translates to:
  /// **'Opening date'**
  String get accountsOpeningDate;

  /// Save button in the account editor
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get accountsSave;

  /// Title of the accounts list screen
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accountsTitle;

  /// Label of the account type dropdown
  ///
  /// In en, this message translates to:
  /// **'Account type'**
  String get accountsType;

  /// Account type label: bank
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get accountsTypeBank;

  /// Account type label: cash
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get accountsTypeCash;

  /// Account type label: credit card
  ///
  /// In en, this message translates to:
  /// **'Credit card'**
  String get accountsTypeCreditCard;

  /// Account type label: e-wallet
  ///
  /// In en, this message translates to:
  /// **'E-wallet'**
  String get accountsTypeEwallet;

  /// Account type label: investment
  ///
  /// In en, this message translates to:
  /// **'Investment'**
  String get accountsTypeInvestment;

  /// Account type label: loan
  ///
  /// In en, this message translates to:
  /// **'Loan'**
  String get accountsTypeLoan;

  /// Tooltip of the unarchive button on an archived account row
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get accountsUnarchive;

  /// Title of the budgets list screen
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get budgetTitle;

  /// Title shown when there are no budgets
  ///
  /// In en, this message translates to:
  /// **'No budgets yet'**
  String get budgetEmptyTitle;

  /// Subtitle shown when there are no budgets
  ///
  /// In en, this message translates to:
  /// **'Create a budget to track your spending against a monthly, weekly, or one-time period.'**
  String get budgetEmptyBody;

  /// FAB tooltip and title of the add-budget sheet
  ///
  /// In en, this message translates to:
  /// **'New budget'**
  String get budgetAdd;

  /// Title of the edit-budget sheet and edit action tooltip
  ///
  /// In en, this message translates to:
  /// **'Edit budget'**
  String get budgetEdit;

  /// Error text when the budgets stream fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load budgets'**
  String get budgetLoadError;

  /// Tooltip of the archive button on a budget row
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get budgetArchive;

  /// Title of the archived-budgets screen
  ///
  /// In en, this message translates to:
  /// **'Archived budgets'**
  String get budgetArchived;

  /// Subtitle shown when there are no archived budgets
  ///
  /// In en, this message translates to:
  /// **'No archived budgets'**
  String get budgetArchivedEmpty;

  /// Tooltip of the unarchive button on an archived budget row
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get budgetUnarchive;

  /// Fallback name shown for budgets without a name
  ///
  /// In en, this message translates to:
  /// **'Untitled budget'**
  String get budgetUnnamed;

  /// Label shown when a budget is over its effective amount
  ///
  /// In en, this message translates to:
  /// **'Over budget'**
  String get budgetOver;

  /// Days remaining in the budget period
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Ends today} =1{1 day left} other{{count} days left}}'**
  String budgetDaysLeft(int count);

  /// Spent vs budget summary with preformatted amounts
  ///
  /// In en, this message translates to:
  /// **'{spent} of {budget}'**
  String budgetSpentOf(String spent, String budget);

  /// Banner text when a budget crosses an alert threshold
  ///
  /// In en, this message translates to:
  /// **'Budget \'{name}\' reached {percent}'**
  String budgetThresholdReached(String name, String percent);

  /// Banner subline counting additional pending threshold alerts
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more alert} other{{count} more alerts}}'**
  String budgetThresholdMore(int count);

  /// Accessibility label of the threshold banner's close button
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get budgetThresholdDismiss;

  /// Date range label with preformatted dates
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String budgetPeriodRange(String start, String end);

  /// Label of the budget name field
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get budgetName;

  /// Example placeholder in the budget name field
  ///
  /// In en, this message translates to:
  /// **'e.g. Groceries'**
  String get budgetNameHint;

  /// Label of the budget amount field
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get budgetAmount;

  /// Validation error when the budget amount is zero or empty
  ///
  /// In en, this message translates to:
  /// **'Enter an amount greater than zero'**
  String get budgetAmountRequired;

  /// Validation error for a malformed amount
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get budgetAmountInvalid;

  /// Label of the currency picker
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get budgetCurrency;

  /// Label of the period-type selector
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get budgetPeriod;

  /// Period type label: monthly
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get budgetPeriodMonthly;

  /// Period type label: weekly
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get budgetPeriodWeekly;

  /// Period type label: one-time (custom date range)
  ///
  /// In en, this message translates to:
  /// **'One-time'**
  String get budgetPeriodOneTime;

  /// Label of the budget start-date row
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get budgetStartDate;

  /// Helper explaining the monthly anchor date
  ///
  /// In en, this message translates to:
  /// **'Covers the whole month containing this date.'**
  String get budgetMonthlyAnchorHint;

  /// Helper explaining the weekly anchor date
  ///
  /// In en, this message translates to:
  /// **'Covers 7 days starting on this date.'**
  String get budgetWeeklyAnchorHint;

  /// Label of the custom budget end-date row
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get budgetEndDate;

  /// Validation error when the end date is not after the start date
  ///
  /// In en, this message translates to:
  /// **'The end date must be after the start date.'**
  String get budgetEndBeforeStart;

  /// List/detail label for a one-time budget with its date range
  ///
  /// In en, this message translates to:
  /// **'One-time · {range}'**
  String budgetOneTimeRange(Object range);

  /// Helper explaining the one-time budget start date
  ///
  /// In en, this message translates to:
  /// **'Covers this explicit date range only.'**
  String get budgetOneTimeAnchorHint;

  /// Menu action opening the editor prefilled from a one-time budget
  ///
  /// In en, this message translates to:
  /// **'Use as template'**
  String get budgetUseAsTemplate;

  /// Message when copying is blocked by an existing next-period budget
  ///
  /// In en, this message translates to:
  /// **'A budget for the next period already exists'**
  String get budgetCopyAlreadyExists;

  /// Label of the month-start-day stepper
  ///
  /// In en, this message translates to:
  /// **'Month starts on day'**
  String get budgetMonthStartDay;

  /// Label of the toggle following the global month-start day
  ///
  /// In en, this message translates to:
  /// **'Use the global month-start day'**
  String get budgetUseGlobalMonthDay;

  /// Label of the budget scope selector
  ///
  /// In en, this message translates to:
  /// **'Covers'**
  String get budgetScope;

  /// Scope label: whole budget
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get budgetScopeOverall;

  /// Scope label: one category
  ///
  /// In en, this message translates to:
  /// **'One category'**
  String get budgetScopeCategory;

  /// Scope label: category group
  ///
  /// In en, this message translates to:
  /// **'Category group'**
  String get budgetScopeGroup;

  /// Section title for per-category allocations
  ///
  /// In en, this message translates to:
  /// **'Allocations'**
  String get budgetAllocations;

  /// Button adding another allocation row
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get budgetAddAllocation;

  /// Title of the category picker dialog
  ///
  /// In en, this message translates to:
  /// **'Choose a category'**
  String get budgetSelectCategory;

  /// Validation error when a scoped budget has no allocations
  ///
  /// In en, this message translates to:
  /// **'Add at least one category'**
  String get budgetAllocationsRequired;

  /// Validation error when an allocation has no category
  ///
  /// In en, this message translates to:
  /// **'Choose a category for every allocation'**
  String get budgetCategoryRequired;

  /// Label of the rollover toggle
  ///
  /// In en, this message translates to:
  /// **'Rollover'**
  String get budgetRollover;

  /// Explanation of the rollover toggle
  ///
  /// In en, this message translates to:
  /// **'Leftover amounts carry into the next period; overspending reduces it.'**
  String get budgetRolloverBody;

  /// Label of the alert-threshold field
  ///
  /// In en, this message translates to:
  /// **'Alert at'**
  String get budgetAlertThreshold;

  /// Example placeholder in the alert-threshold field
  ///
  /// In en, this message translates to:
  /// **'e.g. 0.8 alerts at 80%'**
  String get budgetAlertThresholdHint;

  /// Validation error for a malformed alert threshold
  ///
  /// In en, this message translates to:
  /// **'Enter a decimal above 0 and at most 1'**
  String get budgetAlertThresholdInvalid;

  /// Save button in the budget editor
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get budgetSave;

  /// Cancel button in the budget editor
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get budgetCancel;

  /// Error text when saving a budget fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the budget. Check the fields and try again.'**
  String get budgetSaveFailed;

  /// Section title for the budget period history
  ///
  /// In en, this message translates to:
  /// **'Period history'**
  String get budgetHistoryTitle;

  /// Remaining amount shown on a period history row
  ///
  /// In en, this message translates to:
  /// **'Remaining: {amount}'**
  String budgetHistoryRemaining(Object amount);

  /// Label for the spent amount
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get budgetSpent;

  /// Label for the remaining amount
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get budgetRemaining;

  /// Label for the effective (available) budget amount
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get budgetAvailable;

  /// Label for the projected total spend
  ///
  /// In en, this message translates to:
  /// **'Projected'**
  String get budgetProjected;

  /// Label for the expected spend by now
  ///
  /// In en, this message translates to:
  /// **'Expected by now'**
  String get budgetExpected;

  /// Label for the rollover amount carried into the period
  ///
  /// In en, this message translates to:
  /// **'Carried in'**
  String get budgetCarryIn;

  /// Pacing label: on track
  ///
  /// In en, this message translates to:
  /// **'On track'**
  String get budgetPacingOnTrack;

  /// Pacing label: ahead of pace
  ///
  /// In en, this message translates to:
  /// **'Ahead of pace'**
  String get budgetPacingAhead;

  /// Pacing label: behind pace
  ///
  /// In en, this message translates to:
  /// **'Behind pace'**
  String get budgetPacingBehind;

  /// Tooltip of the budget actions menu
  ///
  /// In en, this message translates to:
  /// **'Budget actions'**
  String get budgetMenu;

  /// Menu action copying the budget into its next period
  ///
  /// In en, this message translates to:
  /// **'Start next period'**
  String get budgetCopyNext;

  /// Confirmation after copying a budget to the next period
  ///
  /// In en, this message translates to:
  /// **'Next period started'**
  String get budgetCopied;

  /// Delete action label
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get budgetDelete;

  /// Title of the delete-budget confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Delete this budget?'**
  String get budgetDeleteTitle;

  /// Body of the delete-budget confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Its history will be removed. This can\'t be undone.'**
  String get budgetDeleteBody;

  /// App name, shown in the OS task switcher
  ///
  /// In en, this message translates to:
  /// **'BudgetWise'**
  String get appTitle;

  /// Bottom-nav label for the center quick-add button
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get navAdd;

  /// Bottom-nav label for the budgets tab
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get navBudgets;

  /// Bottom-nav label for the dashboard tab
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// Bottom-nav label for the reports tab
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// Bottom-nav label for the transactions tab
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get navTransactions;

  /// Subtitle shown on placeholder screens
  ///
  /// In en, this message translates to:
  /// **'Coming in a later phase.'**
  String get placeholderComingSoon;

  /// Title of the reports tab app bar
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reportsTitle;

  /// Title of the category donut chart card
  ///
  /// In en, this message translates to:
  /// **'Spending by category'**
  String get reportsDonutTitle;

  /// Title of the grouped income-vs-expense bar chart card
  ///
  /// In en, this message translates to:
  /// **'Income vs expenses'**
  String get reportsIncomeExpenseTitle;

  /// Title of the daily spending line chart card
  ///
  /// In en, this message translates to:
  /// **'Daily spending'**
  String get reportsDailySpendTitle;

  /// Title of the cumulative-spend-vs-budget overlay card
  ///
  /// In en, this message translates to:
  /// **'Budget vs actual'**
  String get reportsBudgetOverlayTitle;

  /// Title of the net-worth trend line chart card
  ///
  /// In en, this message translates to:
  /// **'Net worth'**
  String get reportsNetWorthTitle;

  /// Title of the reports insights strip card
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get reportsInsightsTitle;

  /// Insights tile label: average daily spend over the period
  ///
  /// In en, this message translates to:
  /// **'Avg daily spend'**
  String get reportsInsightsAvgDaily;

  /// Insights tile label: the single largest expense in the period
  ///
  /// In en, this message translates to:
  /// **'Biggest expense'**
  String get reportsInsightsBiggestExpense;

  /// Insights tile label: the highest-spending category
  ///
  /// In en, this message translates to:
  /// **'Top category'**
  String get reportsInsightsTopCategory;

  /// Insights tile label: the day with the highest spend
  ///
  /// In en, this message translates to:
  /// **'Busiest day'**
  String get reportsInsightsBusiestDay;

  /// Title of the net-savings-rate card on the reports screen
  ///
  /// In en, this message translates to:
  /// **'Net savings rate'**
  String get reportsSavingsRateTitle;

  /// Label above the whole-period savings rate figure on the savings-rate card
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get reportsSavingsRateOverall;

  /// Empty state when a chart has no data to draw
  ///
  /// In en, this message translates to:
  /// **'No data for this period yet.'**
  String get reportsEmpty;

  /// Entry card title opening the spending calendar from Reports
  ///
  /// In en, this message translates to:
  /// **'Spending calendar'**
  String get reportsCalendarTitle;

  /// Entry card subtitle opening the spending calendar from Reports
  ///
  /// In en, this message translates to:
  /// **'Daily heatmap of your spending'**
  String get reportsCalendarSubtitle;

  /// Error state when a chart fails to load
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the report.'**
  String get reportsLoadError;

  /// Empty state of the budget overlay when no budgets exist
  ///
  /// In en, this message translates to:
  /// **'Create a budget to see spend against it.'**
  String get reportsNoBudgets;

  /// Label of the budget picker on the budget overlay card
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get reportsSelectBudget;

  /// Picker label for a budget without a name
  ///
  /// In en, this message translates to:
  /// **'Unnamed budget'**
  String get reportsUnnamedBudget;

  /// Legend label for the income series
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get reportsIncome;

  /// Legend label for the expense series
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get reportsExpense;

  /// Legend label for cumulative spend on the budget overlay
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get reportsSpent;

  /// Legend label for the budget reference line
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get reportsBudget;

  /// Legend label for a chart total
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get reportsTotal;

  /// Legend label for spend without a category
  ///
  /// In en, this message translates to:
  /// **'Uncategorized'**
  String get reportsUncategorized;

  /// Legend label for the current net-worth value
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get reportsNetWorthNow;

  /// Label of the currency selector above the charts
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get reportsCurrency;

  /// Period picker preset: the current month-start-day month
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get reportsPeriodThisMonth;

  /// Period picker preset: the previous month-start-day month
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get reportsPeriodLastMonth;

  /// Period picker preset: the current plus two previous months
  ///
  /// In en, this message translates to:
  /// **'Last 3 months'**
  String get reportsPeriodLast3Months;

  /// Period picker preset: the current plus five previous months
  ///
  /// In en, this message translates to:
  /// **'Last 6 months'**
  String get reportsPeriodLast6Months;

  /// Period picker preset: January 1 through today
  ///
  /// In en, this message translates to:
  /// **'Year to date'**
  String get reportsPeriodYearToDate;

  /// Period picker preset: the previous calendar year
  ///
  /// In en, this message translates to:
  /// **'Last year'**
  String get reportsPeriodLastYear;

  /// Period picker preset: no date restriction
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get reportsPeriodAllTime;

  /// Period picker preset: an explicit start/end date range
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get reportsPeriodCustom;

  /// Custom-range start date button with the chosen date
  ///
  /// In en, this message translates to:
  /// **'Start: {date}'**
  String reportsPeriodStartValue(String date);

  /// Custom-range end date button with the chosen date
  ///
  /// In en, this message translates to:
  /// **'End: {date}'**
  String reportsPeriodEndValue(String date);

  /// Title of the period comparison card
  ///
  /// In en, this message translates to:
  /// **'Period comparison'**
  String get reportsCompareTitle;

  /// Comparison mode: month-over-month (vs the previous equal-length window)
  ///
  /// In en, this message translates to:
  /// **'MoM'**
  String get reportsCompareMoM;

  /// Comparison mode: year-over-year (vs the same window last year)
  ///
  /// In en, this message translates to:
  /// **'YoY'**
  String get reportsCompareYoY;

  /// Header of the metric column in the comparison table
  ///
  /// In en, this message translates to:
  /// **'Metric'**
  String get reportsCompareMetric;

  /// Header of the current-period column in the comparison table
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get reportsCompareCurrent;

  /// Header of the comparison-window column in the comparison table
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get reportsComparePrevious;

  /// Header of the change column in the comparison table
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get reportsCompareChange;

  /// Subtitle of the comparison card naming the comparison window
  ///
  /// In en, this message translates to:
  /// **'vs {period}'**
  String reportsCompareVsPeriod(String period);

  /// Placeholder when a percentage change cannot be computed (no previous-period value)
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get reportsCompareUndefined;

  /// Title of the lock-screen placeholder
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get screenLocked;

  /// Dashboard section title for the latest transactions
  ///
  /// In en, this message translates to:
  /// **'Recent transactions'**
  String get dashRecentTitle;

  /// Dashboard button opening the full transaction list
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get dashSeeAll;

  /// Dashboard empty-state title when no accounts exist
  ///
  /// In en, this message translates to:
  /// **'Add your first account'**
  String get dashNoAccountsTitle;

  /// Dashboard empty-state body when no accounts exist
  ///
  /// In en, this message translates to:
  /// **'Add a cash, bank, or card account to start tracking your money.'**
  String get dashNoAccountsBody;

  /// Dashboard empty-state title when no transactions exist
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get dashNoTransactionsTitle;

  /// Dashboard empty-state body when no transactions exist
  ///
  /// In en, this message translates to:
  /// **'Record your first expense or income to see it here.'**
  String get dashNoTransactionsBody;

  /// Dashboard error message when data fails to load
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the dashboard — please try again'**
  String get dashLoadFailed;

  /// Title of the dashboard card listing the riskiest budgets
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get dashBudgetsTitle;

  /// Label for the per-currency safe daily spend figure on the dashboard budget card
  ///
  /// In en, this message translates to:
  /// **'Safe to spend today'**
  String get dashSafeToSpendTitle;

  /// Label before the remaining budget amount on a dashboard budget row
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get dashRemaining;

  /// Link from the dashboard budget card to the full budgets screen
  ///
  /// In en, this message translates to:
  /// **'See all budgets'**
  String get dashSeeAllBudgets;

  /// Title of the dashboard empty state when no budgets exist
  ///
  /// In en, this message translates to:
  /// **'No budgets yet'**
  String get dashNoBudgetsTitle;

  /// Body of the dashboard empty state when no budgets exist
  ///
  /// In en, this message translates to:
  /// **'Create a budget to track your spending against a plan.'**
  String get dashNoBudgetsBody;

  /// CTA on the dashboard empty state opening the budget editor
  ///
  /// In en, this message translates to:
  /// **'Create your first budget'**
  String get dashCreateBudget;

  /// Title of the quick-add bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Quick add'**
  String get txQuickAdd;

  /// Title of the transaction editor sheet
  ///
  /// In en, this message translates to:
  /// **'Edit transaction'**
  String get txEditTransaction;

  /// Title of the duplicate-transaction sheet
  ///
  /// In en, this message translates to:
  /// **'Duplicate transaction'**
  String get txDuplicateTransaction;

  /// Title of the transaction detail sheet
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get txTransactionDetails;

  /// Label of the transaction type switcher
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get txType;

  /// Transaction type: expense
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get txExpense;

  /// Transaction type: income
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get txIncome;

  /// Transaction type: transfer
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get txTransfer;

  /// Label above the amount keypad
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get txAmount;

  /// Label of the account picker row
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get txAccount;

  /// Label of the source account picker for transfers
  ///
  /// In en, this message translates to:
  /// **'From account'**
  String get txFromAccount;

  /// Label of the destination account picker for transfers
  ///
  /// In en, this message translates to:
  /// **'To account'**
  String get txToAccount;

  /// Title of the account picker dialog
  ///
  /// In en, this message translates to:
  /// **'Select account'**
  String get txSelectAccount;

  /// Empty state of the account picker dialog
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get txNoAccounts;

  /// Hint shown when there are no accounts to pick from
  ///
  /// In en, this message translates to:
  /// **'Add an account before recording transactions.'**
  String get txCreateAccountFirst;

  /// Label of the category picker row
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get txCategory;

  /// Title of the category picker dialog
  ///
  /// In en, this message translates to:
  /// **'Select category'**
  String get txSelectCategory;

  /// Placeholder when no category is chosen
  ///
  /// In en, this message translates to:
  /// **'No category'**
  String get txNoCategory;

  /// Title of the empty right pane on two-pane layouts
  ///
  /// In en, this message translates to:
  /// **'Select a transaction'**
  String get txNoSelectionTitle;

  /// Body of the empty right pane on two-pane layouts
  ///
  /// In en, this message translates to:
  /// **'Tap a transaction in the list to see its details here.'**
  String get txNoSelectionBody;

  /// Label of the transaction date row
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get txDate;

  /// Label of the note field
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get txNote;

  /// Hint of the note field
  ///
  /// In en, this message translates to:
  /// **'Add a note'**
  String get txNoteHint;

  /// Label of the payee field
  ///
  /// In en, this message translates to:
  /// **'Payee'**
  String get txPayee;

  /// Hint of the payee field
  ///
  /// In en, this message translates to:
  /// **'Who was it with?'**
  String get txPayeeHint;

  /// Save button in the quick-add sheet
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get txSave;

  /// Generic error shown when saving a transaction fails unexpectedly
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save — please try again'**
  String get txSaveFailed;

  /// Cancel button in dialogs
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get txCancel;

  /// Close button on sheets and dialogs
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get txClose;

  /// Edit action on the transaction detail sheet
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get txEdit;

  /// Delete action on the transaction detail sheet
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get txDelete;

  /// Duplicate action on the transaction detail sheet
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get txDuplicate;

  /// Validation error for an empty or zero amount
  ///
  /// In en, this message translates to:
  /// **'Enter an amount greater than zero'**
  String get txAmountRequired;

  /// Validation error when no account is chosen
  ///
  /// In en, this message translates to:
  /// **'Select an account'**
  String get txAccountRequired;

  /// Validation error when no category is chosen
  ///
  /// In en, this message translates to:
  /// **'Select a category'**
  String get txCategoryRequired;

  /// Validation error when no transfer destination is chosen
  ///
  /// In en, this message translates to:
  /// **'Select the destination account'**
  String get txToAccountRequired;

  /// Validation error when transfer source and destination match
  ///
  /// In en, this message translates to:
  /// **'Pick a different destination account'**
  String get txSameAccount;

  /// Label for the exchange rate field on cross-currency transfers
  ///
  /// In en, this message translates to:
  /// **'Exchange rate'**
  String get txExchangeRate;

  /// Shows the rate direction: one unit of the source currency equals the typed rate in the destination currency
  ///
  /// In en, this message translates to:
  /// **'1 {from} = ? {to}'**
  String txExchangeRateHint(String from, String to);

  /// Validation error when a cross-currency transfer has no rate
  ///
  /// In en, this message translates to:
  /// **'Enter the exchange rate'**
  String get txRateRequired;

  /// Validation error when the exchange rate is not a positive decimal number
  ///
  /// In en, this message translates to:
  /// **'Enter a valid exchange rate'**
  String get txInvalidRate;

  /// Label for the transfer fee field
  ///
  /// In en, this message translates to:
  /// **'Fee'**
  String get txFee;

  /// Helper text under the fee field naming the currency the fee is charged in
  ///
  /// In en, this message translates to:
  /// **'Charged in {currency}'**
  String txFeeHelper(String currency);

  /// Validation error when the transfer fee is not a valid amount
  ///
  /// In en, this message translates to:
  /// **'Enter a valid fee amount'**
  String get txInvalidFee;

  /// Preview of the converted amount the destination account receives
  ///
  /// In en, this message translates to:
  /// **'Receives {amount}'**
  String txReceives(String amount);

  /// Title of the delete-transaction confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Delete transaction?'**
  String get txDeleteTitle;

  /// Body of the delete-transaction confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'The transaction will be hidden but kept. You can undo this right away.'**
  String get txDeleteBody;

  /// Snackbar message after deleting a transaction
  ///
  /// In en, this message translates to:
  /// **'Transaction deleted'**
  String get txDeleted;

  /// Undo action on the delete snackbar
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get txUndo;

  /// Month header row label for total income
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get txMonthIncome;

  /// Month header row label for total expenses
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get txMonthExpenses;

  /// Month header row label for net (income minus expenses)
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get txMonthNet;

  /// Day group header label for the current day
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get txToday;

  /// Day group header label for the previous day
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get txYesterday;

  /// Button at the end of the transaction list to load the previous month
  ///
  /// In en, this message translates to:
  /// **'Load older'**
  String get txLoadOlder;

  /// Empty state title on the transaction list
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get txEmptyTitle;

  /// Empty state body on the transaction list
  ///
  /// In en, this message translates to:
  /// **'Your transactions will appear here. Record your first one to get started.'**
  String get txEmptyBody;

  /// Button label opening the quick-add sheet
  ///
  /// In en, this message translates to:
  /// **'Add transaction'**
  String get txAddTransaction;

  /// Error message when the transaction list fails to load
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load transactions'**
  String get txLoadFailed;

  /// Accessibility label for the previous-month chevron
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get txPreviousMonth;

  /// Accessibility label for the next-month chevron
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get txNextMonth;

  /// Transfer row title showing source and destination accounts
  ///
  /// In en, this message translates to:
  /// **'{from} → {to}'**
  String txTransferAccounts(String from, String to);

  /// Title of the first-launch setup wizard
  ///
  /// In en, this message translates to:
  /// **'Set up BudgetWise'**
  String get setupTitle;

  /// Wizard progress label
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String setupStepOf(int current, int total);

  /// Button returning to the previous wizard step
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get setupBack;

  /// Button advancing to the next wizard step
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get setupContinue;

  /// Button completing the setup wizard
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get setupGetStarted;

  /// First wizard step title
  ///
  /// In en, this message translates to:
  /// **'Choose your currency'**
  String get setupCurrencyTitle;

  /// First wizard step explanation
  ///
  /// In en, this message translates to:
  /// **'This becomes the default currency for new accounts.'**
  String get setupCurrencyBody;

  /// Hint text for the currency search field
  ///
  /// In en, this message translates to:
  /// **'Search currencies'**
  String get setupCurrencySearch;

  /// Second wizard step title
  ///
  /// In en, this message translates to:
  /// **'When does your month start?'**
  String get setupMonthDayTitle;

  /// Second wizard step explanation
  ///
  /// In en, this message translates to:
  /// **'Reports and the dashboard group your transactions by this month definition.'**
  String get setupMonthDayBody;

  /// Summary of the chosen month-start day
  ///
  /// In en, this message translates to:
  /// **'Months start on day {day}.'**
  String setupMonthDaySummary(int day);

  /// Third wizard step title
  ///
  /// In en, this message translates to:
  /// **'Create your first account'**
  String get setupAccountTitle;

  /// Third wizard step explanation
  ///
  /// In en, this message translates to:
  /// **'You can add more accounts any time.'**
  String get setupAccountBody;

  /// Label for the read-only account currency in the wizard
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get setupAccountCurrency;

  /// Fourth wizard step title
  ///
  /// In en, this message translates to:
  /// **'Choose your categories'**
  String get setupPackTitle;

  /// Fourth wizard step explanation
  ///
  /// In en, this message translates to:
  /// **'Categories organize your transactions. Start with the standard set or a blank slate.'**
  String get setupPackBody;

  /// Option to seed the default category pack
  ///
  /// In en, this message translates to:
  /// **'Standard pack'**
  String get setupPackStandard;

  /// Description of the standard category pack option
  ///
  /// In en, this message translates to:
  /// **'16 expense groups with subcategories and 7 income categories, ready to use.'**
  String get setupPackStandardBody;

  /// Option to skip category seeding
  ///
  /// In en, this message translates to:
  /// **'Start empty'**
  String get setupPackEmpty;

  /// Description of the start-empty option
  ///
  /// In en, this message translates to:
  /// **'Add your own categories later.'**
  String get setupPackEmptyBody;

  /// Persistent banner text shown while the demo sandbox is active
  ///
  /// In en, this message translates to:
  /// **'Demo mode — you\'re exploring sample data'**
  String get demoBannerMessage;

  /// Banner button leaving demo mode and returning to the real database
  ///
  /// In en, this message translates to:
  /// **'Exit demo'**
  String get demoExit;

  /// Progress dialog message while the demo database is being seeded
  ///
  /// In en, this message translates to:
  /// **'Preparing demo data…'**
  String get demoPreparing;

  /// Error message when entering demo mode fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t prepare demo data. Please try again.'**
  String get demoSeedFailed;

  /// Settings row opening the demo-data sandbox
  ///
  /// In en, this message translates to:
  /// **'Explore demo data'**
  String get settingsDemoTitle;

  /// Settings row subtitle for the demo-data sandbox
  ///
  /// In en, this message translates to:
  /// **'Try the app with 6 months of sample data — your real data stays untouched'**
  String get settingsDemoSubtitle;

  /// Setup wizard link entering the demo-data sandbox instead of setting up
  ///
  /// In en, this message translates to:
  /// **'Just looking around? Explore with demo data'**
  String get setupExploreDemo;

  /// Detail-screen menu item opening the budget vs actual report
  ///
  /// In en, this message translates to:
  /// **'Budget vs actual'**
  String get budgetReportMenu;

  /// Title of the budget vs actual report screen
  ///
  /// In en, this message translates to:
  /// **'Budget vs actual'**
  String get budgetReportTitle;

  /// Report table column header: category name
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get budgetReportCategory;

  /// Report table column header: budgeted amount
  ///
  /// In en, this message translates to:
  /// **'Budgeted'**
  String get budgetReportBudgeted;

  /// Report table column header: actual spend
  ///
  /// In en, this message translates to:
  /// **'Actual'**
  String get budgetReportActual;

  /// Report table column header: budgeted minus actual
  ///
  /// In en, this message translates to:
  /// **'Variance'**
  String get budgetReportVariance;

  /// Report table column header: percent of budget used
  ///
  /// In en, this message translates to:
  /// **'% used'**
  String get budgetReportPercentUsed;

  /// Report totals row label
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get budgetReportTotal;

  /// Report empty state: nothing spent in the selected period
  ///
  /// In en, this message translates to:
  /// **'No spending in this period yet.'**
  String get budgetReportEmpty;

  /// Error state when the report fails to load
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the report.'**
  String get budgetReportLoadError;

  /// Title of the calendar screen in the app bar
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendarTitle;

  /// Tooltip of the previous-month chevron on the calendar
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get calendarPreviousMonth;

  /// Tooltip of the next-month chevron on the calendar
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get calendarNextMonth;

  /// Empty state title when the calendar month has no transactions
  ///
  /// In en, this message translates to:
  /// **'No transactions this month'**
  String get calendarEmptyTitle;

  /// Empty state body when the calendar month has no transactions
  ///
  /// In en, this message translates to:
  /// **'Add a transaction to start seeing your spending heatmap.'**
  String get calendarEmptyBody;

  /// Error state when the calendar fails to load
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the calendar.'**
  String get calendarLoadError;

  /// Accessibility label marking today's cell in the calendar grid
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get calendarToday;

  /// Day sheet message when the tapped day has no transactions
  ///
  /// In en, this message translates to:
  /// **'No transactions on this day.'**
  String get calendarDayEmpty;

  /// Day sheet row label for total income
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get calendarDayIncome;

  /// Day sheet row label for total expenses
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get calendarDayExpenses;

  /// Day sheet row label for net (income minus expenses)
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get calendarDayNet;

  /// Tooltip of the reports screen export menu button
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get reportsExportMenu;

  /// Reports export menu item: generate a PDF of the current report
  ///
  /// In en, this message translates to:
  /// **'Export as PDF'**
  String get reportsExportPdf;

  /// Reports export menu item: export the filtered transactions as CSV
  ///
  /// In en, this message translates to:
  /// **'Export as CSV'**
  String get reportsExportCsv;

  /// Progress dialog text while a report export is being generated
  ///
  /// In en, this message translates to:
  /// **'Preparing your export…'**
  String get reportsExporting;

  /// Error message when a report export fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the export. Please try again.'**
  String get reportsExportFailed;

  /// Title of the exported report PDF
  ///
  /// In en, this message translates to:
  /// **'Spending report'**
  String get reportsExportPdfTitle;

  /// Header of the income/expense/net summary section in the exported PDF
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get reportsExportSummary;

  /// Label of the net (income minus expenses) row in the exported PDF summary
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get reportsExportNet;

  /// Column header for the category name in the exported PDF breakdown table
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get reportsExportCategory;

  /// Column header for the amount in the exported PDF tables
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get reportsExportAmount;

  /// Column header for the percent share in the exported PDF category table
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get reportsExportShare;

  /// Header of the chart-images section in the exported PDF
  ///
  /// In en, this message translates to:
  /// **'Charts'**
  String get reportsExportCharts;

  /// Button in the quick-add sheet switching to natural-language input mode
  ///
  /// In en, this message translates to:
  /// **'Type it instead'**
  String get nlQuickAddTypeIt;

  /// Hint text for the natural-language quick-add input field
  ///
  /// In en, this message translates to:
  /// **'Describe it, e.g. “coffee 4.50 at Starbucks yesterday”'**
  String get nlQuickAddHint;

  /// Button parsing the natural-language quick-add input
  ///
  /// In en, this message translates to:
  /// **'Parse'**
  String get nlQuickAddParse;

  /// Button leaving natural-language input mode without parsing
  ///
  /// In en, this message translates to:
  /// **'Back to form'**
  String get nlQuickAddBackToForm;

  /// Error shown when the natural-language parser finds no amount
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t understand that. Try including an amount, like “coffee 4.50”.'**
  String get nlQuickAddCouldNotUnderstand;

  /// Button keeping unparseable natural-language text as the transaction note
  ///
  /// In en, this message translates to:
  /// **'Use text as note'**
  String get nlQuickAddUseAsNote;

  /// Title of the notice shown after natural-language parsing prefills the form
  ///
  /// In en, this message translates to:
  /// **'Got it — review the details, then tap Save.'**
  String get nlQuickAddReviewTitle;

  /// Settings row title for the natural-language quick-add feature flag
  ///
  /// In en, this message translates to:
  /// **'Natural-language quick add'**
  String get settingsNlQuickAddTitle;

  /// Settings row subtitle describing offline natural-language quick-add
  ///
  /// In en, this message translates to:
  /// **'Type “coffee 4.50 at Starbucks yesterday” to prefill a transaction. Parsing is grammar-based and fully offline — nothing is ever uploaded.'**
  String get settingsNlQuickAddSubtitle;

  /// Title of the notification settings screen
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifTitle;

  /// Master switch label enabling all notifications
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifMaster;

  /// Subtitle of the master notification switch
  ///
  /// In en, this message translates to:
  /// **'Allow BudgetWise to send reminders and alerts'**
  String get notifMasterSubtitle;

  /// Section header for the per-type notification toggles
  ///
  /// In en, this message translates to:
  /// **'Notification types'**
  String get notifTypesSection;

  /// Label of the bill-reminder notification toggle
  ///
  /// In en, this message translates to:
  /// **'Bill reminders'**
  String get notifBillReminders;

  /// Subtitle of the bill-reminder notification toggle
  ///
  /// In en, this message translates to:
  /// **'Reminders before bills are due'**
  String get notifBillRemindersSubtitle;

  /// Label of the budget-alert notification toggle
  ///
  /// In en, this message translates to:
  /// **'Budget alerts'**
  String get notifBudgetAlerts;

  /// Subtitle of the budget-alert notification toggle
  ///
  /// In en, this message translates to:
  /// **'Alerts when budgets cross thresholds'**
  String get notifBudgetAlertsSubtitle;

  /// Label of the spending-digest notification toggle
  ///
  /// In en, this message translates to:
  /// **'Spending digest'**
  String get notifDigest;

  /// Subtitle of the spending-digest notification toggle
  ///
  /// In en, this message translates to:
  /// **'A summary of your spending'**
  String get notifDigestSubtitle;

  /// Label of the recurring-posted notification toggle
  ///
  /// In en, this message translates to:
  /// **'Recurring transactions'**
  String get notifRecurringPosted;

  /// Subtitle of the recurring-posted notification toggle
  ///
  /// In en, this message translates to:
  /// **'Notices when recurring transactions post'**
  String get notifRecurringPostedSubtitle;

  /// Section header for the quiet-hours settings
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get notifQuietHoursSection;

  /// Label of the quiet-hours switch
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get notifQuietHours;

  /// Subtitle of the quiet-hours switch
  ///
  /// In en, this message translates to:
  /// **'Shift notifications to the end of quiet hours'**
  String get notifQuietHoursSubtitle;

  /// Label of the quiet-hours start time picker
  ///
  /// In en, this message translates to:
  /// **'Starts'**
  String get notifQuietHoursStart;

  /// Label of the quiet-hours end time picker
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get notifQuietHoursEnd;

  /// Section header for the digest settings
  ///
  /// In en, this message translates to:
  /// **'Digest'**
  String get notifDigestSection;

  /// Label of the digest time picker
  ///
  /// In en, this message translates to:
  /// **'Digest time'**
  String get notifDigestTime;

  /// Section header for the bill-reminder settings
  ///
  /// In en, this message translates to:
  /// **'Bill reminders'**
  String get notifBillReminderSection;

  /// Label of the bill-reminder lead-time dropdown
  ///
  /// In en, this message translates to:
  /// **'Remind me'**
  String get notifBillReminderDaysTitle;

  /// Bill-reminder lead-time options; 0 means the reminder fires on the due date itself
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0 {Same day} =1 {1 day before} other {{days} days before}}'**
  String notifBillReminderDays(int days);

  /// Label of the bill-reminder time-of-day picker
  ///
  /// In en, this message translates to:
  /// **'Reminder time'**
  String get notifBillReminderTime;

  /// Label of the digest cadence selector
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get notifDigestFrequency;

  /// Digest cadence option: every day
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get notifDigestDaily;

  /// Digest cadence option: once a week
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get notifDigestWeekly;

  /// Bill-reminder notification title when the rule has no name
  ///
  /// In en, this message translates to:
  /// **'Bill reminder'**
  String get notifBillReminderDefaultTitle;

  /// Bill-reminder body when the bill is due today
  ///
  /// In en, this message translates to:
  /// **'{amount} due today'**
  String notifBillReminderBodyToday(String amount);

  /// Bill-reminder body when the bill is due tomorrow
  ///
  /// In en, this message translates to:
  /// **'{amount} due tomorrow'**
  String notifBillReminderBodyTomorrow(String amount);

  /// Bill-reminder body when the bill is due in two or more days
  ///
  /// In en, this message translates to:
  /// **'{amount} due in {days} days'**
  String notifBillReminderBodyDays(String amount, int days);

  /// Title of a budget threshold-crossing notification
  ///
  /// In en, this message translates to:
  /// **'Budget alert'**
  String get notifBudgetAlertTitle;

  /// Body of a budget threshold-crossing notification
  ///
  /// In en, this message translates to:
  /// **'Budget \'{name}\' reached {percent}'**
  String notifBudgetAlertBody(String name, String percent);

  /// Display name for budgets without a name, in notification text
  ///
  /// In en, this message translates to:
  /// **'Untitled budget'**
  String get notifUnnamedBudget;

  /// Title of the daily spending digest notification
  ///
  /// In en, this message translates to:
  /// **'Daily digest'**
  String get notifDigestTitleDaily;

  /// Title of the weekly spending digest notification
  ///
  /// In en, this message translates to:
  /// **'Weekly digest'**
  String get notifDigestTitleWeekly;

  /// Digest body part reporting yesterday's expense spend
  ///
  /// In en, this message translates to:
  /// **'Yesterday you spent {spend}'**
  String notifDigestSpend(String spend);

  /// Digest body part when nothing was spent yesterday
  ///
  /// In en, this message translates to:
  /// **'No spending yesterday'**
  String get notifDigestNoSpend;

  /// Digest body clause naming the most at-risk budget and its remaining amount
  ///
  /// In en, this message translates to:
  /// **'{name}: {amount} remaining'**
  String notifDigestBudgetRemaining(String name, String amount);

  /// Digest body clause naming the most at-risk budget when it is over budget
  ///
  /// In en, this message translates to:
  /// **'{name}: {amount} over budget'**
  String notifDigestBudgetOver(String name, String amount);

  /// Title of the grouped recurring-posted notification
  ///
  /// In en, this message translates to:
  /// **'Recurring transactions posted'**
  String get notifRecurringPostedTitle;

  /// Body of the grouped recurring-posted notification
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1 {1 recurring transaction was posted} other {{count} recurring transactions were posted}}'**
  String notifRecurringPostedBody(int count);

  /// Title of the ask-first summary notification
  ///
  /// In en, this message translates to:
  /// **'Confirm recurring transactions'**
  String get notifAskFirstSummaryTitle;

  /// Body of the ask-first summary notification
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1 {1 transaction needs your confirmation} other {{count} transactions need your confirmation}}'**
  String notifAskFirstSummaryBody(int count);

  /// SnackBar message when the OS notification permission is denied
  ///
  /// In en, this message translates to:
  /// **'Notification permission was denied'**
  String get notifPermissionDenied;

  /// Action opening the OS notification settings after a denied permission
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get notifOpenSettings;

  /// Android notification channel name for bill reminders
  ///
  /// In en, this message translates to:
  /// **'Bill reminders'**
  String get notifChannelBillReminders;

  /// Android notification channel description for bill reminders
  ///
  /// In en, this message translates to:
  /// **'Reminders for upcoming bills'**
  String get notifChannelBillRemindersDesc;

  /// Android notification channel name for budget alerts
  ///
  /// In en, this message translates to:
  /// **'Budget alerts'**
  String get notifChannelBudgetAlerts;

  /// Android notification channel description for budget alerts
  ///
  /// In en, this message translates to:
  /// **'Alerts when a budget crosses a threshold'**
  String get notifChannelBudgetAlertsDesc;

  /// Android notification channel name for the digest
  ///
  /// In en, this message translates to:
  /// **'Spending digest'**
  String get notifChannelDigest;

  /// Android notification channel description for the digest
  ///
  /// In en, this message translates to:
  /// **'Daily or weekly spending summary'**
  String get notifChannelDigestDesc;

  /// Android notification channel name for recurring-posted notices
  ///
  /// In en, this message translates to:
  /// **'Recurring transactions'**
  String get notifChannelRecurringPosted;

  /// Android notification channel description for recurring-posted notices
  ///
  /// In en, this message translates to:
  /// **'Notices when a recurring transaction is posted'**
  String get notifChannelRecurringPostedDesc;

  /// Android notification channel name for automatic-backup reminders
  ///
  /// In en, this message translates to:
  /// **'Automatic backups'**
  String get notifChannelAutoBackup;

  /// Android notification channel description for automatic-backup reminders
  ///
  /// In en, this message translates to:
  /// **'Weekly automatic-backup reminders'**
  String get notifChannelAutoBackupDesc;

  /// Notification settings toggle title for automatic-backup reminders
  ///
  /// In en, this message translates to:
  /// **'Automatic backups'**
  String get notifAutoBackup;

  /// Notification settings toggle subtitle for automatic-backup reminders
  ///
  /// In en, this message translates to:
  /// **'Weekly backup reminders'**
  String get notifAutoBackupSubtitle;

  /// Title of the weekly automatic-backup reminder notification
  ///
  /// In en, this message translates to:
  /// **'Time for your weekly backup'**
  String get notifAutoBackupTitle;

  /// Body of the weekly automatic-backup reminder notification
  ///
  /// In en, this message translates to:
  /// **'Open BudgetWise to back up your data'**
  String get notifAutoBackupBody;

  /// Title of the settings screen
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Settings row opening the notification settings
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotificationsTitle;

  /// Subtitle of the settings row opening the notification settings
  ///
  /// In en, this message translates to:
  /// **'Reminders, alerts and quiet hours'**
  String get settingsNotificationsSubtitle;

  /// Tooltip of the dashboard privacy-mode toggle when amounts are currently visible
  ///
  /// In en, this message translates to:
  /// **'Hide amounts'**
  String get privacyToggleOn;

  /// Tooltip of the dashboard privacy-mode toggle when amounts are currently hidden
  ///
  /// In en, this message translates to:
  /// **'Show amounts'**
  String get privacyToggleOff;

  /// Accessibility description of the dashboard privacy-mode toggle
  ///
  /// In en, this message translates to:
  /// **'Hide all money amounts in the app. Tap again to show them.'**
  String get privacyToggleDescription;

  /// Title of the upcoming bills screen
  ///
  /// In en, this message translates to:
  /// **'Upcoming bills'**
  String get billsTitle;

  /// Section header for past-due bill occurrences
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get billsOverdue;

  /// Section header for bill occurrences due in the next 30 days
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get billsUpcoming;

  /// Section header for already-paid bill occurrences
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get billsPaid;

  /// Button that records a bill occurrence as paid
  ///
  /// In en, this message translates to:
  /// **'Mark paid'**
  String get billsMarkPaid;

  /// Confirmation shown after a bill is marked paid
  ///
  /// In en, this message translates to:
  /// **'Marked as paid'**
  String get billsMarkedPaid;

  /// Due-date label for a bill due today
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get billsDueToday;

  /// Due-date label for a bill due tomorrow
  ///
  /// In en, this message translates to:
  /// **'Due tomorrow'**
  String get billsDueTomorrow;

  /// Due-date label for a bill due 2-7 days out
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{In {count} days}}'**
  String billsDueInDays(int count);

  /// Due-date label for a past-due bill
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day overdue} other{{count} days overdue}}'**
  String billsOverdueByDays(int count);

  /// Due-date label for a bill more than 7 days out
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String billsDueOn(String date);

  /// Label for a paid bill occurrence with its due date
  ///
  /// In en, this message translates to:
  /// **'Paid {date}'**
  String billsPaidOn(String date);

  /// Fallback name for a recurring rule without a name
  ///
  /// In en, this message translates to:
  /// **'Unnamed bill'**
  String get billsUnnamedRule;

  /// Empty-state title when no recurring rules exist
  ///
  /// In en, this message translates to:
  /// **'No recurring bills'**
  String get billsEmptyNoRulesTitle;

  /// Empty-state body when no recurring rules exist
  ///
  /// In en, this message translates to:
  /// **'Bills you set up as recurring rules will appear here with their due dates.'**
  String get billsEmptyNoRulesBody;

  /// Empty-state title when no bills are due
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get billsEmptyCaughtUpTitle;

  /// Empty-state body when no bills are due
  ///
  /// In en, this message translates to:
  /// **'No bills due in the next 30 days.'**
  String get billsEmptyCaughtUpBody;

  /// Error shown when the bills list fails to load
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load bills'**
  String get billsLoadError;

  /// Title of the subscriptions screen
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get subTitle;

  /// Label for the normalized combined monthly subscription burn
  ///
  /// In en, this message translates to:
  /// **'Monthly burn'**
  String get subMonthlyBurn;

  /// Label for the normalized combined yearly subscription burn
  ///
  /// In en, this message translates to:
  /// **'Yearly burn'**
  String get subYearlyBurn;

  /// Section header for monthly subscriptions
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get subMonthlyGroup;

  /// Section header for yearly subscriptions
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get subYearlyGroup;

  /// Section header for subscriptions with a daily or weekly cadence
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get subOtherGroup;

  /// Section header for active recurring rules not flagged as subscriptions
  ///
  /// In en, this message translates to:
  /// **'Other recurring rules'**
  String get subOtherRules;

  /// Accessibility label of the switch that flags a recurring rule as a subscription
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get subSubscriptionSwitch;

  /// Fallback name for a subscription rule without a name
  ///
  /// In en, this message translates to:
  /// **'Unnamed subscription'**
  String get subUnnamedRule;

  /// Cadence label for a daily subscription
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get subDaily;

  /// Cadence label for a weekly subscription
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get subWeekly;

  /// Cadence label for a monthly subscription
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get subMonthly;

  /// Cadence label for a yearly subscription
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get subYearly;

  /// Cadence label for a subscription every N days
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Every {count} days}}'**
  String subEveryNDays(int count);

  /// Cadence label for a subscription every N weeks
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Every {count} weeks}}'**
  String subEveryNWeeks(int count);

  /// Cadence label for a subscription every N months
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Every {count} months}}'**
  String subEveryNMonths(int count);

  /// Cadence label for a subscription every N years
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Every {count} years}}'**
  String subEveryNYears(int count);

  /// Empty-state title when no recurring rules exist at all
  ///
  /// In en, this message translates to:
  /// **'No recurring rules'**
  String get subEmptyNoRulesTitle;

  /// Empty-state body when no recurring rules exist at all
  ///
  /// In en, this message translates to:
  /// **'Recurring rules you create will appear here. Flag them as subscriptions to track what they cost.'**
  String get subEmptyNoRulesBody;

  /// Title shown when recurring rules exist but none are flagged as subscriptions
  ///
  /// In en, this message translates to:
  /// **'No subscriptions yet'**
  String get subEmptyNoSubscriptionsTitle;

  /// Body shown when recurring rules exist but none are flagged as subscriptions
  ///
  /// In en, this message translates to:
  /// **'Turn on the Subscription switch on a recurring rule below to see its monthly and yearly cost here.'**
  String get subEmptyNoSubscriptionsBody;

  /// Error shown when the subscriptions view fails to load
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load subscriptions'**
  String get subLoadError;

  /// Goals screen title
  ///
  /// In en, this message translates to:
  /// **'Savings goals'**
  String get goalTitle;

  /// FAB tooltip for adding a goal
  ///
  /// In en, this message translates to:
  /// **'New goal'**
  String get goalAdd;

  /// Title of the archived goals screen
  ///
  /// In en, this message translates to:
  /// **'Archived goals'**
  String get goalArchived;

  /// Empty-state title on the goals screen
  ///
  /// In en, this message translates to:
  /// **'No savings goals yet'**
  String get goalEmptyTitle;

  /// Empty-state body on the goals screen
  ///
  /// In en, this message translates to:
  /// **'Create a goal to start tracking your savings progress.'**
  String get goalEmptyBody;

  /// Error shown when goals fail to load
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load goals'**
  String get goalLoadFailed;

  /// Saved vs target summary with preformatted amounts
  ///
  /// In en, this message translates to:
  /// **'{saved} of {target}'**
  String goalOf(String saved, String target);

  /// Target date label with preformatted date
  ///
  /// In en, this message translates to:
  /// **'Target: {date}'**
  String goalTargetDateLabel(String date);

  /// Label when a goal is fully funded
  ///
  /// In en, this message translates to:
  /// **'Goal reached'**
  String get goalComplete;

  /// Remaining amount with preformatted amount
  ///
  /// In en, this message translates to:
  /// **'{amount} to go'**
  String goalRemainingToGo(String amount);

  /// Overfunded amount with preformatted amount
  ///
  /// In en, this message translates to:
  /// **'{amount} over target'**
  String goalOverTarget(String amount);

  /// Label for the goal name field
  ///
  /// In en, this message translates to:
  /// **'Goal name'**
  String get goalName;

  /// Validation error for a blank goal name
  ///
  /// In en, this message translates to:
  /// **'Enter a name for the goal'**
  String get goalNameRequired;

  /// Label for the goal target amount field
  ///
  /// In en, this message translates to:
  /// **'Target amount'**
  String get goalTargetAmount;

  /// Validation error for the target amount
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount greater than zero'**
  String get goalAmountInvalid;

  /// Label for the currency picker
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get goalCurrency;

  /// Label for the target date row
  ///
  /// In en, this message translates to:
  /// **'Target date'**
  String get goalTargetDate;

  /// Label when a goal has no target date
  ///
  /// In en, this message translates to:
  /// **'No target date'**
  String get goalNoTargetDate;

  /// Button to clear the target date
  ///
  /// In en, this message translates to:
  /// **'Clear date'**
  String get goalClearDate;

  /// Label for the linked account row
  ///
  /// In en, this message translates to:
  /// **'Linked account'**
  String get goalLinkedAccount;

  /// Label when no account is linked
  ///
  /// In en, this message translates to:
  /// **'No linked account'**
  String get goalNoLinkedAccount;

  /// Label for the icon picker
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get goalIcon;

  /// Label for the color picker
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get goalColor;

  /// Save button in the goal editor
  ///
  /// In en, this message translates to:
  /// **'Save goal'**
  String get goalSave;

  /// Error when saving a goal fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the goal. Check the values and try again.'**
  String get goalSaveFailed;

  /// Menu item to edit a goal
  ///
  /// In en, this message translates to:
  /// **'Edit goal'**
  String get goalEdit;

  /// Title of the goal editor in add mode
  ///
  /// In en, this message translates to:
  /// **'New goal'**
  String get goalNew;

  /// Contribution history section title
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get goalHistory;

  /// Empty contribution history
  ///
  /// In en, this message translates to:
  /// **'No contributions yet.'**
  String get goalHistoryEmpty;

  /// Show-more button for the contribution history
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get goalHistoryShowMore;

  /// Contribute button
  ///
  /// In en, this message translates to:
  /// **'Contribute'**
  String get goalContribute;

  /// Withdraw button
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get goalWithdraw;

  /// Menu item to archive a goal
  ///
  /// In en, this message translates to:
  /// **'Archive goal'**
  String get goalArchive;

  /// Menu item to unarchive a goal
  ///
  /// In en, this message translates to:
  /// **'Unarchive goal'**
  String get goalUnarchive;

  /// Menu item to delete a goal
  ///
  /// In en, this message translates to:
  /// **'Delete goal'**
  String get goalDelete;

  /// Delete confirmation title
  ///
  /// In en, this message translates to:
  /// **'Delete this goal?'**
  String get goalDeleteTitle;

  /// Delete confirmation body
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes the goal and all of its contributions.'**
  String get goalDeleteBody;

  /// Delete confirmation title for a contribution
  ///
  /// In en, this message translates to:
  /// **'Delete this entry?'**
  String get goalDeleteContributionTitle;

  /// Delete confirmation body for a contribution
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes the contribution.'**
  String get goalDeleteContributionBody;

  /// Badge shown on contributions linked to a transaction
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get goalLinked;

  /// Title of the contribution sheet
  ///
  /// In en, this message translates to:
  /// **'Add contribution'**
  String get goalContributeTitle;

  /// Title of the withdrawal sheet
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get goalWithdrawTitle;

  /// Title of the contribution sheet in edit mode
  ///
  /// In en, this message translates to:
  /// **'Edit entry'**
  String get goalEditContributionTitle;

  /// Label for the amount field
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get goalAmount;

  /// Label for the date field
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get goalDate;

  /// Label for the note field
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get goalNote;

  /// Button to link a transaction
  ///
  /// In en, this message translates to:
  /// **'Link a transaction'**
  String get goalLinkTransaction;

  /// Button to change the linked transaction
  ///
  /// In en, this message translates to:
  /// **'Change transaction'**
  String get goalChangeTransaction;

  /// Button to remove the transaction link
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get goalUnlinkTransaction;

  /// Title of the transaction picker dialog
  ///
  /// In en, this message translates to:
  /// **'Choose a transaction'**
  String get goalPickTransactionTitle;

  /// Error when the linked transaction currency mismatches
  ///
  /// In en, this message translates to:
  /// **'That transaction uses a different currency than the goal.'**
  String get goalLinkCurrencyMismatch;

  /// Error when a withdrawal exceeds the saved total
  ///
  /// In en, this message translates to:
  /// **'You can\'t withdraw more than the saved amount.'**
  String get goalWithdrawTooMuch;

  /// Projection card title
  ///
  /// In en, this message translates to:
  /// **'On-track projection'**
  String get goalProjectionTitle;

  /// Required monthly saving label
  ///
  /// In en, this message translates to:
  /// **'Needed per month'**
  String get goalRequiredMonthly;

  /// Actual saving pace label
  ///
  /// In en, this message translates to:
  /// **'Your pace'**
  String get goalActualPace;

  /// Projected completion date label
  ///
  /// In en, this message translates to:
  /// **'Projected completion'**
  String get goalProjectedCompletion;

  /// Verdict when the pace meets the required saving
  ///
  /// In en, this message translates to:
  /// **'On track'**
  String get goalOnTrack;

  /// Verdict when the pace is below the required saving
  ///
  /// In en, this message translates to:
  /// **'Off track'**
  String get goalOffTrack;

  /// Shown when no day has elapsed to measure a pace
  ///
  /// In en, this message translates to:
  /// **'No saving history yet'**
  String get goalNoPace;

  /// Hint when the goal has no target date
  ///
  /// In en, this message translates to:
  /// **'Add a target date to see the required monthly saving.'**
  String get goalNoTargetDateHint;

  /// Verdict when the target date passed unfunded
  ///
  /// In en, this message translates to:
  /// **'Past the target date'**
  String get goalPastDue;

  /// Verdict when the goal is fully funded
  ///
  /// In en, this message translates to:
  /// **'Funded'**
  String get goalFunded;

  /// Per-type toggle title for goal milestone alerts
  ///
  /// In en, this message translates to:
  /// **'Goal milestones'**
  String get notifGoalMilestones;

  /// Per-type toggle subtitle for goal milestone alerts
  ///
  /// In en, this message translates to:
  /// **'Alerts when a savings goal reaches 25%, 50%, 75% or 100%'**
  String get notifGoalMilestonesSubtitle;

  /// Android channel name for goal milestones
  ///
  /// In en, this message translates to:
  /// **'Goal milestones'**
  String get notifChannelGoalMilestones;

  /// Android channel description for goal milestones
  ///
  /// In en, this message translates to:
  /// **'Milestone alerts for savings goals'**
  String get notifChannelGoalMilestonesDesc;

  /// Notification title for a goal milestone
  ///
  /// In en, this message translates to:
  /// **'Savings goal milestone'**
  String get notifGoalMilestoneTitle;

  /// Notification body for a goal milestone
  ///
  /// In en, this message translates to:
  /// **'Goal \'{name}\' reached {percent}'**
  String notifGoalMilestoneBody(String name, String percent);

  /// Dashboard goals card title
  ///
  /// In en, this message translates to:
  /// **'Savings goals'**
  String get dashGoalsTitle;

  /// Link to the goals screen
  ///
  /// In en, this message translates to:
  /// **'View all goals'**
  String get dashGoalsViewAll;

  /// Dashboard goals card empty state
  ///
  /// In en, this message translates to:
  /// **'No savings goals yet'**
  String get dashGoalsEmpty;

  /// Dashboard goals card CTA
  ///
  /// In en, this message translates to:
  /// **'Create a goal'**
  String get dashGoalsCreate;

  /// No description provided for @goalArchivedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No archived goals.'**
  String get goalArchivedEmpty;

  /// Debts screen title
  ///
  /// In en, this message translates to:
  /// **'Debts'**
  String get debtTitle;

  /// Add-debt FAB tooltip
  ///
  /// In en, this message translates to:
  /// **'Add debt'**
  String get debtAdd;

  /// Empty-state title when there are no open debts
  ///
  /// In en, this message translates to:
  /// **'No open debts'**
  String get debtEmptyTitle;

  /// Empty-state body on the debts screen
  ///
  /// In en, this message translates to:
  /// **'Record money you lent to someone or borrowed from them, and track repayments here.'**
  String get debtEmptyBody;

  /// Empty-state title when there are no closed debts
  ///
  /// In en, this message translates to:
  /// **'No closed debts'**
  String get debtClosedEmptyTitle;

  /// Empty-state body for the closed filter
  ///
  /// In en, this message translates to:
  /// **'Debts you close stay here for history.'**
  String get debtClosedEmptyBody;

  /// Error message when debts fail to load
  ///
  /// In en, this message translates to:
  /// **'Could not load debts.'**
  String get debtLoadFailed;

  /// Open-debts filter label
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get debtFilterOpen;

  /// Closed-debts filter label
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get debtFilterClosed;

  /// All-directions filter chip
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get debtFilterAll;

  /// Lent-direction filter chip
  ///
  /// In en, this message translates to:
  /// **'Lent'**
  String get debtFilterLent;

  /// Borrowed-direction filter chip
  ///
  /// In en, this message translates to:
  /// **'Borrowed'**
  String get debtFilterBorrowed;

  /// Direction label: the user lent money
  ///
  /// In en, this message translates to:
  /// **'Lent'**
  String get debtLent;

  /// Direction label: the user borrowed money
  ///
  /// In en, this message translates to:
  /// **'Borrowed'**
  String get debtBorrowed;

  /// Debt status label: open
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get debtStatusOpen;

  /// Debt status label: closed
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get debtStatusClosed;

  /// Overdue section header on the debts screen
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get debtOverdue;

  /// Debt editor title in add mode
  ///
  /// In en, this message translates to:
  /// **'New debt'**
  String get debtNew;

  /// Debt editor title in edit mode
  ///
  /// In en, this message translates to:
  /// **'Edit debt'**
  String get debtEdit;

  /// Debt editor save button
  ///
  /// In en, this message translates to:
  /// **'Save debt'**
  String get debtSave;

  /// Error when the debt fails validation or save
  ///
  /// In en, this message translates to:
  /// **'Could not save the debt. Check the amount and try again.'**
  String get debtSaveFailed;

  /// Counterparty field label
  ///
  /// In en, this message translates to:
  /// **'Counterparty'**
  String get debtCounterparty;

  /// Validation error for a blank counterparty
  ///
  /// In en, this message translates to:
  /// **'Enter who the debt is with'**
  String get debtCounterpartyRequired;

  /// Amount field label
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get debtAmount;

  /// Validation error for an invalid amount
  ///
  /// In en, this message translates to:
  /// **'Enter a valid positive amount'**
  String get debtAmountInvalid;

  /// Currency row label
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get debtCurrency;

  /// Debt date row label
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get debtDate;

  /// Due-date row label
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get debtDueDate;

  /// Due-date placeholder when none is set
  ///
  /// In en, this message translates to:
  /// **'No due date'**
  String get debtNoDueDate;

  /// Due-date label shown when none is set
  ///
  /// In en, this message translates to:
  /// **'No due date'**
  String get debtNoDueDateLabel;

  /// Button clearing the due date
  ///
  /// In en, this message translates to:
  /// **'Clear due date'**
  String get debtClearDueDate;

  /// Note field label
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get debtNote;

  /// Remaining-balance label
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get debtRemaining;

  /// Original principal label
  ///
  /// In en, this message translates to:
  /// **'Principal'**
  String get debtOriginal;

  /// Paid-total label
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get debtPaid;

  /// Due-date label for a future due date
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String debtDueOn(String date);

  /// Due-date label when the due date is today
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get debtDueToday;

  /// Overdue label with day count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day overdue} other{{count} days overdue}}'**
  String debtOverdueByDays(int count);

  /// Close-debt action label
  ///
  /// In en, this message translates to:
  /// **'Close debt'**
  String get debtClose;

  /// Reopen-debt action label
  ///
  /// In en, this message translates to:
  /// **'Reopen debt'**
  String get debtReopen;

  /// Close-debt confirm dialog title
  ///
  /// In en, this message translates to:
  /// **'Close this debt?'**
  String get debtCloseTitle;

  /// Close-debt confirm body when fully paid
  ///
  /// In en, this message translates to:
  /// **'The debt will be kept for history. You can reopen it later.'**
  String get debtCloseBody;

  /// Close-debt confirm body when a balance remains
  ///
  /// In en, this message translates to:
  /// **'The remaining {amount} will be marked as forgiven. The debt will be kept for history, and you can reopen it later.'**
  String debtCloseBodyWithRemainder(String amount);

  /// Delete-debt action label
  ///
  /// In en, this message translates to:
  /// **'Delete debt'**
  String get debtDelete;

  /// Delete-debt confirm dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete this debt?'**
  String get debtDeleteTitle;

  /// Delete-debt confirm dialog body
  ///
  /// In en, this message translates to:
  /// **'The debt and all of its payments will be permanently deleted.'**
  String get debtDeleteBody;

  /// Record-payment button label
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get debtRecordPayment;

  /// Record-payment sheet title
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get debtPaymentTitle;

  /// Edit-payment sheet title
  ///
  /// In en, this message translates to:
  /// **'Edit payment'**
  String get debtEditPaymentTitle;

  /// Payment amount field label
  ///
  /// In en, this message translates to:
  /// **'Payment amount'**
  String get debtPaymentAmount;

  /// Payment date row label
  ///
  /// In en, this message translates to:
  /// **'Payment date'**
  String get debtPaymentDate;

  /// Payment note field label
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get debtPaymentNote;

  /// Link-transaction button label
  ///
  /// In en, this message translates to:
  /// **'Link a transaction'**
  String get debtLinkTransaction;

  /// Transaction picker title
  ///
  /// In en, this message translates to:
  /// **'Link a transaction'**
  String get debtPickTransactionTitle;

  /// Linked-transaction badge
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get debtLinked;

  /// Unlink-transaction button
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get debtUnlinkTransaction;

  /// Error when the linked transaction currency differs
  ///
  /// In en, this message translates to:
  /// **'The linked transaction must use the debt\'s currency'**
  String get debtLinkCurrencyMismatch;

  /// Delete-payment confirm dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete this payment?'**
  String get debtDeletePaymentTitle;

  /// Delete-payment confirm dialog body
  ///
  /// In en, this message translates to:
  /// **'The payment will be removed and the remaining balance recalculated.'**
  String get debtDeletePaymentBody;

  /// Payment history section title
  ///
  /// In en, this message translates to:
  /// **'Payment history'**
  String get debtHistory;

  /// Empty payment-history text
  ///
  /// In en, this message translates to:
  /// **'No payments recorded yet.'**
  String get debtHistoryEmpty;

  /// Show-more button for the payment history
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get debtHistoryShowMore;

  /// Dashboard debts card title
  ///
  /// In en, this message translates to:
  /// **'Debts'**
  String get dashDebtsTitle;

  /// Dashboard debts card lent-outstanding row
  ///
  /// In en, this message translates to:
  /// **'Lent out'**
  String get dashDebtsLent;

  /// Dashboard debts card borrowed-outstanding row
  ///
  /// In en, this message translates to:
  /// **'Borrowed'**
  String get dashDebtsBorrowed;

  /// Link to the debts screen
  ///
  /// In en, this message translates to:
  /// **'View all debts'**
  String get dashDebtsViewAll;

  /// Dashboard debts card empty state
  ///
  /// In en, this message translates to:
  /// **'No debts tracked'**
  String get dashDebtsEmpty;

  /// Dashboard debts card CTA
  ///
  /// In en, this message translates to:
  /// **'Record a debt'**
  String get dashDebtsCreate;

  /// Settings row title for the CSV import
  ///
  /// In en, this message translates to:
  /// **'Import CSV'**
  String get settingsImportTitle;

  /// Settings row subtitle for the CSV import
  ///
  /// In en, this message translates to:
  /// **'Import transactions from a bank CSV file'**
  String get settingsImportSubtitle;

  /// Title of the CSV import wizard
  ///
  /// In en, this message translates to:
  /// **'Import transactions'**
  String get importTitle;

  /// Import wizard step: pick the file
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get importStepFile;

  /// Import wizard step: map columns and formats
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get importStepMapping;

  /// Import wizard step: row preview and errors
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get importStepPreview;

  /// Import wizard step: review duplicates
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get importStepDuplicates;

  /// Import wizard step: review and import
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get importStepReview;

  /// Button opening the file picker in the import wizard
  ///
  /// In en, this message translates to:
  /// **'Choose CSV file'**
  String get importPickFile;

  /// Import wizard file step empty state
  ///
  /// In en, this message translates to:
  /// **'No file chosen yet.'**
  String get importNoFile;

  /// Number of data rows in the picked import file
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No data rows} =1{1 data row} other{{count} data rows}}'**
  String importFileRows(num count);

  /// Number of columns in the picked import file
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No columns} =1{1 column} other{{count} columns}}'**
  String importFileColumns(num count);

  /// Auto-detected CSV delimiter shown after picking a file
  ///
  /// In en, this message translates to:
  /// **'Detected delimiter: {delimiter}'**
  String importDetectedDelimiter(Object delimiter);

  /// Note shown after a file is picked
  ///
  /// In en, this message translates to:
  /// **'Column mapping was guessed from the header row - check it on the next step.'**
  String get importSuggestedMapping;

  /// Error when the picked import file exceeds the size limit
  ///
  /// In en, this message translates to:
  /// **'The file is too large to import (10 MB max).'**
  String get importFileTooLarge;

  /// Error when the picked file fails CSV parsing
  ///
  /// In en, this message translates to:
  /// **'The file could not be read as a CSV file.'**
  String get importFileUnreadable;

  /// Label for the CSV delimiter selector
  ///
  /// In en, this message translates to:
  /// **'Delimiter'**
  String get importDelimiter;

  /// Delimiter option: detect from the file
  ///
  /// In en, this message translates to:
  /// **'Auto-detect'**
  String get importDelimiterAuto;

  /// Delimiter option
  ///
  /// In en, this message translates to:
  /// **'Comma (,)'**
  String get importDelimiterComma;

  /// Delimiter option
  ///
  /// In en, this message translates to:
  /// **'Semicolon (;)'**
  String get importDelimiterSemicolon;

  /// Delimiter option
  ///
  /// In en, this message translates to:
  /// **'Tab'**
  String get importDelimiterTab;

  /// Toggle for treating the first CSV row as a header
  ///
  /// In en, this message translates to:
  /// **'First row is a header'**
  String get importHasHeader;

  /// Label for the import target account picker
  ///
  /// In en, this message translates to:
  /// **'Target account'**
  String get importTargetAccount;

  /// Hint for the import target account picker
  ///
  /// In en, this message translates to:
  /// **'Imported transactions go into this account.'**
  String get importTargetAccountHint;

  /// Placeholder of the import target account picker
  ///
  /// In en, this message translates to:
  /// **'Select account'**
  String get importSelectAccount;

  /// Label for the date format preset selector
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get importDateFormat;

  /// Date format option opening the custom pattern field
  ///
  /// In en, this message translates to:
  /// **'Custom pattern...'**
  String get importDateFormatCustom;

  /// Label for the custom date pattern field
  ///
  /// In en, this message translates to:
  /// **'Custom date pattern'**
  String get importCustomPattern;

  /// Hint for the custom date pattern field
  ///
  /// In en, this message translates to:
  /// **'e.g. yyyy-MM-dd'**
  String get importCustomPatternHint;

  /// Label for the amount column mode selector
  ///
  /// In en, this message translates to:
  /// **'Amount format'**
  String get importAmountMode;

  /// Amount mode option: human-formatted decimals
  ///
  /// In en, this message translates to:
  /// **'Decimal (12.50)'**
  String get importAmountModeDecimal;

  /// Amount mode option: integer minor units
  ///
  /// In en, this message translates to:
  /// **'Minor units (1250)'**
  String get importAmountModeMinor;

  /// Label for the decimal separator selector
  ///
  /// In en, this message translates to:
  /// **'Decimal separator'**
  String get importDecimalSeparator;

  /// Label for the thousands separator selector
  ///
  /// In en, this message translates to:
  /// **'Thousands separator'**
  String get importThousandsSeparator;

  /// Thousands separator option
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get importThousandsNone;

  /// Thousands separator option
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get importThousandsSpace;

  /// Thousands separator option
  ///
  /// In en, this message translates to:
  /// **'Apostrophe (\')'**
  String get importThousandsApostrophe;

  /// Label for the sign convention selector
  ///
  /// In en, this message translates to:
  /// **'Amount sign convention'**
  String get importSignConvention;

  /// Sign convention option
  ///
  /// In en, this message translates to:
  /// **'Signed (negative = expense)'**
  String get importSignSigned;

  /// Sign convention option
  ///
  /// In en, this message translates to:
  /// **'Debit / credit columns'**
  String get importSignDebitCredit;

  /// Sign convention option
  ///
  /// In en, this message translates to:
  /// **'Always positive'**
  String get importSignPositive;

  /// Label for the transaction type source selector
  ///
  /// In en, this message translates to:
  /// **'Transaction type'**
  String get importTypeSource;

  /// Type source option
  ///
  /// In en, this message translates to:
  /// **'Same type for all rows'**
  String get importTypeFixed;

  /// Type source option
  ///
  /// In en, this message translates to:
  /// **'From a column'**
  String get importTypeColumn;

  /// Transaction type option in the import wizard
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get importTypeExpense;

  /// Transaction type option in the import wizard
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get importTypeIncome;

  /// Type column value with no expense/income mapping yet
  ///
  /// In en, this message translates to:
  /// **'Not mapped'**
  String get importTypeValueUnmapped;

  /// Label for the date column picker
  ///
  /// In en, this message translates to:
  /// **'Date column'**
  String get importColumnDate;

  /// Label for the amount column picker
  ///
  /// In en, this message translates to:
  /// **'Amount column'**
  String get importColumnAmount;

  /// Label for the debit column picker
  ///
  /// In en, this message translates to:
  /// **'Debit column'**
  String get importColumnDebit;

  /// Label for the credit column picker
  ///
  /// In en, this message translates to:
  /// **'Credit column'**
  String get importColumnCredit;

  /// Label for the type column picker
  ///
  /// In en, this message translates to:
  /// **'Type column'**
  String get importColumnType;

  /// Label for the payee column picker
  ///
  /// In en, this message translates to:
  /// **'Payee column'**
  String get importColumnPayee;

  /// Label for the note column picker
  ///
  /// In en, this message translates to:
  /// **'Note column'**
  String get importColumnNote;

  /// Label for the category column picker
  ///
  /// In en, this message translates to:
  /// **'Category column'**
  String get importColumnCategory;

  /// Label for the account column picker
  ///
  /// In en, this message translates to:
  /// **'Account column'**
  String get importColumnAccount;

  /// Column picker option: no column mapped
  ///
  /// In en, this message translates to:
  /// **'-'**
  String get importNoColumn;

  /// Column picker label when the file has no header row
  ///
  /// In en, this message translates to:
  /// **'Column {number}'**
  String importColumnNumbered(Object number);

  /// Title of the live row preview on the mapping step
  ///
  /// In en, this message translates to:
  /// **'Sample rows'**
  String get importSampleRows;

  /// Count of import rows that parsed cleanly
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No valid rows} =1{1 valid row} other{{count} valid rows}}'**
  String importPreviewValid(num count);

  /// Count of import rows with errors
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No errors} =1{1 row with errors} other{{count} rows with errors}}'**
  String importPreviewErrors(num count);

  /// Count of duplicate import rows
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No duplicates} =1{1 duplicate} other{{count} duplicates}}'**
  String importPreviewDuplicates(num count);

  /// Hint on the import preview step
  ///
  /// In en, this message translates to:
  /// **'Rows with errors are skipped automatically.'**
  String get importPreviewHint;

  /// Preview step message when no row has errors
  ///
  /// In en, this message translates to:
  /// **'All rows parsed cleanly.'**
  String get importNoErrors;

  /// Label prefix for one import data row
  ///
  /// In en, this message translates to:
  /// **'Row {number}'**
  String importRowNumber(Object number);

  /// Show-more button for the import error report
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get importPreviewShowMore;

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: date is blank.'**
  String importRowErrorEmptyDate(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: date does not match the selected format.'**
  String importRowErrorInvalidDate(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: amount is blank.'**
  String importRowErrorEmptyAmount(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: amount is not a number.'**
  String importRowErrorInvalidAmount(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: amount is zero.'**
  String importRowErrorZeroAmount(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: amount is negative.'**
  String importRowErrorNegativeAmount(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: both debit and credit have amounts.'**
  String importRowErrorAmbiguousAmount(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: type is blank.'**
  String importRowErrorEmptyType(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: type value is not mapped to expense or income.'**
  String importRowErrorUnmappedType(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: transfers cannot be imported.'**
  String importRowErrorTransferNotSupported(Object row);

  /// Import row error
  ///
  /// In en, this message translates to:
  /// **'Row {row}: the account does not exist.'**
  String importRowErrorUnknownAccount(Object row);

  /// Import row warning
  ///
  /// In en, this message translates to:
  /// **'Row {row}: category \"{name}\" is unknown - imports uncategorized.'**
  String importRowWarningUnknownCategory(Object name, Object row);

  /// Hint on the duplicates review step
  ///
  /// In en, this message translates to:
  /// **'These rows look like transactions you already have. Unchecked rows are skipped.'**
  String get importDuplicatesHint;

  /// Duplicates step empty state
  ///
  /// In en, this message translates to:
  /// **'No duplicates found.'**
  String get importDuplicatesEmpty;

  /// Duplicate reason: matches an existing transaction
  ///
  /// In en, this message translates to:
  /// **'Already in BudgetWise'**
  String get importDuplicateExisting;

  /// Duplicate reason: matches another row in the file
  ///
  /// In en, this message translates to:
  /// **'Duplicate within this file'**
  String get importDuplicateWithinFile;

  /// Checkbox label for including a duplicate row
  ///
  /// In en, this message translates to:
  /// **'Import anyway'**
  String get importIncludeDuplicate;

  /// Import review step summary
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No rows} =1{1 row} other{{count} rows}} will be imported into {account}.'**
  String importReviewSummary(Object account, num count);

  /// Import review step skipped-rows line
  ///
  /// In en, this message translates to:
  /// **'{count} rows will be skipped.'**
  String importReviewSkipped(Object count);

  /// Final import button
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importButton;

  /// Progress label while the import writes
  ///
  /// In en, this message translates to:
  /// **'Importing...'**
  String get importImporting;

  /// Button closing the import wizard after success
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get importDone;

  /// Button restarting the import wizard
  ///
  /// In en, this message translates to:
  /// **'Import another file'**
  String get importStartOver;

  /// Import success message
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No transactions imported} =1{1 transaction imported} other{{count} transactions imported}}'**
  String importResult(num count);

  /// Import success message skipped part
  ///
  /// In en, this message translates to:
  /// **'{count} skipped.'**
  String importResultSkipped(Object count);

  /// Snackbar when the import write fails
  ///
  /// In en, this message translates to:
  /// **'Import failed. Please try again.'**
  String get importFailed;

  /// Wizard continue button
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get importContinue;

  /// Wizard back button
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get importBack;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'Select a date column.'**
  String get importConfigErrorDateColumnRequired;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'Select an amount column.'**
  String get importConfigErrorAmountColumnRequired;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'Select a debit or a credit column.'**
  String get importConfigErrorDebitCreditColumnsRequired;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'Select a type column.'**
  String get importConfigErrorTypeColumnRequired;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'Decimal and thousands separators must differ.'**
  String get importConfigErrorSeparatorConflict;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'Enter a date format pattern.'**
  String get importConfigErrorDateFormatRequired;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'A mapped column is outside the file.'**
  String get importConfigErrorColumnOutOfRange;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'Select a target account.'**
  String get importConfigErrorTargetAccountRequired;

  /// Import config error
  ///
  /// In en, this message translates to:
  /// **'The file contains no data rows.'**
  String get importConfigErrorNoDataRows;

  /// Error when the import preview fails for an unexpected reason
  ///
  /// In en, this message translates to:
  /// **'Could not build the preview. Please try again.'**
  String get importPreviewFailed;

  /// Import mapping step section header
  ///
  /// In en, this message translates to:
  /// **'File format'**
  String get importSectionFormat;

  /// Import mapping step section header
  ///
  /// In en, this message translates to:
  /// **'Column mapping'**
  String get importSectionColumns;

  /// Picked import file name line
  ///
  /// In en, this message translates to:
  /// **'File: {name}'**
  String importFileChosen(Object name);

  /// Duplicate row subtitle: date, transaction type, duplicate reason separated by middots
  ///
  /// In en, this message translates to:
  /// **'{date} · {type} · {reason}'**
  String importDuplicateSubtitle(Object date, Object reason, Object type);

  /// Tooltip of the export button on the transactions screen; also the share sheet subject
  ///
  /// In en, this message translates to:
  /// **'Export as CSV'**
  String get exportCsv;

  /// Tooltip of the statement export button in the account editor
  ///
  /// In en, this message translates to:
  /// **'Export statement'**
  String get exportStatement;

  /// Progress dialog message shown while an export generates
  ///
  /// In en, this message translates to:
  /// **'Exporting…'**
  String get exporting;

  /// SnackBar message when an export fails
  ///
  /// In en, this message translates to:
  /// **'Export failed. Please try again.'**
  String get exportFailed;

  /// Title of the account statement PDF
  ///
  /// In en, this message translates to:
  /// **'Account statement'**
  String get stmtTitle;

  /// Account label in the statement PDF header
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get stmtAccount;

  /// Currency label in the statement PDF header
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get stmtCurrency;

  /// Date column header in the statement PDF table
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get stmtDate;

  /// Description column header in the statement PDF table
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get stmtDescription;

  /// Type column header in the statement PDF table
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get stmtType;

  /// Amount column header in the statement PDF table
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get stmtAmount;

  /// Running-balance column header in the statement PDF table
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get stmtBalance;

  /// Opening balance row label in the statement PDF
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get stmtOpeningBalance;

  /// Closing balance row label in the statement PDF
  ///
  /// In en, this message translates to:
  /// **'Closing balance'**
  String get stmtClosingBalance;

  /// Message in the statement PDF when the period has no transactions
  ///
  /// In en, this message translates to:
  /// **'No transactions in this period.'**
  String get stmtNoTransactions;

  /// Settings row title for backup and restore
  ///
  /// In en, this message translates to:
  /// **'Backup & restore'**
  String get settingsBackupTitle;

  /// Settings row subtitle for backup and restore
  ///
  /// In en, this message translates to:
  /// **'Back up or restore your data'**
  String get settingsBackupSubtitle;

  /// Title of the backup screen
  ///
  /// In en, this message translates to:
  /// **'Backup & restore'**
  String get backupTitle;

  /// Button starting a manual backup
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backupNow;

  /// Subtitle for the manual backup row
  ///
  /// In en, this message translates to:
  /// **'Save your database and attachments to a single file'**
  String get backupNowSubtitle;

  /// Toggle label for backup encryption
  ///
  /// In en, this message translates to:
  /// **'Encrypt with password'**
  String get backupEncrypt;

  /// Subtitle for the backup encryption toggle
  ///
  /// In en, this message translates to:
  /// **'Protect the backup with AES-256 encryption'**
  String get backupEncryptSubtitle;

  /// Backup password field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get backupPassword;

  /// Backup password confirmation field label
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get backupPasswordConfirm;

  /// Error when the two backup passwords differ
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get backupPasswordsMismatch;

  /// Error when encryption is on but no password was entered
  ///
  /// In en, this message translates to:
  /// **'Enter a password'**
  String get backupPasswordRequired;

  /// Button saving the backup via the system save dialog
  ///
  /// In en, this message translates to:
  /// **'Save to files'**
  String get backupSave;

  /// Button sharing the backup via the share sheet
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get backupShare;

  /// Confirmation that the backup was saved
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// Confirmation that the backup was shared
  ///
  /// In en, this message translates to:
  /// **'Backup shared'**
  String get backupShared;

  /// Error message when backup creation fails, with the reason
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {reason}'**
  String backupFailedDetail(String reason);

  /// Cancel button in backup dialogs
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get backupCancel;

  /// Section header for the restore row
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreSectionTitle;

  /// Subtitle for the restore row
  ///
  /// In en, this message translates to:
  /// **'Restore from a backup file'**
  String get restoreSubtitle;

  /// Button opening the backup file picker
  ///
  /// In en, this message translates to:
  /// **'Choose backup file'**
  String get restorePick;

  /// Title of the encrypted-backup password prompt
  ///
  /// In en, this message translates to:
  /// **'Enter backup password'**
  String get restorePasswordTitle;

  /// Subtitle of the encrypted-backup password prompt
  ///
  /// In en, this message translates to:
  /// **'This backup is encrypted'**
  String get restorePasswordSubtitle;

  /// Button confirming the backup password
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get restoreUnlock;

  /// Title of the restore confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Restore this backup?'**
  String get restoreConfirmTitle;

  /// Backup creation date line in the restore confirmation
  ///
  /// In en, this message translates to:
  /// **'Created {date}'**
  String restoreConfirmCreated(String date);

  /// Backup schema version line in the restore confirmation
  ///
  /// In en, this message translates to:
  /// **'Schema version {version}'**
  String restoreConfirmSchema(int version);

  /// Line in the restore confirmation for encrypted backups
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup'**
  String get restoreConfirmEncrypted;

  /// Line in the restore confirmation for unencrypted backups
  ///
  /// In en, this message translates to:
  /// **'Unencrypted backup'**
  String get restoreConfirmUnencrypted;

  /// Warning in the restore confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Your current data will be replaced. A safety copy is kept automatically.'**
  String get restoreSafetyNote;

  /// Confirm button starting the restore
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreConfirm;

  /// Confirmation that the restore finished
  ///
  /// In en, this message translates to:
  /// **'Restore complete'**
  String get restoreSuccess;

  /// Error message when restore fails, with the reason
  ///
  /// In en, this message translates to:
  /// **'Restore failed: {reason}'**
  String restoreFailedDetail(String reason);

  /// Error when the picked file is not a backup
  ///
  /// In en, this message translates to:
  /// **'This file is not a BudgetWise backup.'**
  String get backupErrorNotABackup;

  /// Error when an encrypted backup is opened without a password
  ///
  /// In en, this message translates to:
  /// **'This backup is encrypted. Enter the password.'**
  String get backupErrorNeedsPassword;

  /// Error when backup decryption fails
  ///
  /// In en, this message translates to:
  /// **'Wrong password, or the backup file is damaged.'**
  String get backupErrorWrongPasswordOrCorrupt;

  /// Error when the backup archive is corrupt
  ///
  /// In en, this message translates to:
  /// **'This backup file is damaged and cannot be restored.'**
  String get backupErrorCorrupt;

  /// Error when the backup schema is newer than the app
  ///
  /// In en, this message translates to:
  /// **'This backup was made by a newer version of BudgetWise. Update the app to restore it.'**
  String get backupErrorNewerSchema;

  /// Error when a filesystem operation fails during backup or restore
  ///
  /// In en, this message translates to:
  /// **'A file error interrupted the operation.'**
  String get backupErrorIo;

  /// Settings row title for automatic backups
  ///
  /// In en, this message translates to:
  /// **'Automatic backups'**
  String get backupAutoTitle;

  /// Settings row subtitle for automatic backups
  ///
  /// In en, this message translates to:
  /// **'Weekly backups to a folder you choose'**
  String get backupAutoSubtitle;

  /// Automatic-backup settings row state when enabled
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get autoBackupStateOn;

  /// Automatic-backup settings row state when disabled
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get autoBackupStateOff;

  /// Toggle title enabling automatic backups
  ///
  /// In en, this message translates to:
  /// **'Automatic backup'**
  String get autoBackupEnabled;

  /// Subtitle of the automatic-backup toggle
  ///
  /// In en, this message translates to:
  /// **'Back up your data automatically every week'**
  String get autoBackupEnabledSubtitle;

  /// Note that automatic backups are not encrypted
  ///
  /// In en, this message translates to:
  /// **'Automatic backups are stored unencrypted.'**
  String get autoBackupUnencryptedNote;

  /// Label of the automatic-backup weekday picker
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get autoBackupDay;

  /// Label of the automatic-backup time picker
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get autoBackupTime;

  /// Label of the automatic-backup folder row
  ///
  /// In en, this message translates to:
  /// **'Backup folder'**
  String get autoBackupFolder;

  /// Shown when no custom backup folder is chosen
  ///
  /// In en, this message translates to:
  /// **'Default folder'**
  String get autoBackupFolderDefault;

  /// Button opening the backup folder picker
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get autoBackupFolderChange;

  /// Title of the backup folder picker dialog
  ///
  /// In en, this message translates to:
  /// **'Choose backup folder'**
  String get autoBackupPickFolder;

  /// Label of the keep-last-N stepper
  ///
  /// In en, this message translates to:
  /// **'Backups to keep'**
  String get autoBackupKeepCount;

  /// Hint under the keep-last-N stepper
  ///
  /// In en, this message translates to:
  /// **'Older automatic backups are deleted automatically'**
  String get autoBackupKeepCountHint;

  /// Label of the last automatic-backup run row
  ///
  /// In en, this message translates to:
  /// **'Last backup'**
  String get autoBackupLastBackup;

  /// Label of the next automatic-backup run row
  ///
  /// In en, this message translates to:
  /// **'Next backup'**
  String get autoBackupNextBackup;

  /// Shown when no automatic backup has run yet
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get autoBackupNever;

  /// Button running an automatic backup immediately
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get autoBackupRunNow;

  /// Progress label while an automatic backup runs
  ///
  /// In en, this message translates to:
  /// **'Creating backup…'**
  String get autoBackupRunning;

  /// Confirmation that the automatic backup was saved
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get autoBackupDone;

  /// Error shown when an automatic backup run fails outside the backup folder
  ///
  /// In en, this message translates to:
  /// **'The automatic backup could not be created. Automatic backups stay on — try again later.'**
  String get autoBackupErrorBackupFailed;

  /// Fallback error shown when an automatic backup fails with an unknown code
  ///
  /// In en, this message translates to:
  /// **'Automatic backup failed for an unknown reason.'**
  String get autoBackupErrorUnknown;

  /// Explanation shown when the backup folder is not writable
  ///
  /// In en, this message translates to:
  /// **'The backup folder can’t be written to. Automatic backups were turned off — choose a folder you can write to, then turn them back on.'**
  String get autoBackupErrorFolderUnwritable;

  /// Hint shown when auto-backup is on but notifications are off
  ///
  /// In en, this message translates to:
  /// **'The weekly reminder needs notifications turned on.'**
  String get autoBackupReminderNeedsNotifications;

  /// Progress label while a backup or restore runs
  ///
  /// In en, this message translates to:
  /// **'Working…'**
  String get backupWorking;

  /// Subtitle on the lock screen under the title
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN to unlock BudgetWise'**
  String get lockSubtitle;

  /// Error shown on the lock screen after a wrong PIN
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN — try again'**
  String get lockWrongPin;

  /// Button opening the forgot-PIN wipe flow
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get lockForgotPin;

  /// Button triggering a biometric unlock on the lock screen
  ///
  /// In en, this message translates to:
  /// **'Use biometrics'**
  String get lockUseBiometrics;

  /// Reason shown in the OS biometric dialog
  ///
  /// In en, this message translates to:
  /// **'Unlock BudgetWise'**
  String get lockBiometricReason;

  /// Accessibility label for the PIN entry dots
  ///
  /// In en, this message translates to:
  /// **'{entered} of {total} digits entered'**
  String lockPinDotsLabel(Object entered, Object total);

  /// Title of the PIN setup sheet
  ///
  /// In en, this message translates to:
  /// **'Set a PIN'**
  String get lockSetPinTitle;

  /// Subtitle of the PIN setup sheet
  ///
  /// In en, this message translates to:
  /// **'Choose a 6-digit PIN to protect the app'**
  String get lockSetPinSubtitle;

  /// Title of the PIN confirmation step
  ///
  /// In en, this message translates to:
  /// **'Confirm your PIN'**
  String get lockConfirmPinTitle;

  /// Subtitle of the PIN confirmation step
  ///
  /// In en, this message translates to:
  /// **'Enter the same PIN again'**
  String get lockConfirmPinSubtitle;

  /// Error when the PIN confirmation does not match
  ///
  /// In en, this message translates to:
  /// **'PINs don’t match — try again'**
  String get lockPinsMismatch;

  /// Title of the PIN verification sheet
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN'**
  String get lockVerifyPinTitle;

  /// Subtitle of the PIN verification sheet
  ///
  /// In en, this message translates to:
  /// **'Enter your current PIN to continue'**
  String get lockVerifyPinSubtitle;

  /// Row opening the change-PIN flow
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get lockChangePin;

  /// Title of the first forgot-PIN confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Forgot your PIN?'**
  String get lockForgotTitle;

  /// Body of the first forgot-PIN confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'The only way back in is to erase all BudgetWise data on this device and start over. Transactions, budgets, goals, backups stored on this device, and settings will be permanently deleted.'**
  String get lockForgotBody1;

  /// Destructive button continuing to the second wipe confirmation
  ///
  /// In en, this message translates to:
  /// **'Erase everything'**
  String get lockForgotContinue;

  /// Title of the second (final) forgot-PIN confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Erase all data?'**
  String get lockForgotTitle2;

  /// Body of the second forgot-PIN confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'This is the last warning — there is no undo. Erase everything and return to the setup wizard?'**
  String get lockForgotBody2;

  /// Final confirmation button triggering the data wipe
  ///
  /// In en, this message translates to:
  /// **'Yes, erase everything'**
  String get lockForgotConfirm;

  /// Progress label while the forgot-PIN wipe runs
  ///
  /// In en, this message translates to:
  /// **'Erasing…'**
  String get lockWiping;

  /// Title of the security settings screen
  ///
  /// In en, this message translates to:
  /// **'App lock & security'**
  String get settingsSecurityTitle;

  /// Subtitle of the security settings row
  ///
  /// In en, this message translates to:
  /// **'PIN, biometrics, and auto-lock'**
  String get settingsSecuritySubtitle;

  /// Label of the master app-lock switch
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get securityLockEnabled;

  /// Subtitle of the master app-lock switch
  ///
  /// In en, this message translates to:
  /// **'Require a PIN to open the app'**
  String get securityLockEnabledSubtitle;

  /// Section label for the auto-lock delay options
  ///
  /// In en, this message translates to:
  /// **'Lock automatically'**
  String get securityAutoLock;

  /// Auto-lock option: lock as soon as the app is backgrounded
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get securityAutoLockImmediate;

  /// Auto-lock delay option in minutes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String securityAutoLockMinutes(num count);

  /// Label of the biometric-unlock switch
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock'**
  String get securityBiometrics;

  /// Subtitle of the biometric-unlock switch
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint or face unlock instead of typing the PIN'**
  String get securityBiometricsSubtitle;

  /// Shown when the device has no enrolled biometrics
  ///
  /// In en, this message translates to:
  /// **'No biometrics set up on this device'**
  String get securityBiometricsUnavailable;

  /// Row opening the change-PIN flow
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get securityChangePin;

  /// Danger row opening the forgot-PIN wipe flow
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN'**
  String get securityForgotPin;

  /// Subtitle of the forgot-PIN row
  ///
  /// In en, this message translates to:
  /// **'Erase all app data and start over'**
  String get securityForgotPinSubtitle;

  /// Generic notification title used when the app lock is enabled
  ///
  /// In en, this message translates to:
  /// **'BudgetWise reminder'**
  String get notifLockedTitle;

  /// Generic notification body used when the app lock is enabled
  ///
  /// In en, this message translates to:
  /// **'Unlock to view the details'**
  String get notifLockedBody;

  /// Title of the SQLCipher at-rest encryption toggle in security settings
  ///
  /// In en, this message translates to:
  /// **'Database encryption'**
  String get securityDatabaseEncryption;

  /// Subtitle of the encryption toggle when encryption is enabled
  ///
  /// In en, this message translates to:
  /// **'On — the database file is encrypted'**
  String get securityDatabaseEncryptionOn;

  /// Subtitle of the encryption toggle when encryption is disabled
  ///
  /// In en, this message translates to:
  /// **'Off — the database file is stored as plain SQLite'**
  String get securityDatabaseEncryptionOff;

  /// Title of the confirmation dialog when enabling database encryption
  ///
  /// In en, this message translates to:
  /// **'Encrypt database?'**
  String get securityEncryptConfirmTitle;

  /// Body of the confirmation dialog when enabling database encryption
  ///
  /// In en, this message translates to:
  /// **'BudgetWise will encrypt the on-device database with SQLCipher. The encryption key is kept in your device\'s secure storage. This takes a few seconds — keep the app open.'**
  String get securityEncryptConfirmBody;

  /// Confirm button of the enable-encryption dialog
  ///
  /// In en, this message translates to:
  /// **'Encrypt'**
  String get securityEncryptConfirmButton;

  /// Title of the confirmation dialog when disabling database encryption
  ///
  /// In en, this message translates to:
  /// **'Remove encryption?'**
  String get securityDecryptConfirmTitle;

  /// Body of the confirmation dialog when disabling database encryption
  ///
  /// In en, this message translates to:
  /// **'The database will be converted back to plain SQLite. Anyone with access to the database file could read it.'**
  String get securityDecryptConfirmBody;

  /// Confirm button of the disable-encryption dialog
  ///
  /// In en, this message translates to:
  /// **'Remove encryption'**
  String get securityDecryptConfirmButton;

  /// Progress message shown while the database is being encrypted or decrypted
  ///
  /// In en, this message translates to:
  /// **'Updating database encryption…'**
  String get securityEncryptionWorking;

  /// Success message after the database was encrypted
  ///
  /// In en, this message translates to:
  /// **'Database encryption enabled'**
  String get securityEncryptionEnabled;

  /// Success message after database encryption was removed
  ///
  /// In en, this message translates to:
  /// **'Database encryption removed'**
  String get securityEncryptionDisabled;

  /// Encryption error: the database file can't be opened and no key is stored
  ///
  /// In en, this message translates to:
  /// **'The database file can\'t be opened and no encryption key is stored. Restore from a backup to recover.'**
  String get securityEncryptionErrorCannotOpen;

  /// Encryption error: the stored key doesn't open the database
  ///
  /// In en, this message translates to:
  /// **'The stored encryption key doesn\'t open the database. Restore from a backup to recover.'**
  String get securityEncryptionErrorKeyMismatch;

  /// Encryption error: the database export step failed
  ///
  /// In en, this message translates to:
  /// **'The database export failed, so encryption was not changed. The original database is untouched.'**
  String get securityEncryptionErrorExport;

  /// Encryption error: the migrated database failed its integrity check
  ///
  /// In en, this message translates to:
  /// **'The migrated database failed its integrity check, so encryption was not changed. The original database is untouched.'**
  String get securityEncryptionErrorVerification;

  /// Encryption error: swapping the database file failed
  ///
  /// In en, this message translates to:
  /// **'The database file swap failed. The original database was restored where possible — check your data before retrying.'**
  String get securityEncryptionErrorSwap;

  /// Generic encryption error when the toggle migration fails
  ///
  /// In en, this message translates to:
  /// **'Could not update database encryption. The original database is untouched.'**
  String get securityEncryptionErrorGeneric;

  /// Section header for the general settings rows
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsGeneralSection;

  /// Section header for the appearance settings row
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearanceSection;

  /// Section header for the data management settings rows
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get settingsDataSection;

  /// Section header for the about settings row
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAboutSection;

  /// Section header for the privacy and security settings rows
  ///
  /// In en, this message translates to:
  /// **'Privacy & security'**
  String get settingsPrivacySecuritySection;

  /// Section header for the destructive settings rows
  ///
  /// In en, this message translates to:
  /// **'Danger zone'**
  String get settingsDangerSection;

  /// Settings row title for the profile name
  ///
  /// In en, this message translates to:
  /// **'Profile name'**
  String get settingsProfileNameTitle;

  /// Subtitle of the profile name row when no name is set
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsProfileNameNotSet;

  /// Title of the profile name edit dialog
  ///
  /// In en, this message translates to:
  /// **'Profile name'**
  String get settingsProfileNameDialogTitle;

  /// Label of the profile name text field
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get settingsProfileNameFieldLabel;

  /// Settings row title for the app language
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageTitle;

  /// Title of the language picker dialog
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageDialogTitle;

  /// Language option that follows the device language
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get settingsLanguageSystem;

  /// Display name of the English locale
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLocaleNameEn;

  /// Settings row title for the number format
  ///
  /// In en, this message translates to:
  /// **'Number format'**
  String get settingsNumberFormatTitle;

  /// Title of the number format picker dialog
  ///
  /// In en, this message translates to:
  /// **'Number format'**
  String get settingsNumberFormatDialogTitle;

  /// Number format option that follows the app language
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get settingsNumberFormatFollow;

  /// Example of the US/UK number style
  ///
  /// In en, this message translates to:
  /// **'1,234.56'**
  String get settingsNumberFormatUs;

  /// Example of the continental-European number style
  ///
  /// In en, this message translates to:
  /// **'1.234,56'**
  String get settingsNumberFormatEuropean;

  /// Example of the space-grouped number style
  ///
  /// In en, this message translates to:
  /// **'1 234,56'**
  String get settingsNumberFormatSpace;

  /// Settings row title for the month start day
  ///
  /// In en, this message translates to:
  /// **'Month start day'**
  String get settingsMonthStartDayTitle;

  /// Title of the month start day picker dialog
  ///
  /// In en, this message translates to:
  /// **'Month start day'**
  String get settingsMonthStartDayDialogTitle;

  /// Month start day summary, e.g. Day 15
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String settingsMonthStartDayValue(int day);

  /// Settings row title for the default currency
  ///
  /// In en, this message translates to:
  /// **'Default currency'**
  String get settingsDefaultCurrencyTitle;

  /// Title of the default currency picker dialog
  ///
  /// In en, this message translates to:
  /// **'Default currency'**
  String get settingsDefaultCurrencyDialogTitle;

  /// Hint of the currency search field
  ///
  /// In en, this message translates to:
  /// **'Search currencies'**
  String get settingsDefaultCurrencySearch;

  /// Title of the appearance settings screen
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearanceTitle;

  /// Title of the theme mode selector
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeModeTitle;

  /// Theme mode following the system setting
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeModeSystem;

  /// Light theme mode option
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeModeLight;

  /// Dark theme mode option
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeModeDark;

  /// Title of the dynamic colors toggle
  ///
  /// In en, this message translates to:
  /// **'Dynamic colors'**
  String get settingsDynamicColorTitle;

  /// Subtitle of the dynamic colors toggle
  ///
  /// In en, this message translates to:
  /// **'Match your wallpaper colors (Android 12 and up)'**
  String get settingsDynamicColorSubtitle;

  /// Title of the theme seed color picker
  ///
  /// In en, this message translates to:
  /// **'App color'**
  String get settingsSeedColorTitle;

  /// Subtitle of the theme seed color picker
  ///
  /// In en, this message translates to:
  /// **'Choose the color used across the app'**
  String get settingsSeedColorSubtitle;

  /// Settings row title for privacy mode
  ///
  /// In en, this message translates to:
  /// **'Privacy mode'**
  String get settingsPrivacyModeTitle;

  /// Subtitle of the privacy mode settings row
  ///
  /// In en, this message translates to:
  /// **'Mask all money amounts in the app'**
  String get settingsPrivacyModeSubtitle;

  /// Settings switch title for the crash-reporting opt-in
  ///
  /// In en, this message translates to:
  /// **'Crash reports'**
  String get settingsCrashReportingTitle;

  /// Settings switch subtitle describing the crash-reporting opt-in
  ///
  /// In en, this message translates to:
  /// **'Record app crashes on this device to help fix bugs. Off by default.'**
  String get settingsCrashReportingSubtitle;

  /// Privacy note shown under the crash-reporting switch
  ///
  /// In en, this message translates to:
  /// **'Privacy: reports are stored only on this phone. Nothing is sent anywhere automatically — you choose what to share.'**
  String get settingsCrashReportingPrivacyNote;

  /// Settings row title opening the crash reports screen
  ///
  /// In en, this message translates to:
  /// **'View crash reports'**
  String get settingsCrashReportsRowTitle;

  /// Settings row subtitle for the crash reports screen
  ///
  /// In en, this message translates to:
  /// **'Review, share, or clear saved reports'**
  String get settingsCrashReportsRowSubtitle;

  /// Title of the crash reports screen
  ///
  /// In en, this message translates to:
  /// **'Crash reports'**
  String get crashReportsTitle;

  /// Empty-state title when no crash reports are saved
  ///
  /// In en, this message translates to:
  /// **'No crash reports'**
  String get crashReportsEmptyTitle;

  /// Empty-state body when no crash reports are saved
  ///
  /// In en, this message translates to:
  /// **'When crash reporting is on and the app crashes, a report is saved here.'**
  String get crashReportsEmptyBody;

  /// Button sharing the crash reports file
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get crashReportsShare;

  /// Button clearing all crash reports
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get crashReportsClear;

  /// Cancel button of the clear-crash-reports dialog
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get crashReportsCancel;

  /// Title of the clear-crash-reports confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Clear crash reports?'**
  String get crashReportsClearTitle;

  /// Body of the clear-crash-reports confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes all saved crash reports from this device.'**
  String get crashReportsClearBody;

  /// Confirmation shown after crash reports are cleared
  ///
  /// In en, this message translates to:
  /// **'Crash reports cleared'**
  String get crashReportsCleared;

  /// Label for the expandable stack-trace section of a crash report
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get crashReportsDetails;

  /// Crash report list title combining the error type and the first line of its message
  ///
  /// In en, this message translates to:
  /// **'{errorType}: {message}'**
  String crashReportSummary(String errorType, String message);

  /// Title of the about screen
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAboutTitle;

  /// Row title showing the app version
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsAboutVersion;

  /// Row title opening the licenses page
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get settingsAboutLicenses;

  /// Row title opening the privacy policy
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get settingsAboutPrivacyPolicy;

  /// Title of the privacy policy screen
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get settingsPrivacyPolicyTitle;

  /// First paragraph of the in-app privacy policy
  ///
  /// In en, this message translates to:
  /// **'BudgetWise is offline-first: your accounts, transactions, budgets, and settings are stored only on this device. There are no user accounts and nothing is uploaded anywhere.'**
  String get settingsPrivacyPolicyP1;

  /// Second paragraph of the in-app privacy policy
  ///
  /// In en, this message translates to:
  /// **'The app collects no analytics and includes no tracking SDKs. It never records how you use the app, and no usage data leaves your device.'**
  String get settingsPrivacyPolicyP2;

  /// Third paragraph of the in-app privacy policy
  ///
  /// In en, this message translates to:
  /// **'Backups and exports only happen when you start them, and the resulting files stay wherever you choose to save or share them. You can protect a manual backup with a password you choose; scheduled automatic backups are saved as plain files in a folder you pick on this device.'**
  String get settingsPrivacyPolicyP3;

  /// Fourth paragraph of the in-app privacy policy
  ///
  /// In en, this message translates to:
  /// **'Optional protections — the app lock PIN and the database encryption key — are kept in your device\'s secure storage and never leave it.'**
  String get settingsPrivacyPolicyP4;

  /// Fifth paragraph of the in-app privacy policy
  ///
  /// In en, this message translates to:
  /// **'Crash reporting is off by default. If you switch it on under Settings > Privacy & security, the app keeps a short journal of recent crashes on this device only. Nothing is sent anywhere automatically — you choose whether to share a report.'**
  String get settingsPrivacyPolicyP5;

  /// Sixth paragraph of the in-app privacy policy
  ///
  /// In en, this message translates to:
  /// **'The optional AI chat is off by default. If you enable it, you supply your own API endpoint and key, and only then do your questions leave this device — to the provider you configured. Everything else, including receipt scanning, categorization, and insights, runs on this device.'**
  String get settingsPrivacyPolicyP6;

  /// Title of the danger-zone erase row
  ///
  /// In en, this message translates to:
  /// **'Erase all data'**
  String get settingsEraseDataTitle;

  /// Subtitle of the danger-zone erase row
  ///
  /// In en, this message translates to:
  /// **'Delete every account, transaction, and setting'**
  String get settingsEraseDataSubtitle;

  /// Title of the first erase confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Erase all data?'**
  String get settingsEraseDialogTitle;

  /// Body of the first erase confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes all of your accounts, transactions, budgets, goals, debts, and settings from this device. This cannot be undone.'**
  String get settingsEraseDialogBody;

  /// Button continuing to the second erase confirmation
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get settingsEraseContinue;

  /// Title of the final erase confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Are you absolutely sure?'**
  String get settingsEraseDialogTitle2;

  /// Body of the final erase confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'There is no way to recover your data afterwards. If you want to keep a copy, back up first.'**
  String get settingsEraseDialogBody2;

  /// Final confirmation button triggering the data wipe
  ///
  /// In en, this message translates to:
  /// **'Erase everything'**
  String get settingsEraseConfirm;

  /// Progress label while the erase-all wipe runs
  ///
  /// In en, this message translates to:
  /// **'Erasing data…'**
  String get settingsEraseWorking;

  /// Default currency row subtitle, e.g. USD — US Dollar
  ///
  /// In en, this message translates to:
  /// **'{code} — {name}'**
  String settingsDefaultCurrencyValue(String code, String name);

  /// Subtitle of the settings row opening the about screen
  ///
  /// In en, this message translates to:
  /// **'Version, licenses, privacy policy'**
  String get settingsAboutSubtitle;

  /// No description provided for @keypadBackspace.
  ///
  /// In en, this message translates to:
  /// **'Backspace'**
  String get keypadBackspace;

  /// No description provided for @keypadClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get keypadClear;

  /// No description provided for @backupShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get backupShowPassword;

  /// No description provided for @backupHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get backupHidePassword;

  /// No description provided for @stepperDecrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease'**
  String get stepperDecrease;

  /// No description provided for @stepperIncrease.
  ///
  /// In en, this message translates to:
  /// **'Increase'**
  String get stepperIncrease;

  /// No description provided for @budgetRemoveAllocation.
  ///
  /// In en, this message translates to:
  /// **'Remove category'**
  String get budgetRemoveAllocation;

  /// Tooltip for one icon in the goal icon picker; index is 1-based
  ///
  /// In en, this message translates to:
  /// **'Icon {index}'**
  String goalIconOption(int index);

  /// Tooltip for one swatch in the goal color picker
  ///
  /// In en, this message translates to:
  /// **'Color {hex}'**
  String goalColorOption(String hex);

  /// Screen-reader summary of the spending-by-category donut chart
  ///
  /// In en, this message translates to:
  /// **'Spending by category chart. Total {total}.'**
  String reportsDonutSemantics(String total);

  /// Screen-reader summary of the income-vs-expenses bar chart
  ///
  /// In en, this message translates to:
  /// **'Income versus expenses chart. Total income {income}, total expenses {expense}.'**
  String reportsBarsSemantics(String income, String expense);

  /// Screen-reader summary of the daily-spend line chart
  ///
  /// In en, this message translates to:
  /// **'Daily spending chart. Total {total}.'**
  String reportsDailySpendSemantics(String total);

  /// Screen-reader summary of the cumulative-spend-vs-budget chart
  ///
  /// In en, this message translates to:
  /// **'Budget progress chart. Spent {spent} of {budget}.'**
  String reportsOverlaySemantics(String spent, String budget);

  /// Screen-reader summary of the net-worth trend line chart
  ///
  /// In en, this message translates to:
  /// **'Net worth trend chart. Latest {latest}.'**
  String reportsNetWorthSemantics(String latest);

  /// No description provided for @settingsColorBlindChartsTitle.
  ///
  /// In en, this message translates to:
  /// **'Color-blind-safe charts'**
  String get settingsColorBlindChartsTitle;

  /// No description provided for @settingsColorBlindChartsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use a palette readable with color vision deficiency'**
  String get settingsColorBlindChartsSubtitle;

  /// Label for one swatch in the appearance seed-color picker; index is 1-based
  ///
  /// In en, this message translates to:
  /// **'App color {index}'**
  String settingsSeedColorOption(int index);

  /// Label for one swatch in the account color picker
  ///
  /// In en, this message translates to:
  /// **'Color {hex}'**
  String accountsColorOption(String hex);

  /// Label for one icon in the account icon picker; index is 1-based
  ///
  /// In en, this message translates to:
  /// **'Icon {index}'**
  String accountsIconOption(int index);

  /// Label for the backspace key on the PIN pad
  ///
  /// In en, this message translates to:
  /// **'Delete last digit'**
  String get lockPinBackspace;

  /// Empty state title on the archived-accounts screen
  ///
  /// In en, this message translates to:
  /// **'No archived accounts'**
  String get accountsArchivedEmpty;

  /// Empty state body on the archived-accounts screen
  ///
  /// In en, this message translates to:
  /// **'Accounts you archive will appear here.'**
  String get accountsArchivedEmptyBody;

  /// Empty state body on the archived-budgets screen
  ///
  /// In en, this message translates to:
  /// **'Budgets you archive will appear here.'**
  String get budgetArchivedEmptyBody;

  /// Empty state body on the archived-goals screen
  ///
  /// In en, this message translates to:
  /// **'Goals you archive will appear here.'**
  String get goalArchivedEmptyBody;

  /// Settings row title for the haptics toggle
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get settingsHapticsTitle;

  /// Settings row subtitle for the haptics toggle
  ///
  /// In en, this message translates to:
  /// **'Subtle vibrations on taps, saves, and confirmations'**
  String get settingsHapticsSubtitle;

  /// Feature-discovery tip title on first visit to the budgets screen
  ///
  /// In en, this message translates to:
  /// **'Spend against a plan'**
  String get tipBudgetsTitle;

  /// Feature-discovery tip body on first visit to the budgets screen
  ///
  /// In en, this message translates to:
  /// **'Budgets track your spending against a plan — tap + to create one.'**
  String get tipBudgetsBody;

  /// Feature-discovery tip title on first visit to the reports screen
  ///
  /// In en, this message translates to:
  /// **'See where your money goes'**
  String get tipReportsTitle;

  /// Feature-discovery tip body on first visit to the reports screen
  ///
  /// In en, this message translates to:
  /// **'Reports turn your transactions into charts — try different periods to explore.'**
  String get tipReportsBody;

  /// Feature-discovery tip title on first visit to the bills screen
  ///
  /// In en, this message translates to:
  /// **'Never miss a bill'**
  String get tipBillsTitle;

  /// Feature-discovery tip body on first visit to the bills screen
  ///
  /// In en, this message translates to:
  /// **'Create a recurring rule and BudgetWise will remind you before each payment is due.'**
  String get tipBillsBody;

  /// Feature-discovery tip title shown the first time a budget threshold alert banner appears
  ///
  /// In en, this message translates to:
  /// **'Budget alerts are on'**
  String get tipThresholdTitle;

  /// Feature-discovery tip body shown the first time a budget threshold alert banner appears
  ///
  /// In en, this message translates to:
  /// **'You will be notified when spending crosses the thresholds you set on a budget.'**
  String get tipThresholdBody;

  /// Empty state title on the budget vs actual report when no rows exist
  ///
  /// In en, this message translates to:
  /// **'No data for this period'**
  String get budgetReportEmptyTitle;

  /// Button in the quick-add sheet that starts a receipt scan
  ///
  /// In en, this message translates to:
  /// **'Scan receipt'**
  String get receiptScan;

  /// Title of the camera/gallery choice dialog before a receipt scan
  ///
  /// In en, this message translates to:
  /// **'Get the receipt from'**
  String get receiptScanSourceTitle;

  /// Choice to photograph a receipt with the camera
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get receiptScanCamera;

  /// Choice to pick an existing receipt photo from the gallery
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get receiptScanGallery;

  /// Progress message shown while a receipt is being OCR-scanned
  ///
  /// In en, this message translates to:
  /// **'Scanning receipt…'**
  String get receiptScanScanning;

  /// Notice in the quick-add sheet after a successful scan; the user must still confirm by saving
  ///
  /// In en, this message translates to:
  /// **'Receipt scanned — review the details, then tap Save.'**
  String get receiptScanPrefilled;

  /// Error when OCR succeeds but recognizes no text on the receipt
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read any text from that image. Try a clearer photo, or enter the details manually.'**
  String get receiptScanNoText;

  /// Error when the OS denies camera or photo-library permission during a receipt scan
  ///
  /// In en, this message translates to:
  /// **'Camera or photo permission was denied. Allow it in your device Settings and try again, or enter the details manually.'**
  String get receiptScanPermissionDenied;

  /// Error when no camera is available or the image can't be read during a receipt scan
  ///
  /// In en, this message translates to:
  /// **'This device can\'t capture or read an image right now. You can still enter the details manually.'**
  String get receiptScanUnavailable;

  /// Error when OCR itself fails during a receipt scan
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while reading the receipt. You can still enter the details manually.'**
  String get receiptScanFailed;

  /// Settings section header for AI-powered features
  ///
  /// In en, this message translates to:
  /// **'AI features'**
  String get settingsAiSection;

  /// Settings row title for the receipt-scan feature flag
  ///
  /// In en, this message translates to:
  /// **'Receipt scanning'**
  String get settingsReceiptScanTitle;

  /// Settings row subtitle describing on-device receipt scanning
  ///
  /// In en, this message translates to:
  /// **'Prefill new transactions from receipt photos. All processing happens on your device — photos never leave your phone.'**
  String get settingsReceiptScanSubtitle;

  /// Settings row title for the auto-categorization feature flag
  ///
  /// In en, this message translates to:
  /// **'Auto-categorization'**
  String get settingsAutoCategorizeTitle;

  /// Settings row subtitle describing on-device auto-categorization
  ///
  /// In en, this message translates to:
  /// **'Suggest categories from merchant keywords and learn from your corrections. All learning happens on this phone — nothing is ever uploaded.'**
  String get settingsAutoCategorizeSubtitle;

  /// Badge shown next to an auto-suggested category in the quick-add sheet
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get aiSuggested;

  /// Settings row title for the smart-insights feature flag
  ///
  /// In en, this message translates to:
  /// **'Smart insights'**
  String get settingsInsightsV2Title;

  /// Settings row subtitle describing offline smart insights
  ///
  /// In en, this message translates to:
  /// **'Detect unusual spending and summarize each month with on-device statistics. Fully offline — nothing is ever uploaded.'**
  String get settingsInsightsV2Subtitle;

  /// Title of the AI insights card on the reports screen
  ///
  /// In en, this message translates to:
  /// **'Smart insights'**
  String get aiInsightsTitle;

  /// Caption under the smart-insights card title stating the analysis runs on-device
  ///
  /// In en, this message translates to:
  /// **'On-device analysis — your data never leaves this phone.'**
  String get aiInsightsOnDeviceNote;

  /// Section label above the list of spending anomalies
  ///
  /// In en, this message translates to:
  /// **'Unusual spending'**
  String get aiInsightsUnusualSpending;

  /// Line shown when no spending anomaly was detected this month
  ///
  /// In en, this message translates to:
  /// **'No unusual spending this month.'**
  String get aiInsightsNoAnomalies;

  /// Badge on an anomaly row whose baseline had zero variance, so sigma is undefined
  ///
  /// In en, this message translates to:
  /// **'above usual'**
  String get aiInsightsFlatBadge;

  /// Monthly summary sentence when spending is above the baseline average
  ///
  /// In en, this message translates to:
  /// **'You spent {total} in {month}, {pct}% more than your {months}-month average of {average}.'**
  String aiSummaryMore(
    String total,
    String month,
    int pct,
    int months,
    String average,
  );

  /// Monthly summary sentence when spending is below the baseline average
  ///
  /// In en, this message translates to:
  /// **'You spent {total} in {month}, {pct}% less than your {months}-month average of {average}.'**
  String aiSummaryLess(
    String total,
    String month,
    int pct,
    int months,
    String average,
  );

  /// Monthly summary sentence when spending is within the same-band of the baseline average
  ///
  /// In en, this message translates to:
  /// **'You spent {total} in {month}, about the same as your {months}-month average.'**
  String aiSummarySame(String total, String month, int months);

  /// Monthly summary sentence when the baseline average is zero and there is nothing to compare against
  ///
  /// In en, this message translates to:
  /// **'You spent {total} in {month}.'**
  String aiSummaryNoBaseline(String total, String month);

  /// Line shown when there are too few observed baseline months to form a baseline
  ///
  /// In en, this message translates to:
  /// **'Not enough spending history yet — insights will appear after {months} months of spending.'**
  String aiSummaryNoData(int months);

  /// Headline for the most notable spending anomaly, with its sigma distance
  ///
  /// In en, this message translates to:
  /// **'Biggest anomaly: {category} at {amount} ({sigma}σ above usual).'**
  String aiSummaryAnomaly(String category, String amount, String sigma);

  /// Headline for the most notable anomaly when its baseline had zero variance and sigma is undefined
  ///
  /// In en, this message translates to:
  /// **'Biggest anomaly: {category} at {amount} (usually {usual}).'**
  String aiSummaryAnomalyFlat(String category, String amount, String usual);

  /// Settings row title for the optional remote LLM chat
  ///
  /// In en, this message translates to:
  /// **'Chat assistant'**
  String get settingsRemoteChatTitle;

  /// Settings subtitle when remote chat is not enabled
  ///
  /// In en, this message translates to:
  /// **'Ask questions — answers stay on this device until you opt in to remote chat.'**
  String get settingsRemoteChatOffSubtitle;

  /// Settings subtitle when remote chat is enabled and configured
  ///
  /// In en, this message translates to:
  /// **'Remote chat is on — messages are sent to your endpoint.'**
  String get settingsRemoteChatOnSubtitle;

  /// Settings row title that opens the chat screen (only shown when remote chat is configured)
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get settingsOpenChatTitle;

  /// Title of the chat screen
  ///
  /// In en, this message translates to:
  /// **'Chat assistant'**
  String get chatTitle;

  /// Title of the remote chat opt-in sheet
  ///
  /// In en, this message translates to:
  /// **'Remote chat setup'**
  String get chatSetupTitle;

  /// Privacy warning shown before the user can opt in to remote chat
  ///
  /// In en, this message translates to:
  /// **'Remote chat sends your messages to a server you choose. Anything you type — including amounts, payees, and account names — leaves this device and is processed remotely. BudgetWise never sees your data; your endpoint provider\'s privacy policy applies. Only enable this if you trust the endpoint.'**
  String get chatSetupWarning;

  /// Explicit opt-in checkbox label for remote chat
  ///
  /// In en, this message translates to:
  /// **'I understand my messages will leave this device and be processed by my configured endpoint.'**
  String get chatSetupOptInLabel;

  /// Label for the remote chat endpoint URL field
  ///
  /// In en, this message translates to:
  /// **'Endpoint URL'**
  String get chatSetupEndpointLabel;

  /// Hint for the remote chat endpoint URL field
  ///
  /// In en, this message translates to:
  /// **'https://example.com/chat'**
  String get chatSetupEndpointHint;

  /// Error shown when the endpoint URL is not a valid HTTPS URL
  ///
  /// In en, this message translates to:
  /// **'Enter a valid https:// URL.'**
  String get chatSetupEndpointError;

  /// Label for the remote chat API key field
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get chatSetupApiKeyLabel;

  /// Hint for the remote chat API key field
  ///
  /// In en, this message translates to:
  /// **'Stored securely on this device'**
  String get chatSetupApiKeyHint;

  /// Button that tests the configured remote chat endpoint
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get chatSetupTest;

  /// Message shown when the test connection succeeds
  ///
  /// In en, this message translates to:
  /// **'Connected — the endpoint replied.'**
  String get chatSetupTestOk;

  /// Message shown when the test connection fails because the endpoint is unreachable
  ///
  /// In en, this message translates to:
  /// **'Connection failed: the endpoint could not be reached. Check your connection and the URL.'**
  String get chatSetupTestFailedNetwork;

  /// Message shown when the test connection fails because the endpoint answered with a non-200 status
  ///
  /// In en, this message translates to:
  /// **'Connection failed: the endpoint answered with an error (status {statusCode}).'**
  String chatSetupTestFailedServer(int statusCode);

  /// Message shown when the test connection fails because the endpoint reply was malformed
  ///
  /// In en, this message translates to:
  /// **'Connection failed: the endpoint\'s reply was not in the expected format.'**
  String get chatSetupTestFailedInvalid;

  /// Button that saves the remote chat configuration and enables it
  ///
  /// In en, this message translates to:
  /// **'Save and enable'**
  String get chatSetupSave;

  /// Button that disables remote chat and deletes the endpoint and API key
  ///
  /// In en, this message translates to:
  /// **'Disable remote chat'**
  String get chatSetupDisable;

  /// Persistent banner on the chat screen when remote chat is active
  ///
  /// In en, this message translates to:
  /// **'Remote mode — messages are sent to your endpoint and processed off-device.'**
  String get chatRemoteBanner;

  /// Persistent banner on the chat screen when the local FAQ assistant answers
  ///
  /// In en, this message translates to:
  /// **'Local mode — answers are generated on this device. Nothing is sent anywhere.'**
  String get chatLocalBanner;

  /// Hint for the chat message input field
  ///
  /// In en, this message translates to:
  /// **'Ask a question…'**
  String get chatInputHint;

  /// Accessibility label for the chat send button
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// Indicator shown while waiting for the remote endpoint's reply
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get chatThinking;

  /// Message shown in the chat when the remote call fails
  ///
  /// In en, this message translates to:
  /// **'The remote chat failed. Check your connection and endpoint, or keep chatting locally.'**
  String get chatRemoteError;

  /// Empty-state title of the chat screen
  ///
  /// In en, this message translates to:
  /// **'Ask me about BudgetWise'**
  String get chatEmptyTitle;

  /// Empty-state body of the chat screen
  ///
  /// In en, this message translates to:
  /// **'I can explain features like budgets, recurring bills, or backups.'**
  String get chatEmptyBody;

  /// Local assistant answer when no FAQ topic matches
  ///
  /// In en, this message translates to:
  /// **'I\'m not sure about that yet. Try asking about budgets, bills, backups, or adding a transaction.'**
  String get chatFaqUnknown;

  /// Local assistant answer about adding transactions
  ///
  /// In en, this message translates to:
  /// **'To add a transaction, tap the + button, pick expense, income, or transfer, enter the amount with the keypad, choose an account and a category, and save. You can also scan a receipt or type it in plain words from the same sheet.'**
  String get chatFaqAddTransaction;

  /// Local assistant answer about budgets
  ///
  /// In en, this message translates to:
  /// **'Budgets live on the Budgets tab. Create one with an amount, a period (monthly, weekly, or one-time), and optional per-category allocations. The progress bar tracks spending, and you can copy a budget into its next period from its detail screen.'**
  String get chatFaqBudgets;

  /// Local assistant answer about bills, recurring rules, and subscriptions
  ///
  /// In en, this message translates to:
  /// **'Recurring rules post your repeating transactions automatically or ask you to confirm first. Bills due soon appear on the Upcoming bills screen, and anything you flag as a subscription shows up under Subscriptions with its monthly and yearly cost.'**
  String get chatFaqBills;

  /// Local assistant answer about backup and restore
  ///
  /// In en, this message translates to:
  /// **'Backups live under Settings > Data > Back up & restore. A backup saves your whole database to a .bwbackup file, optionally encrypted with a password. Keep the file somewhere safe — restoring replaces everything currently in the app.'**
  String get chatFaqBackup;

  /// Local assistant answer about CSV import and export
  ///
  /// In en, this message translates to:
  /// **'You can import transactions from a CSV file under Settings > Data > Import, and export the current transaction list or an account statement as CSV from the Transactions screen. CSV amounts are stored in minor units with a currency column.'**
  String get chatFaqImport;

  /// Local assistant answer about privacy mode
  ///
  /// In en, this message translates to:
  /// **'Privacy mode hides every amount in the app behind •••. Toggle it from the eye icon on the dashboard. Exports and the local chat never reveal amounts while it is on — except CSV exports, which are raw data for re-importing.'**
  String get chatFaqPrivacy;

  /// Local assistant answer about the app lock
  ///
  /// In en, this message translates to:
  /// **'App lock protects BudgetWise with a PIN and optionally your biometrics. Set it up under Settings > Privacy & security. After a few wrong PIN attempts you can wipe the app data as a last resort.'**
  String get chatFaqLock;

  /// Local assistant answer about reports and analytics
  ///
  /// In en, this message translates to:
  /// **'The Reports tab shows where your money goes: a category donut, income-vs-expenses bars, daily spending, budget overlays, and net worth over time. Pick any period at the top, compare month-over-month, or open the calendar heatmap.'**
  String get chatFaqReports;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
