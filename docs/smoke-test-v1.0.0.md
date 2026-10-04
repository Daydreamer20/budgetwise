# BudgetWise v1.0.0 — physical-device smoke test

Manual acceptance script for the §10 acceptance criteria ("release build passes
a scripted 20-step smoke test on physical low-end Android + an iPhone").
Run on the release build (AAB/APK or iOS archive from the CI `release-android`
job / local archive), on a real device — not an emulator. Do the steps in
order; each step lists the expected result. Any failure blocks the release.

## Device setup

- Install the release build on the device (side-load the signed AAB/APK, or
  install the iOS archive via TestFlight).
- Grant no permissions beyond what the app asks for during the test.
- Note the device model, OS version, and build number at the top of your
  test log.

## Steps

1. **Install and cold start.** Install the release build, then launch it from
   a fully killed state.
   *Expected:* the first-launch setup wizard appears within ~3 seconds; no
   crash, no blank white flash, no sample/test data anywhere.

2. **Setup wizard — currency and month-start day.** Complete the wizard: pick
   a currency from the searchable list, set the month-start day to the 15th,
   create the first account (e.g. "Cash", cash, ₱1,000 opening balance), and
   choose the standard category pack.
   *Expected:* the dashboard opens showing the month anchored on the 15th;
   net worth shows the opening balance; "Cash" is the only account.

3. **Add an expense (quick-add).** Tap the center ＋ button, enter ₱250 with
   the keypad, pick an expense category (e.g. Food), add a note, save.
   *Expected:* the transaction appears in the list and dashboard recent
   transactions; the month expense total increases by ₱250; Cash balance drops
   to ₱750.

4. **Edit the transaction.** Open the transaction detail, edit the amount to
   ₱300, save.
   *Expected:* list row, month totals, dashboard summary, and Cash balance
   (₱700) all re-derive immediately — no stale numbers.

5. **Delete with undo.** Delete the transaction, then tap Undo on the SnackBar.
   *Expected:* the row disappears and totals return to opening state; after
   Undo, the row, totals, and ₱700 balance are all restored.

6. **Cross-currency transfer with fee.** Add a second account in USD; create a
   transfer ₱1,000 → USD with an exchange rate and a ₱10 fee.
   *Expected:* both account balances update atomically; the transfer appears
   in the day group but does NOT inflate income/expense totals.

7. **Create a budget and watch it update.** Create a monthly ₱5,000 Food
   budget with an 80% alert threshold; add a ₱4,000 Food expense.
   *Expected:* the budget row animates to 80% with warning color and a
   dismissible threshold banner appears ("reached 80%"); adding ₱500 more
   turns the bar red (over budget).

8. **Reports screen.** Open Reports; check the donut, income-vs-expense bars,
   daily-spend line, and net-worth trend for the current period.
   *Expected:* totals match the on-screen month totals; switching the period
   preset re-runs all cards; the MoM comparison card shows sensible deltas.

9. **Calendar heatmap.** Open the calendar from the reports screen; tap a day
   with transactions.
   *Expected:* heat colors scale with daily spend; the day sheet opens with
   that day's income/expense/net and tappable transaction rows.

10. **Create a bill (recurring rule) and mark it paid.** Create a monthly
    recurring expense (auto-post) due in 3 days; open Bills.
    *Expected:* the bill appears in the 30-day upcoming window; "Mark paid"
    posts the transaction and removes the bill from the window.

11. **Notifications.** In Settings → Notifications, enable notifications and a
    bill reminder; also wait for the scheduled reminder or trigger one with a
    past-due bill.
    *Expected:* the OS permission dialog appears on enable; a reminder
    notification fires at the expected local time and tapping it deep-links
    to the Bills screen.

12. **Create a goal and contribute.** Create a goal (₱50,000 target, with a
    target date); contribute ₱12,500 linked to a real expense transaction.
    *Expected:* the progress ring shows 25%; a milestone notification fires
    for 25%; the dashboard goals card shows the goal; the link survives and
    shows a linked-transaction badge.

13. **Debts ledger.** Add a "lent" debt (₱2,000 to a friend), record a partial
    payment of ₱500, then close the debt.
    *Expected:* remaining shows ₱1,500 after the payment; the close dialog
    names the forgiven ₱1,500 remainder; the dashboard debts card reflects the
    outstanding amounts.

14. **Privacy mode.** Toggle the eye icon in the dashboard AppBar.
    *Expected:* every amount on every screen (including charts and the PDF
    export) shows "•••"; toggling off restores the real amounts.

15. **App lock.** In Settings → Security, set a PIN (and biometrics if the
    device supports it); background the app for longer than the auto-lock
    timeout, then foreground it; also check the recent-apps switcher while
    locked.
    *Expected:* the app demands the PIN/biometric before revealing anything;
    the switcher shows a blurred placeholder, not real content.

16. **Backup and restore.** In Settings → Backup, create an encrypted backup
    with a password; note the account balances; delete the app data
    (Settings → Apps → BudgetWise → Clear data, or reinstall); restore from
    the backup with the correct password, then try a restore with a wrong
    password.
    *Expected:* after a correct-password restore, every balance, transaction,
    budget, goal, and debt matches exactly; the wrong password fails with a
    clear error and leaves the fresh state untouched.

17. **CSV import.** Export a statement CSV, then use the import wizard to
    import it back into a fresh account.
    *Expected:* column mapping previews rows correctly; duplicates are
    detected and offered for review; valid rows import with correct amounts,
    dates, and categories.

18. **Receipt scan.** Open the AI receipt scanner, photograph or pick a
    printed receipt image.
    *Expected:* merchant, total, and date are extracted into the quick-add
    form as a *prefill* — nothing is saved until you confirm; you can correct
    the category and the auto-categorization suggestion improves from it.

19. **On-device AI: NL quick-add and auto-categorization.** Type a natural
    phrase like "coffee 120 yesterday" in the NL quick-add; then add an
    expense to a well-known payee three times, changing the suggested category
    each time.
    *Expected:* the NL entry parses into the right amount/date/category
    offline; after the third correction the app starts suggesting your chosen
    category for that payee, with the "Suggested" badge.

20. **Upgrade path and kill-switches.** If an older installed build exists,
    upgrade it and verify data survives; then toggle off all AI features and
    the crash-reporting opt-in in Settings.
    *Expected:* balances, history, and settings are intact after upgrade; with
    AI off, no scan/suggestion/NL surfaces appear; crash reporting stays OFF
    by default and only enables when explicitly opted in.

## Sign-off

Record: device model, OS version, app build, pass/fail per step, and any
screenshots of failures. The release is accepted only when all 20 steps pass
on both a low-end Android device and an iPhone.
