/// Local FAQ/rules assistant for the chat screen (PLAN.md Phase 8,
/// Task 5).
///
/// This is the graceful-degradation path: when remote chat is disabled
/// or not configured, the chat screen answers from these fully-offline
/// rules instead of making any network call. Pure functions — the
/// presentation layer resolves the returned ARB key names to localized
/// text, so this file holds no user-facing strings.
///
/// Each rule is an (ordered keyword list → ARB answer key) pair; the
/// first rule whose keywords all… (any keyword) appears in the
/// lowercased message wins. Keyword order is priority order, so keep
/// specific topics before general ones.
library;

/// ARB key names for the local FAQ answers (resolved by the chat
/// screen; kept as constants so a typo fails fast in tests).
class LocalFaqAnswers {
  new _();

  /// How to add a transaction.
  static const String addTransaction = 'chatFaqAddTransaction';

  /// How budgets work.
  static const String budgets = 'chatFaqBudgets';

  /// Recurring rules, bills, and subscriptions.
  static const String bills = 'chatFaqBills';

  /// Backup and restore.
  static const String backup = 'chatFaqBackup';

  /// CSV import and export.
  static const String importExport = 'chatFaqImport';

  /// Privacy mode (amount masking).
  static const String privacy = 'chatFaqPrivacy';

  /// App lock (PIN / biometrics).
  static const String lock = 'chatFaqLock';

  /// Reports, charts, and insights.
  static const String reports = 'chatFaqReports';

  /// Fallback when no rule matches.
  static const String unknown = 'chatFaqUnknown';
}

/// One FAQ rule: any of [keywords] in the message selects [answerKey].
class _FaqRule {
  const new(this.keywords, this.answerKey);

  final List<String> keywords;
  final String answerKey;
}

const List<_FaqRule> _faqRules = [
  _FaqRule(['backup', 'restore', 'back up'], LocalFaqAnswers.backup),
  _FaqRule([
    'import',
    'csv',
    'export',
    'spreadsheet',
  ], LocalFaqAnswers.importExport),
  _FaqRule(['budget'], LocalFaqAnswers.budgets),
  _FaqRule([
    'bill',
    'recurr',
    'subscription',
    'reminder',
  ], LocalFaqAnswers.bills),
  _FaqRule(['privacy', 'hide amount', 'mask', '•••'], LocalFaqAnswers.privacy),
  _FaqRule([
    'lock',
    'pin',
    'biometric',
    'fingerprint',
    'face id',
  ], LocalFaqAnswers.lock),
  _FaqRule([
    'report',
    'chart',
    'analytic',
    'insight',
    'graph',
    'spending',
  ], LocalFaqAnswers.reports),
  _FaqRule([
    'add',
    'record',
    'log',
    'expense',
    'income',
    'transaction',
    'transfer',
    'spend',
  ], LocalFaqAnswers.addTransaction),
];

/// Returns the ARB answer key for [message], or [LocalFaqAnswers.unknown]
/// when no rule matches.
///
/// Matching is case-insensitive substring search on the lowercased
/// message; the first rule (priority order) with any keyword present
/// wins. Blank messages return the unknown key.
String answerLocalFaq(String message) {
  final text = message.toLowerCase().trim();
  if (text.isEmpty) return LocalFaqAnswers.unknown;
  for (final rule in _faqRules) {
    for (final keyword in rule.keywords) {
      if (text.contains(keyword)) return rule.answerKey;
    }
  }
  return LocalFaqAnswers.unknown;
}
