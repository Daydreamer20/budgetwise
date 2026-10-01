import 'dart:math' as math;

/// The fixed "today" of the demo world.
///
/// The seeder never calls `DateTime.now()`: every demo date derives from
/// this constant, so golden tests, screenshots, and repeated seeds always
/// see the same dataset.
final DateTime demoReferenceDate = DateTime(2026, 9, 30);

/// Seed for the demo-data random number generator.
///
/// A fresh `Random(demoRandomSeed)` is created on every `seed()` call, so
/// two seeds — in the same run or in different runs — draw the identical
/// sequence and produce identical datasets.
const int demoRandomSeed = 20260930;

/// First day of demo data (inclusive): six full months ending at
/// [demoReferenceDate].
final DateTime demoDataStartDate = DateTime(2026, 4);

/// Names of the four demo accounts, keyed by their role in the dataset.
class DemoAccounts {
  /// Physical cash.
  static const String cash = 'Cash';

  /// Main checking account (salary lands here).
  static const String checking = 'BDO Checking';

  /// Long-term savings.
  static const String savings = 'BDO Savings';

  /// Credit card (paid off monthly from checking).
  static const String creditCard = 'Credit Card';
}

/// One recurring expense template: how often it happens, where, and for
/// how much (amounts in minor units).
class DemoExpenseTemplate {
  /// Creates an expense template.
  const new({
    required this.categoryName,
    required this.payees,
    required this.minMinor,
    required this.maxMinor,
    required this.monthlyFrequency,
    required this.accountName,
    this.isIncome = false,
  });

  /// Name in the default category pack (e.g. `'Groceries'`).
  final String categoryName;

  /// Philippine-flavored merchants to pick from.
  final List<String> payees;

  /// Inclusive amount range, in minor units.
  final int minMinor;

  /// Inclusive amount range, in minor units.
  final int maxMinor;

  /// Expected occurrences per 30-day month (fractional values allowed).
  final double monthlyFrequency;

  /// Which demo account pays (a [DemoAccounts] name).
  final String accountName;

  /// Whether this template produces income (vs expense) transactions.
  final bool isIncome;
}

