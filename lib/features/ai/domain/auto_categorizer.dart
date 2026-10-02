import 'package:budgetwise/core/database/tables/categories.dart';

/// How many times the user must explicitly choose the same category for the
/// same normalized payee before the frequency model surfaces a suggestion in
/// the quick-add sheet (N2: the suggestion appears after 3 corrections).
const int autoCategorizationCorrectionThreshold = 3;

/// Saturation cap for per (keyword, category) correction counts: counts never
/// exceed this, so a changed preference can overtake a stale one in at most
/// [autoCategorizationCorrectionCap] corrections and the table stays bounded.
const int autoCategorizationCorrectionCap = 100;

/// A keyword rule (PLAN.md D5): when the normalized payee/note contains
/// [keyword], suggest the category named [categoryName] for transactions of
/// [kind]. Rules are evaluated in list order — earlier rules win on overlap.
class KeywordRule {
  /// Creates a keyword rule.
  const new({
    required this.keyword,
    required this.categoryName,
    required this.kind,
  });

  /// Normalized (lowercase, alphanumeric-only) substring to match.
  final String keyword;

  /// Exact category seed name from the default pack
  /// (`defaultCategoryPack`); resolved against the live categories at
  /// suggestion time, so renamed/deleted categories simply never match.
  final String categoryName;

  /// Which transaction kind this rule applies to.
  final CategoryKind kind;
}

/// Priority-ordered keyword rules (D5), PH-relevant merchants included.
///
/// More specific keywords come before the general ones they contain
/// (`grabfood` before `grab`), and income rules only fire for income
/// transactions. Custom (non-seed) categories are never suggested by rules
/// — the frequency model covers those.
const List<KeywordRule> keywordCategoryRules = <KeywordRule>[
  // Coffee.
  KeywordRule(
    keyword: 'starbucks',
    categoryName: 'Coffee',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'coffeebean',
    categoryName: 'Coffee',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'cbtl',
    categoryName: 'Coffee',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'timhortons',
    categoryName: 'Coffee',
    kind: CategoryKind.expense,
  ),
  // Restaurants (grabfood before grab: food delivery is dining, not a ride).
  KeywordRule(
    keyword: 'grabfood',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'foodpanda',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'jollibee',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'mcdonald',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'kfc',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'chowking',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'manginasal',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'greenwich',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'pizzahut',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'yellowcab',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'shakeys',
    categoryName: 'Restaurants',
    kind: CategoryKind.expense,
  ),
  // Groceries.
  KeywordRule(
    keyword: 'puregold',
    categoryName: 'Groceries',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'shopwise',
    categoryName: 'Groceries',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'smsupermarket',
    categoryName: 'Groceries',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'landers',
    categoryName: 'Groceries',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: '7eleven',
    categoryName: 'Groceries',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'alfamart',
    categoryName: 'Groceries',
    kind: CategoryKind.expense,
  ),
  // Fuel.
  KeywordRule(
    keyword: 'petron',
    categoryName: 'Fuel',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'caltex',
    categoryName: 'Fuel',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'seaoil',
    categoryName: 'Fuel',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'shell',
    categoryName: 'Fuel',
    kind: CategoryKind.expense,
  ),
  // Public transit.
  KeywordRule(
    keyword: 'beep',
    categoryName: 'Public Transit',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'easytrip',
    categoryName: 'Public Transit',
    kind: CategoryKind.expense,
  ),
  // Ride-hailing.
  KeywordRule(
    keyword: 'grab',
    categoryName: 'Taxi',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'angkas',
    categoryName: 'Taxi',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'joyride',
    categoryName: 'Taxi',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'indrive',
    categoryName: 'Taxi',
    kind: CategoryKind.expense,
  ),
  // Parking.
  KeywordRule(
    keyword: 'parking',
    categoryName: 'Parking',
    kind: CategoryKind.expense,
  ),
  // Utilities.
  KeywordRule(
    keyword: 'meralco',
    categoryName: 'Utilities',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'manilawater',
    categoryName: 'Utilities',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'maynilad',
    categoryName: 'Utilities',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'primewater',
    categoryName: 'Utilities',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'pldt',
    categoryName: 'Utilities',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'converge',
    categoryName: 'Utilities',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'globe',
    categoryName: 'Utilities',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'smart',
    categoryName: 'Utilities',
    kind: CategoryKind.expense,
  ),
  // Pharmacy.
  KeywordRule(
    keyword: 'mercury',
    categoryName: 'Pharmacy',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'watsons',
    categoryName: 'Pharmacy',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'generika',
    categoryName: 'Pharmacy',
    kind: CategoryKind.expense,
  ),
  // Health.
  KeywordRule(
    keyword: 'clinic',
    categoryName: 'Doctor',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'hospital',
    categoryName: 'Doctor',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'anytimefitness',
    categoryName: 'Fitness',
    kind: CategoryKind.expense,
  ),
  // Entertainment.
  KeywordRule(
    keyword: 'netflix',
    categoryName: 'Streaming',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'spotify',
    categoryName: 'Streaming',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'disney',
    categoryName: 'Streaming',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'steam',
    categoryName: 'Games',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'playstation',
    categoryName: 'Games',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'smtickets',
    categoryName: 'Events',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'ticketnet',
    categoryName: 'Events',
    kind: CategoryKind.expense,
  ),
  // Travel.
  KeywordRule(
    keyword: 'cebupacific',
    categoryName: 'Flights',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'airasia',
    categoryName: 'Flights',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'agoda',
    categoryName: 'Hotels',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'airbnb',
    categoryName: 'Hotels',
    kind: CategoryKind.expense,
  ),
  // Shopping.
  KeywordRule(
    keyword: 'powermac',
    categoryName: 'Electronics',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'digitalwalker',
    categoryName: 'Electronics',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'thinkingtools',
    categoryName: 'Electronics',
    kind: CategoryKind.expense,
  ),
  // Education.
  KeywordRule(
    keyword: 'coursera',
    categoryName: 'Education',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'udemy',
    categoryName: 'Education',
    kind: CategoryKind.expense,
  ),
  // Pets.
  KeywordRule(
    keyword: 'petexpress',
    categoryName: 'Pets',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'bowwow',
    categoryName: 'Pets',
    kind: CategoryKind.expense,
  ),
  // Insurance.
  KeywordRule(
    keyword: 'sunlife',
    categoryName: 'Insurance',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'prulife',
    categoryName: 'Insurance',
    kind: CategoryKind.expense,
  ),
  KeywordRule(
    keyword: 'manulife',
    categoryName: 'Insurance',
    kind: CategoryKind.expense,
  ),
  // Income.
  KeywordRule(
    keyword: 'salary',
    categoryName: 'Salary',
    kind: CategoryKind.income,
  ),
  KeywordRule(
    keyword: 'payroll',
    categoryName: 'Salary',
    kind: CategoryKind.income,
  ),
  KeywordRule(
    keyword: 'upwork',
    categoryName: 'Freelance',
    kind: CategoryKind.income,
  ),
  KeywordRule(
    keyword: 'fiverr',
    categoryName: 'Freelance',
    kind: CategoryKind.income,
  ),
  KeywordRule(
    keyword: 'freelance',
    categoryName: 'Freelance',
    kind: CategoryKind.income,
  ),
  KeywordRule(
    keyword: 'dividend',
    categoryName: 'Investments',
    kind: CategoryKind.income,
  ),
  KeywordRule(
    keyword: 'refund',
    categoryName: 'Refunds',
    kind: CategoryKind.income,
  ),
];

