import 'package:meta/meta.dart';

/// Localized text for the notifications the scheduler fires.
///
/// The scheduler is data-layer code without a `BuildContext`, so it
/// renders titles and bodies through this bundle — the same pattern Task 3
/// used for `NotificationChannelTexts`. The app ships one ARB locale
/// (English), so every schedule currently renders through
/// [EnglishNotificationStrings]; when a second locale lands, add an
/// `AppLocalizations`-backed subclass the way the notifications settings
/// screen builds localized channel texts. The matching ARB keys
/// (`notifBillReminder*`, `notifBudgetAlert*`, `notifDigest*`,
/// `notifRecurringPosted*`, `notifAskFirst*`, `notifAutoBackup*`) are the
/// source of truth for the English wording below.
@immutable
abstract class NotificationStrings {
  /// Creates the bundle.
  const new();

  /// The whole-percent display for [basisPoints] (10000 = 100%).
  ///
  /// Rounds half-up on integers only (no doubles): 6850 → `'69%'`.
  /// Mirrors the budgets presentation helper of the same name; kept here
  /// so the data layer never imports presentation code.
  @protected
  String formatPercent(int basisPoints) {
    final whole = (basisPoints + 50) ~/ 100;
    return '$whole%';
  }

  /// Title of a bill-due reminder; [ruleName] is null for unnamed rules.
  String billReminderTitle(String? ruleName);

  /// Body of a bill-due reminder: the amount and how far out the due date
  /// is (0 = today, 1 = tomorrow).
  String billReminderBody({required String amount, required int daysUntilDue});

  /// Title of a budget threshold alert.
  String budgetAlertTitle();

  /// Body of a budget threshold alert: which budget crossed which
  /// threshold.
  String budgetAlertBody({
    required String? budgetName,
    required int thresholdBps,
  });

  /// Title of the spending digest.
  String digestTitle({required bool weekly});

  /// "Yesterday you spent …" part of the digest body.
  String digestSpendPart(String spend);

  /// Digest spend part when nothing was spent yesterday.
  String digestNoSpendPart();

  /// "…; {budget}: {amount} remaining" clause of the digest body.
  String digestBudgetRemaining({
    required String? budgetName,
    required String amount,
  });

  /// "…; {budget}: {amount} over budget" clause of the digest body.
  String digestBudgetOver({
    required String? budgetName,
    required String amount,
  });

  /// Fallback display name for unnamed budgets and rules.
  String unnamedBudget();

  /// Title of the "recurring transactions posted" batch notice.
  String recurringPostedTitle();

  /// Body of the batch notice: how many transactions were posted.
  String recurringPostedBody(int count);

  /// Title of the ask-first "needs confirmation" summary.
  String askFirstSummaryTitle();

  /// Body of the ask-first summary: how many occurrences await
  /// confirmation.
  String askFirstSummaryBody(int count);

  /// Title of a savings-goal milestone alert.
  String goalMilestoneTitle();

  /// Body of a savings-goal milestone alert: which goal reached which
  /// milestone.
  String goalMilestoneBody({
    required String goalName,
    required int milestoneBps,
  });

  /// Title of the weekly automatic-backup reminder.
  String autoBackupTriggerTitle();

  /// Body of the weekly automatic-backup reminder.
  String autoBackupTriggerBody();

  /// Generic notification title used when the app lock is enabled.
  ///
  /// Mirrors the `notifLockedTitle` ARB key.
  String lockedTitle();

  /// Generic notification body used when the app lock is enabled.
  ///
  /// Mirrors the `notifLockedBody` ARB key.
  String lockedBody();
}

/// English [NotificationStrings], mirroring the `notif*` ARB keys.
@immutable
class EnglishNotificationStrings extends NotificationStrings {
  /// Creates the English strings bundle.
  const new();

  @override
  String billReminderTitle(String? ruleName) => ruleName ?? 'Bill reminder';