/// Day-to-day demo spending: realistic Philippine merchants and amounts.
///
/// Frequencies are expectations per 30 days; the seeder turns them into a
/// per-day probability drawn from the seeded RNG.
const List<DemoExpenseTemplate> demoExpenseTemplates = [
  DemoExpenseTemplate(
    categoryName: 'Groceries',
    payees: [
      'SM Supermarket',
      'Puregold',
      'Robinsons Supermarket',
      'Sari-sari store',
    ],
    minMinor: 150000,
    maxMinor: 850000,
    monthlyFrequency: 8,
    accountName: DemoAccounts.checking,
  ),
  DemoExpenseTemplate(
    categoryName: 'Restaurants',
    payees: ['Jollibee', "McDonald's", 'Mang Inasal', 'Chowking'],
    minMinor: 20000,
    maxMinor: 95000,
    monthlyFrequency: 6,
    accountName: DemoAccounts.cash,
  ),
  DemoExpenseTemplate(
    categoryName: 'Coffee',
    payees: ['Starbucks', 'Kape Tayo', 'Tim Hortons'],
    minMinor: 15000,
    maxMinor: 35000,
    monthlyFrequency: 8,
    accountName: DemoAccounts.cash,
  ),
  DemoExpenseTemplate(
    categoryName: 'Public Transit',
    payees: ['Jeepney fare', 'MRT-3', 'Bus fare'],
    minMinor: 3000,
    maxMinor: 13000,
    monthlyFrequency: 18,
    accountName: DemoAccounts.cash,
  ),
  DemoExpenseTemplate(
    categoryName: 'Taxi',
    payees: ['Grab', 'Angkas'],
    minMinor: 18000,
    maxMinor: 45000,
    monthlyFrequency: 4,
    accountName: DemoAccounts.cash,
  ),
  DemoExpenseTemplate(
    categoryName: 'Fuel',
    payees: ['Petron', 'Shell', 'Caltex'],
    minMinor: 150000,
    maxMinor: 300000,
    monthlyFrequency: 4,
    accountName: DemoAccounts.creditCard,
  ),
  DemoExpenseTemplate(
    categoryName: 'Pharmacy',
    payees: ['Watsons', 'Mercury Drug'],
    minMinor: 20000,
    maxMinor: 120000,
    monthlyFrequency: 2,
    accountName: DemoAccounts.cash,
  ),
  DemoExpenseTemplate(
    categoryName: 'Clothing',
    payees: ['Uniqlo', 'SM Department Store', 'H&M'],
    minMinor: 80000,
    maxMinor: 500000,
    monthlyFrequency: 2,
    accountName: DemoAccounts.creditCard,
  ),
  DemoExpenseTemplate(
    categoryName: 'Electronics',
    payees: ['Shopee', 'Lazada'],
    minMinor: 100000,
    maxMinor: 900000,
    monthlyFrequency: 1,
    accountName: DemoAccounts.creditCard,
  ),
  DemoExpenseTemplate(
    categoryName: 'Personal Care',
    payees: ['Watsons', 'Barbershop'],
    minMinor: 30000,
    maxMinor: 90000,
    monthlyFrequency: 2,
    accountName: DemoAccounts.cash,
  ),
  DemoExpenseTemplate(
    categoryName: 'Games',
    payees: ['Steam', 'Cinema'],
    minMinor: 50000,
    maxMinor: 160000,
    monthlyFrequency: 1,
    accountName: DemoAccounts.creditCard,
  ),
  DemoExpenseTemplate(
    categoryName: 'Education',
    payees: ['National Book Store'],
    minMinor: 50000,
    maxMinor: 200000,
    monthlyFrequency: 0.6,
    accountName: DemoAccounts.checking,
  ),
  DemoExpenseTemplate(
    categoryName: 'Gifts & Donations',
    payees: ['Gift for family'],
    minMinor: 50000,
    maxMinor: 300000,
    monthlyFrequency: 0.8,
    accountName: DemoAccounts.cash,
  ),
  DemoExpenseTemplate(
    categoryName: 'Freelance',
    payees: ['Upwork client'],
    minMinor: 800000,
    maxMinor: 2000000,
    monthlyFrequency: 1,
    accountName: DemoAccounts.checking,
    isIncome: true,
  ),
];

/// A monthly bill seeded both as a Phase 4 recurring rule and as past
/// posted occurrences linked to that rule.
class DemoBill {
  /// Creates a bill definition.
  const new({
    required this.name,
    required this.amountMinor,
    required this.amountJitterMinor,
    required this.dayOfMonth,
    required this.accountName,
    required this.categoryName,
    required this.payee,
    required this.autoPost,
    this.isSubscription = false,
  });

  /// Display name of the recurring rule.
  final String name;

  /// Base amount per occurrence, in minor units.
  final int amountMinor;

  /// Past occurrences vary by ± this much (drawn from the seeded RNG).
  final int amountJitterMinor;

  /// Day of month each occurrence falls on.
  final int dayOfMonth;

  /// Which demo account pays (a [DemoAccounts] name).
  final String accountName;

  /// Category name in the default pack.
  final String categoryName;

  /// Payee text on the posted transactions.
  final String payee;

  /// Whether occurrences post silently (vs ask-first).
  final bool autoPost;

  /// Whether the rule is flagged as a subscription.
  final bool isSubscription;
}