/// Normalizes free text into a categorization key: lowercased with
/// everything that is not a–z or 0–9 removed, so "7-Eleven, SM Megamall"
/// and "7eleven sm megamall" produce the same key.
String normalizeCategorizationKey(String text) {
  final buffer = StringBuffer();
  for (final unit in text.toLowerCase().codeUnits) {
    final isLetter = unit >= 0x61 && unit <= 0x7a;
    final isDigit = unit >= 0x30 && unit <= 0x39;
    if (isLetter || isDigit) buffer.writeCharCode(unit);
  }
  return buffer.toString();
}

/// The lookup key for a transaction: the normalized payee, falling back to
/// the normalized note when the payee is blank. Empty when both are blank.
String transactionCategorizationKey({String? payee, String? note}) {
  final fromPayee = normalizeCategorizationKey(payee ?? '');
  if (fromPayee.isNotEmpty) return fromPayee;
  return normalizeCategorizationKey(note ?? '');
}

/// Suggests a category *seed name* from the keyword rules (D5): the first
/// rule whose keyword is contained in the normalized payee/note and whose
/// kind matches [kind]. Null when nothing matches or the text is blank.
String? suggestKeywordCategoryName(
  String payeeOrNote, {
  required CategoryKind kind,
}) {
  final key = normalizeCategorizationKey(payeeOrNote);
  if (key.isEmpty) return null;
  for (final rule in keywordCategoryRules) {
    if (rule.kind != kind) continue;
    if (key.contains(rule.keyword)) return rule.categoryName;
  }
  return null;
}

/// Suggests a category id from the local frequency model: the category with
/// the highest correction count in [counts] (categoryId → corrections), but
/// only once that count reaches [threshold] (default
/// [autoCategorizationCorrectionThreshold]). Ties break toward the
/// lexicographically smallest category id so the result is deterministic.
/// Null when the model knows nothing — or not enough — about the keyword.
String? suggestLearnedCategoryId(
  Map<String, int> counts, {
  int threshold = autoCategorizationCorrectionThreshold,
}) {
  String? bestId;
  var bestCount = 0;
  for (final entry in counts.entries) {
    final count = entry.value;
    if (count < threshold) continue;
    if (count > bestCount ||
        (count == bestCount &&
            (bestId == null || entry.key.compareTo(bestId) < 0))) {
      bestId = entry.key;
      bestCount = count;
    }
  }
  return bestId;
}