  @override
  String billReminderBody({
    required String amount,
    required int daysUntilDue,
  }) => switch (daysUntilDue) {
    0 => '$amount due today',
    1 => '$amount due tomorrow',
    _ => '$amount due in $daysUntilDue days',
  };

  @override
  String budgetAlertTitle() => 'Budget alert';

  @override
  String budgetAlertBody({
    required String? budgetName,
    required int thresholdBps,
  }) =>
      "Budget '${budgetName ?? unnamedBudget()}' reached "
      '${formatPercent(thresholdBps)}';

  @override
  String digestTitle({required bool weekly}) =>
      weekly ? 'Weekly digest' : 'Daily digest';

  @override
  String digestSpendPart(String spend) => 'Yesterday you spent $spend';

  @override
  String digestNoSpendPart() => 'No spending yesterday';

  @override
  String digestBudgetRemaining({
    required String? budgetName,
    required String amount,
  }) => '${budgetName ?? unnamedBudget()}: $amount remaining';

  @override
  String digestBudgetOver({
    required String? budgetName,
    required String amount,
  }) => '${budgetName ?? unnamedBudget()}: $amount over budget';

  @override
  String unnamedBudget() => 'Untitled budget';

  @override
  String recurringPostedTitle() => 'Recurring transactions posted';

  @override
  String recurringPostedBody(int count) => switch (count) {
    1 => '1 recurring transaction was posted',
    _ => '$count recurring transactions were posted',
  };

  @override
  String askFirstSummaryTitle() => 'Confirm recurring transactions';

  @override
  String askFirstSummaryBody(int count) => switch (count) {
    1 => '1 transaction needs your confirmation',
    _ => '$count transactions need your confirmation',
  };

  @override
  String goalMilestoneTitle() => 'Savings goal milestone';

  @override
  String goalMilestoneBody({
    required String goalName,
    required int milestoneBps,
  }) => "Goal '$goalName' reached ${formatPercent(milestoneBps)}";

  @override
  String autoBackupTriggerTitle() => 'Time for your weekly backup';

  @override
  String autoBackupTriggerBody() => 'Open BudgetWise to back up your data';

  @override
  String lockedTitle() => 'BudgetWise reminder';

  @override
  String lockedBody() => 'Unlock to view the details';
}

/// [NotificationStrings] that hides all user content.
///
/// Used when the app lock is enabled: every title becomes the generic
/// "BudgetWise reminder" and every body the generic "Unlock to view the
/// details" — no amounts, names, counts, or dates. Payloads are untouched
/// (the OS never displays them), so tap → unlock → deep-link still lands
/// on the right screen. The automatic-backup reminder is already generic
/// and passes through unchanged.
@immutable
class MaskedNotificationStrings extends EnglishNotificationStrings {
  /// Creates the masked strings bundle.
  const new();

  @override
  String billReminderTitle(String? ruleName) => lockedTitle();

  @override
  String billReminderBody({
    required String amount,
    required int daysUntilDue,
  }) => lockedBody();

  @override
  String budgetAlertTitle() => lockedTitle();

  @override
  String budgetAlertBody({
    required String? budgetName,
    required int thresholdBps,
  }) => lockedBody();

  @override
  String digestTitle({required bool weekly}) => lockedTitle();

  @override
  String digestSpendPart(String spend) => lockedBody();

  @override
  String digestNoSpendPart() => lockedBody();

  @override
  String digestBudgetRemaining({
    required String? budgetName,
    required String amount,
  }) => lockedBody();

  @override
  String digestBudgetOver({
    required String? budgetName,
    required String amount,
  }) => lockedBody();

  @override
  String recurringPostedTitle() => lockedTitle();

  @override
  String recurringPostedBody(int count) => lockedBody();

  @override
  String askFirstSummaryTitle() => lockedTitle();

  @override
  String askFirstSummaryBody(int count) => lockedBody();

  @override
  String goalMilestoneTitle() => lockedTitle();

  @override
  String goalMilestoneBody({
    required String goalName,
    required int milestoneBps,
  }) => lockedBody();
}