/// Monthly demo bills (April–September 2026 occurrences are seeded).
const List<DemoBill> demoBills = [
  DemoBill(
    name: 'Meralco',
    amountMinor: 480000,
    amountJitterMinor: 150000,
    dayOfMonth: 10,
    accountName: DemoAccounts.checking,
    categoryName: 'Utilities',
    payee: 'Meralco',
    autoPost: false,
  ),
  DemoBill(
    name: 'PLDT',
    amountMinor: 179900,
    amountJitterMinor: 0,
    dayOfMonth: 5,
    accountName: DemoAccounts.checking,
    categoryName: 'Utilities',
    payee: 'PLDT',
    autoPost: true,
  ),
  DemoBill(
    name: 'Netflix',
    amountMinor: 54900,
    amountJitterMinor: 0,
    dayOfMonth: 15,
    accountName: DemoAccounts.creditCard,
    categoryName: 'Streaming',
    payee: 'Netflix',
    autoPost: true,
    isSubscription: true,
  ),
  DemoBill(
    name: 'Spotify',
    amountMinor: 14900,
    amountJitterMinor: 0,
    dayOfMonth: 20,
    accountName: DemoAccounts.creditCard,
    categoryName: 'Streaming',
    payee: 'Spotify',
    autoPost: true,
    isSubscription: true,
  ),
  DemoBill(
    name: 'Gym membership',
    amountMinor: 250000,
    amountJitterMinor: 0,
    dayOfMonth: 1,
    accountName: DemoAccounts.checking,
    categoryName: 'Fitness',
    payee: 'Fitness First',
    autoPost: true,
  ),
];

/// One per-category allocation inside a demo budget.
class DemoBudgetAllocation {
  /// Creates a budget allocation.
  const new({required this.categoryName, required this.allocatedMinor});

  /// Category name in the default pack.
  final String categoryName;

  /// Allocation in minor units.
  final int allocatedMinor;
}

/// A demo budget (Phase 2 model), anchored on September 2026.
class DemoBudget {
  /// Creates a budget definition.
  const new({
    required this.name,
    required this.amountMinor,
    required this.allocations,
    required this.rolloverEnabled,
    required this.alertThresholds,
  });

  /// Display name.
  final String name;

  /// Budget amount in minor units (equals the allocations sum for groups).
  final int amountMinor;

  /// Empty for the overall budget.
  final List<DemoBudgetAllocation> allocations;

  /// Whether leftover/overspend rolls into the next period.
  final bool rolloverEnabled;

  /// Alert thresholds as decimal strings (e.g. `'0.8'`).
  final List<String> alertThresholds;
}

/// Demo budgets.
const List<DemoBudget> demoBudgets = [
  DemoBudget(
    name: 'Food',
    amountMinor: 1800000,
    allocations: [
      DemoBudgetAllocation(categoryName: 'Groceries', allocatedMinor: 1200000),
      DemoBudgetAllocation(categoryName: 'Restaurants', allocatedMinor: 400000),
      DemoBudgetAllocation(categoryName: 'Coffee', allocatedMinor: 200000),
    ],
    rolloverEnabled: true,
    alertThresholds: ['0.5', '0.8', '1.0'],
  ),
  DemoBudget(
    name: 'Transport',
    amountMinor: 1350000,
    allocations: [
      DemoBudgetAllocation(categoryName: 'Fuel', allocatedMinor: 900000),
      DemoBudgetAllocation(
        categoryName: 'Public Transit',
        allocatedMinor: 250000,
      ),
      DemoBudgetAllocation(categoryName: 'Taxi', allocatedMinor: 200000),
    ],
    rolloverEnabled: false,
    alertThresholds: ['0.8', '1.0'],
  ),
  DemoBudget(
    name: 'Monthly spending',
    amountMinor: 4500000,
    allocations: [],
    rolloverEnabled: false,
    alertThresholds: ['0.8', '1.0'],
  ),
];

/// Picks an inclusive amount in `[minMinor, maxMinor]` from [rng].
int demoAmountInRange(math.Random rng, int minMinor, int maxMinor) {
  return minMinor + rng.nextInt(maxMinor - minMinor + 1);
}
