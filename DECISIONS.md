# DECISIONS.md — BudgetWise architecture decision log

Format: date, decision, alternatives considered, reason. New packages MUST be logged here (PLAN.md hard rule).

## 2026-10-01 — Recurring rules: schedule semantics, schema, and folder (Phase 4, Task 1)

- Decision: the recurring feature lives in `lib/features/recurring/` (`domain/`, `data/`; `application/`/`presentation/` arrive with Tasks 2–6), per PLAN.md §5.2. The empty `lib/features/bills/` folder is a stale Phase-0 skeleton placeholder and is left untouched by this task.
- Schema (`RecurringRules`, v5): template fields mirror the `Transactions` columns an occurrence needs — `type` (expense/income/transfer), `amountMinor` (positive, minor units), `currencyCode`, `accountId` FK, `toAccountId` FK nullable (recurring transfers only), `categoryId` FK nullable, `payee`/`note` template text. Schedule fields: `frequency` (`daily`/`weekly`/`monthly`/`yearly`), `interval` (int ≥ 1, default 1), `startDate` (date-only), `endDate` nullable (date-only, inclusive), `maxOccurrences` nullable (counts from occurrence 0). `mode` (`autoPost`/`askFirst`), `isActive` pause flag (default true), `createdAt`/`updatedAt`. No `nextRunAt`/`occurrencesLeft`/`lastRunAt` mutable columns: occurrence state is derived from posted `transactions.recurringRuleId` rows, so there is no counter that can drift from reality; the engine (Task 2) computes due dates from the pure schedule plus the posted rows.
- Biweekly = `weekly` with `interval: 2` — one frequency enum plus an integer interval covers every multiple (every 3 days, every 2 weeks, every 3 months) with no special cases.
- Clamping policy: for monthly/yearly schedules the **anchor is preserved** — the occurrence is computed from the start date's day-of-month (or month+day) for each index independently, clamping to the target month's last day. Jan 31 → Feb 28/29 → Mar 31 (never walking forward from the clamped Feb 28); a yearly rule starting Feb 29 2024 yields Feb 28 in 2025–2027 and returns to Feb 29 in 2028.
- DST handling: all schedule math is calendar-based (`DateTime(y, m, d)` construction, UTC-midnight day diffs for index jumps) — never `Duration` arithmetic — so a "day" is always exactly one calendar day and sequences neither skip nor duplicate days across DST transitions. Verified by running the generator suite under `TZ=America/New_York` across the 2026-03-08 spring-forward and 2026-11-01 fall-back. (The timezone-correctness acceptance test for notifications remains the documented manual procedure in a later task; the generator itself is timezone-naive date-only by design.)
- End conditions: `endDate` is inclusive; `maxOccurrences` caps the total count from occurrence 0; when both are set the earlier one wins (a combined bound is allowed, not an error).
- Catch-up definition: `missedOccurrences(schedule, lastRunAt, now)` returns occurrence dates with `dateOnly(lastRunAt) < d <= dateOnly(now)`, oldest first. An occurrence due on `lastRunAt`'s own date counts as already processed, which makes repeated engine runs idempotent at the date level. `nextRunAfter` is strictly after its pivot.
- Performance: `occurrencesBetween` jumps arithmetically to the first index ≥ the window start (day-diff ceiling for daily/weekly, month/year index division for monthly/yearly) then steps forward past at most one clamped edge — a year of missed daily occurrences resolves without iterating day by day.
- Service: `RecurringService` follows the `TransferService`/`BudgetService` pattern — `RecurringRuleDraft` + `RecurringValidationException` (dedicated exception, never `ArgumentError`, per the `avoid_catching_errors` rule), validation + write inside one Drift transaction. Validation: positive amount, `Currencies.isSupported`, account/category existence (new one-shot `AccountsDao.getAccount` / `CategoriesDao.getCategory`, matching the `BudgetsDao.getBudget` precedent), per-type field rules (transfer: destination required, distinct from source, exists, no category; non-transfer: no destination), schedule bounds mirroring the generator. Blank names/payees/notes are stored as null; date time components are stripped on write.
- No UI in this task, so no ARB keys were added and the no-hardcoded-strings test is unaffected (exception messages are code strings, never `Text()` widgets, matching the existing services).
- Alternatives: storing `nextRunAt` + mutable `occurrencesLeft` on the row (rejected — mutable schedule state can diverge from posted transactions; derived state is always consistent); a separate `biweekly` enum value (rejected — interval covers it); `lastRunAt` column on the rule (rejected — engine-state storage is Task 2's decision; the generator takes it as a parameter); putting the generator in `core/utils/` (rejected — it is recurring-domain logic, and `core/utils/periods.dart` stays the shared date-primitive layer the generator builds on).
- Reason: the table stores parameters, the pure generator owns all schedule math (unit-testable with no database), and the service owns validation — the same layering the budgets feature uses.

## 2026-10-01 — Spending calendar: placement, anchoring, heat scale (Phase 3, Task 5)

- Decision: the spending calendar (PLAN.md I1) lives at `/reports/calendar`, nested under the Reports branch and opened from a "Spending calendar" entry card at the top of the reports screen. The bottom nav keeps its 4 branches + center ＋ shell (Phase 0 design); no fifth branch was added. Code lives in `lib/features/calendar/` (domain/data/presentation) per PLAN.md's Module I folder layout; it reads `ReportsDao.sumByDay` through its own Riverpod providers and shares the reports screen's currency selection (`reportCurrencySelectionProvider` / `effectiveReportCurrencyProvider`), so a currency pick on one screen drives the other. The reports currency selector was extracted from `reports_screen.dart` into the public `ReportCurrencySelector` widget for reuse.
- Month anchoring: the grid covers the **month-start-day-anchored month** (`monthlyPeriod(now, monthStartDay: msd)`, stepped with `next/previousMonthlyPeriod`), not plain calendar months — the same "month" the dashboard period card and the transaction list use, so the calendar's per-day totals always agree with them. Weeks start Monday (matching `weeklyPeriod`'s default); leading/trailing filler cells are dimmed and inert. The next chevron disables on the current month — the calendar never shows the future. The shared `ReportPeriodPicker` was not reused: it drives the multi-preset report window, while the calendar needs simple prev/next month stepping.
- Heat scale: pure domain (`features/calendar/domain/calendar_heat.dart`). Heat is **expense-only** (income/transfers show as dots, never heat). Buckets 0–4 via exact integer math `(totalMinor * 4) ~/ maxTotalMinor` — the month's busiest day reads 4, zero days read 0, and a zero max (empty month) reads 0 everywhere with no division by zero. The alpha channel is `bucket * 255 ~/ 4` applied via `Color.fromARGB` with integer channel extraction (`toARGB32()` bit ops) — **no doubles at any point, not even at the color boundary** (the task allowed a double there, but the int alpha channel made it unnecessary). Multi-currency: rows are filtered to the effective currency, never converted.
- Dots: one dot per transaction *type* present on the day (expense = error red, income = primary, transfer = neutral), max 3 — type presence, not volume. Transfers appear in the dots and in the day sheet's transaction list but are excluded from the sheet's income/expense/net totals (existing `summarizeByCurrency` convention).
- Day sheet: `CalendarDaySheet` reuses `TransactionTile` (tap-through opens the existing `TransactionDetailSheet`) and the day's transactions stream from `TransactionsDao.watchTransactions(from: day, to: dayAfter(day))`; totals come from the pure `summarizeByCurrency`. No new row UI was built.
- Alternatives: a fifth bottom-nav branch (rejected — 5 branches + center ＋ crowds the nav, and the calendar is a reports-family view); plain calendar months (rejected — would disagree with the dashboard/tx-list month totals under a non-1 month-start day); heat over income+expense (rejected — the calendar is a *spending* heatmap); one dot per transaction capped at N (rejected — type presence is more informative at a glance).
- Reason: one consistent "month" across the app, integer-exact heat with zero-double color math, and full reuse of the transaction row/detail UI.

## 2026-10-01 — `fl_chart` 1.2.0 for Phase 3 report charts

- Decision: render all Phase 3 charts (spending-by-category donut, income-vs-expense grouped bars, daily-spend line, cumulative-vs-budget overlay, net-worth trend) with `fl_chart: ^1.2.0`.
- Alternatives: hand-rolled `CustomPainter` charts; Syncfusion Flutter Charts (commercial license); `graphic` (grammar-of-graphics, heavier API for simple static charts).
- Reason: `fl_chart` is the de-facto standard for static Flutter charts, MIT-licensed, actively maintained, and covers all five chart shapes (pie, bar, line) with one API — touch interactions disabled (`enabled: false`) since these are read-only reports. Money stays integer minor units through the domain view models; the `double` conversion happens only at the rendering boundary (`value: slice.totalMinor.toDouble()`, `FlSpot(x, y)`). API notes that bit us: in 1.2.0 `SideTitles.showTitles` defaults **false** (axes need explicit `showTitles: true`), `AxisTitles.sideTitles` defaults to `const SideTitles()` (so `const AxisTitles()` suffices for hidden axes), `LineChartBarData.isCurved` defaults false, `BarAreaData.show` defaults false.

## 2026-10-01 — Reports insights strip: definitions, tie-breaks, rounding (Phase 3, Task 4)

- Decision: the insights strip (PLAN.md H7) shows four tiles — average daily spend, biggest expense, top category, busiest day — fed by a pure `buildInsightsView` (`features/reports/domain/insights.dart`) from pre-aggregated DAO data. The strip widget (`presentation/insights_strip_card.dart`) only formats and lays out, like the chart cards.
- Insight definitions:
  - **Average daily spend** = expense total ÷ the window's day count (`DatePeriod.dayCount`), exact integer math, rounded half-up via `(2·n + d) ÷ (2·d)` (the same half-up convention as `BudgetProgressCalculator`); 0 for empty or degenerate (zero-day) periods.
  - **Biggest expense** = one transaction row via a new `ReportsDao.largestTransaction(filter, currencyCode)`: `ORDER BY amount_minor DESC LIMIT 1` over the same shared filter conditions as the aggregates (extracted into `_appendFilterConditions` — the aggregate SQL is byte-identical, proven by the unchanged query-plan tests). The currency is a query parameter, never converted; ties break toward the earlier `occurredAt`, then the row id, so the result is deterministic.
  - **Top category** = max of the expense `sumByCategory` rows; **busiest day** = max of the expense `sumByDay` rows. Ties resolve to the first row in DAO order (total DESC, name ASC → alphabetical for categories; day ASC → earliest day for busiest day).
  - Multi-currency: every insight is computed for the effective report currency (the screen's existing currency-selection pattern); other currencies are ignored, never converted.
  - Transfer semantics: the strip's filters are expense-only, so transfers are excluded (the DAO default); the `largestTransaction` tests prove exclusion (a 25000 transfer loses to a 20000 expense) and explicit opt-in (`types: {transfer}` returns the transfer).
- Window: the strip aggregates over the *bounded* report window — "all time" becomes the last 12 month-start-day months, the same bound the daily-spend card uses, because the average needs a finite day count.
- Alternatives: averaging over the unbounded window with a data-span denominator (rejected — the strip must agree with the rest of the screen about what "the period" is); fetching all rows and picking the max in Dart (rejected — one indexed SQL row is cheaper and exact); putting tie-breaks in the pure functions (rejected — the pure functions keep first-seen order and document that the DAO order is what makes ties deterministic).
- Reason: four numbers, one story — the strip agrees with the donut/bars/daily cards because it reads the same aggregates and the same window.

## 2026-10-01 — Report charts: pure view models + Riverpod providers, no chart-side math

- Decision: every chart card receives a pre-aggregated, pure-Dart view model (`DonutView`, `IncomeExpenseBarsView`, `DailySpendView`, `BudgetOverlayView`, `CurrencyNetWorthSeries`) via a `FutureProvider`; the widget only maps integers to fl_chart coordinates. Same-day duplicate `DayTotal` rows are summed in the mapping (`_sumByDay`) so the mapping stays total even for hand-built inputs (the DAO's GROUP BY already guarantees unique days).
- Alternatives: charts querying the DAO directly; chart widgets doing their own bucketing.
- Reason: keeps the money/period rules (`core/utils/periods.dart`, integer minor units) in one testable place and makes widget tests possible with plain fixtures — no database, no clock.

## 2026-10-01 — Net-worth trend: replay balance legs per day from opening balances

- Decision: `NetWorthSeries.reconstruct` replays every non-deleted transaction leg day-by-day from each account's `openingBalanceMinor`, per currency. Each leg's delta is computed as `AccountBalance.of(account, [t]).minorUnits - openingBalanceMinor`, so the reconstruction matches the balance use case by construction (transfers, fees, cross-currency FX, and soft-deletes all share the same code path); days before an account's `openingDate` contribute zero.
- Alternatives: store daily snapshots in a new table (schema + write-path complexity); approximate from month-end aggregates (loses the daily line).
- Reason: zero schema change, exact parity with the balance math the rest of the app shows, and the last reconstructed point converges to `AccountBalance.of` over all rows (asserted in tests).

## 2026-10-01 — Riverpod 3.4.3: `StateProvider` now lives in `package:flutter_riverpod/legacy.dart`

- Decision: the reports screen's UI selection state (picked currency, picked overlay budget) uses `StateProvider` imported from `flutter_riverpod/legacy.dart`; also, `AsyncValue.valueOrNull` is gone in Riverpod 3 — `.value` is now nullable `T?` (use `.value ?? fallback`).
- Alternatives: `NotifierProvider` with named setters (fights `use_setters_to_change_properties`/`avoid_setters_without_getters` unless the method does more than assign); local widget state (chart cards are separate widgets that must observe the selection).
- Reason: matches the two existing selection-state idioms with the least lint friction; the legacy import is Riverpod's own migration path.

## 2026-10-01 — Report aggregates: transfer exclusion semantics

- Decision: `ReportsDao` (Phase 3, Task 1) aggregates income/expense by default — `ReportFilter.types` defaults to `{expense, income}` and **transfers are excluded unless the caller explicitly passes `types: {transfer}`** (or the full set). When transfers are explicitly included: a transfer row counts once, under its source account (`accountId`) in `sumByAccount` (the destination leg is balance math, not a report aggregate) and lands in the uncategorized (`categoryId: null`) row in `sumByCategory` (transfers never carry a category).
- Alternatives: include transfers in every aggregate by default; split transfer amounts across both legs in per-account aggregates.
- Reason: a transfer is neither income nor expense — including it by default would corrupt every chart total (donut, bars, daily line). This matches the convention already established in Tasks 2–8 (`summarizeByCurrency`, budget spend, threshold evaluation all exclude transfers). Explicit opt-in keeps the one honest use case (a "where did money move" view) possible without a second code path. Single-leg counting keeps each row counted exactly once, so per-account totals reconcile with the transaction list.

## 2026-10-01 — Report indexes: v4 schema, one index per filtered column

- Decision: five dedicated indexes on `transactions`, declared via `@TableIndex` (build-time validated by `drift_dev`): `idx_transactions_occurred_at`, `idx_transactions_account_id`, `idx_transactions_category_id`, `idx_transactions_type`, `idx_transactions_payee`. Schema bumped v3→v4 with a tested `onUpgrade` step (`m.createIndex` × 5; fresh installs get them via `m.createAll()`). No `deleted_at` index (near-zero selectivity — almost every row is live) and no composite indexes (filter combinations vary per chart; SQLite uses one index per query and the single-column set covers every shape).
- Alternatives: composite indexes like `(deleted_at, type, occurred_at)`; partial indexes; no indexes (table stays small for a long time).
- Reason: the aggregates always filter `deleted_at IS NULL` + one or more of the five columns and group by a dimension — one index per filtered column gives the planner a usable access path for every filter combination without the write-amplification and maintenance cost of composites. Five narrow indexes on a personal-finance table are cheap; the queries they serve (charts, calendar heatmap, insights) run on every reports-screen visit.

## 2026-10-01 — Query-plan verification: indexes are used; planner picks by selectivity

- Decision: `ReportsDao.buildReportQuery` exposes the exact SQL + bound variables so tests can run `EXPLAIN QUERY PLAN` on the real statements. Verified findings (in-memory DB, ~300 seeded rows, `test/core/database/reports_dao_test.dart`):
  - Every aggregate query shape (by category/day/account/payee/type, with representative composite filters) produces `SEARCH t USING INDEX idx_transactions_*` — the planner always finds one of the five report indexes; joins to `categories`/`accounts` use their PK auto-indexes (`sqlite_autoindex_*`).
  - Without table statistics the planner may prefer `idx_transactions_type` even for date-range queries (a 2-value `IN` looks selective); after `ANALYZE transactions` it correctly picks `idx_transactions_occurred_at (occurred_at>? AND occurred_at<?)` for the period filter — the index serves its intended purpose once the planner has statistics.
  - `GROUP BY`/`ORDER BY` on the grouped expression still use a temp B-tree (expected — the indexes are for access, not grouping); result sets are chart-sized, so this is fine.
- Alternatives: `INDEXED BY` clauses to force index choice (rejected — ties the DAO to planner behavior and removes the planner's freedom on real data distributions); asserting one specific index per query in tests (rejected — the planner's choice legitimately varies with data; tests assert *a* report index is used, plus one targeted `ANALYZE` case for the date-range index).
- Reason: the acceptance criterion is "verify query plans ... showing indexes are used" — pinning the planner's exact choice would make tests brittle against data distribution, while asserting *some* report index is used proves the indexes are effective access paths for every aggregate shape.

## 2026-09-30 — `uuid` for UUID primary keys

- Decision: add `uuid ^4.6.0` as a direct dependency (Phase 1, Task 1).
- Alternatives: hand-rolled ID generation.
- Reason: PLAN.md §6 requires UUID text primary keys on all tables; `uuid` is the standard Dart UUID v4 generator. DAOs mint ids at insert time via `const Uuid().v4()` and return them.

## 2026-09-30 — Flutter 3.47.5 stable + Dart 3.13.4

- Decision: pin Flutter 3.47.5 (stable channel) and Dart 3.13.4 as the Phase-0 toolchain.
- Alternatives: beta/dev channels.
- Reason: PLAN.md targets Flutter 3.x stable; 3.47.5 was the latest stable at project start.

## 2026-09-30 — Application ID prefix `com.daydreamer20`

- Decision: `--org com.daydreamer20` (package `com.daydreamer20.budgetwise`).
- Alternatives: a different reverse-domain.
- Reason: matches the owner's GitHub identity (Daydreamer20); changeable later if needed.

## 2026-09-30 — Platforms: Android + iOS only

- Decision: `flutter create --platforms=android,ios`.
- Alternatives: include web/desktop.
- Reason: PLAN.md §2 scopes v1 to Android + iOS; web/desktop explicitly out of scope.

## 2026-09-30 — Phase-0 package set

- Decision: add `flutter_riverpod` + `riverpod_annotation`, `drift`, `go_router`, `freezed_annotation` (+ `freezed` dev), `intl`; codegen via `build_runner`, `riverpod_generator`, `drift_dev`, `json_serializable`.
- Alternatives: Bloc instead of Riverpod; sqflite instead of Drift.
- Reason: exactly the stack prescribed by PLAN.md §3 (Riverpod codegen for compile-safe DI, Drift for type-safe reactive SQLite, go_router for declarative routing, freezed for immutable models).

## 2026-09-30 — `drift_flutter` as the Drift database driver

- Decision: add `drift_flutter ^0.3.1` alongside `drift`.
- Alternatives: `drift` alone with a hand-rolled executor.
- Reason: `drift` needs a platform database connection; `drift_flutter` is the maintained Flutter integration that opens the SQLite file correctly on Android/iOS. Not named in PLAN.md §3, so logged here per the hard rule.

## 2026-09-30 — `meta` for `@immutable` in pure-Dart code

- Decision: add `meta ^1.19.0` as a direct dependency (Phase 0, Task 7).
- Alternatives: import `package:flutter/foundation.dart` for `@immutable`.
- Reason: `core/money` is pure Dart per the plan's layering (no Flutter imports in domain-adjacent code). Depending on `meta` directly satisfies the `depend_on_referenced_packages` lint without pulling Flutter into the money value types.

## 2026-09-30 — `dynamic_color` pinned to 1.x (`^1.7.0`)

- Decision: downgrade `dynamic_color` from `^2.1.0` to `^1.7.0`.
- Alternatives: adapt to the 2.x API.
- Reason: `dynamic_color` 2.x moved to the new `material_ui` package whose `ColorScheme` is a different type from Flutter material's `ColorScheme`, breaking `AppTheme.light()/dark()` and `DynamicColorBuilder` wiring. 1.x uses Flutter's `ColorScheme` and works with the current theme code. Revisit if/when the app migrates to the new Material tokens.

## 2026-09-30 — `dynamic_color` for Android dynamic theming

- Decision: add `dynamic_color ^2.1.0` (Phase 0, Task 4).
- Alternatives: hand-rolled platform channel to read wallpaper colors.
- Reason: PLAN.md Task 4 requires dynamic color on Android 12+; `dynamic_color` is the official Material package for `DynamicColorBuilder`. `AppTheme.light()/dark()` accept its schemes; wiring into the widget tree happens in Task 5 (`app.dart`).

## 2026-09-30 — Theme seed color `0xFF0B6E4F` (deep green-teal)

- Decision: seed the Material 3 light/dark `ColorScheme`s from deep green-teal.
- Alternatives: default purple, blue, or a neutral seed.
- Reason: green-teal evokes money/growth for a budget app and yields accessible tonal palettes in both brightnesses. One seed keeps light/dark consistent; dynamic color overrides it on supported devices.

## 2026-09-30 — `very_good_analysis` as the lint set

- Decision: add `very_good_analysis ^11.0.0` (dev) and include it in `analysis_options.yaml`, with `strict-casts`, `strict-inference`, `strict-raw-types` enabled and formatter `page_width: 80`.
- Alternatives: default `flutter_lints`.
- Reason: PLAN.md Phase 0 Task 2 prescribes `very_good_analysis` for strict analysis. All 12 template violations were fixed (docs, constructor shorthand, param order, sorted deps) — no rules weakened.

## 2026-09-30 — `flutter_localizations` (SDK) for UI strings

- Decision: add `flutter_localizations` (Flutter SDK package, Phase 0, Task 10); English ARB at `lib/l10n/app_en.arb`; `generate: true` in pubspec so the Flutter tool generates `lib/l10n/app_localizations*.dart`, which are committed like other generated code.
- Alternatives: `easy_localization` / `slang` packages.
- Reason: PLAN.md Task 10 prescribes ARB + `flutter_localizations`. The SDK solution needs no extra pub dependency and its delegates wire straight into `MaterialApp.router`. Note: in Flutter 3.47 the synthetic `flutter_gen` package is deprecated — `flutter gen-l10n` now emits into `lib/l10n/` directly, which matches the repo's "generated files are committed" convention.

## 2026-09-30 — No-hardcoded-strings enforcement via test, not custom_lint

- Decision: enforce "no hardcoded user-facing UI strings" with `test/l10n/no_hardcoded_strings_test.dart`, which scans `lib/` for `Text('literal')` / `label: 'literal'` and fails listing offenders. Verified with a negative probe (planted literal → test fails; removed after).
- Alternatives: `custom_lint` plugin with a bespoke rule.
- Reason: a lint plugin needs IDE/build integration to be useful and wouldn't run in CI without extra setup; the test runs in the existing `flutter test` CI step with zero new dependencies. It covers the patterns that carry user-facing text in practice (`Text`, `label:` incl. `Semantics`); reviewers still watch for exotic cases.

## 2026-10-01 — `netWorthProvider` combines drift streams manually, not with `asyncExpand`

- Decision: `netWorthProvider` (accounts × transactions) uses a `StreamController` with independent subscriptions and a combine-latest emit, instead of `watchAccounts().asyncExpand((a) => watchTransactions()...)`.
- Alternatives: `asyncExpand` (used by `accountBalanceProvider`).
- Reason: when the outer stream emits rapidly (e.g. two accounts created in quick succession), `asyncExpand` cancels the inner subscription and resubscribes, but drift's watch-query teardown (`Timer.run` on cancel) races with the new query setup and the inner never re-emits — the provider stalls on stale data. Proven by widget test ("net worth totals balances across accounts" stayed at the first account's balance). Manual combine-latest has no inner-switching and stays current.

## 2026-10-01 — Transfer row representation: single dual-account row

- Decision: a transfer is stored as **one** `transactions` row: `accountId` = source, `toAccountId` = destination, `amountMinor` + `currencyCode` in the source account's currency, `exchangeRate` = decimal string of destination minor units per source minor unit (null for same-currency transfers), `transferFeeMinor` in source minor units (null = none), `categoryId` always null. Balance math (`AccountBalance.of`): source loses `amountMinor + fee`; destination gains `convertMinorUnits(amountMinor, exchangeRate)`.
- Alternatives: two mirrored rows (one per leg).
- Reason: the v2 schema (Task 1) was designed for the single-row form; one row keeps the transfer atomic by construction and matches the existing balance use case. `TransferService` is the only writer — it validates (including exact rate parsing via `AccountBalance.convertMinorUnits`) and inserts/updates inside one Drift transaction, so validation, reads, and the write are atomic.

## 2026-10-01 — Reorder widget test asserts wiring only, not a physical drag

- Decision: the `AccountsScreen` reorder widget test asserts that drag handles render and `ReorderableListView.onReorderItem` is wired (non-null); it does not perform a physical drag gesture. Reorder persistence is covered by the DAO-level `reorderAccounts` test (Task 1).
- Alternatives: `tester.drag` on the `ReorderableDragStartListener` handle.
- Reason: a physical drag works functionally (DAO order verified correct in debug runs) but poisons the widget tree afterwards — unmounting (`pumpWidget(Container())`) and subsequent DB writes hang in an infinite microtask loop rooted in `_AutomaticKeepAliveState` during `_InkResponseState.deactivate` (non-deterministic; one run passed, most hang). This is a Flutter framework race in `SliverReorderableList`, not app code, so the widget test documents the wiring and the DAO test covers the behavior.

## 2026-10-01 — Budget period/scope representation and copy-last-period semantics

- Decision: budget periods are derived from (`periodType`, `anchorStartDate`, optional `customEndDate`, optional `monthStartDay`) via the pure `budgetPeriod`/`nextBudgetPeriod` functions. Monthly budgets cover the month-start-day window containing the anchor (calendar months by default); weekly budgets are anchored 7-day windows from the anchor date, not Monday-snapped; `custom` stores an explicit `anchorStartDate..customEndDate` range and doubles as one-time budgets (E7). `copyLastPeriod` copies every field (name, scope, amount, currency, period type, allocations, rollover, thresholds, month-start-day) onto a new budget whose anchor is `nextBudgetPeriod` of the source (custom shifts by its own day count); the source stays untouched and active.
- Alternatives: storing explicit `periodStart`/`periodEnd` columns; Monday-snapped weeks; marking the source inactive on copy.
- Reason: derived windows are deterministic and re-derivable, so period logic can't drift from the stored anchor; user-controlled month-start day keeps the personal rhythm. Anchored weeks respect whatever day the user started the budget. `custom` as one-time avoids a separate `oneTime` period type. Copy keeps history intact (source stays queryable for the old period); the new budget's own activation rules (out of scope here) decide what the user sees.

## 2026-10-01 — BudgetProgressCalculator rounding, pacing, and rollover semantics

- Decision: `BudgetProgressCalculator` (Phase 2, Task 2, pure domain in `features/budgets/domain/budget_progress.dart`) uses integer basis points (per-10k; 10000 = 100%) for `percentUsedBasisPoints`, chosen over per-mille for finer UI progress-bar granularity. All division rounds half-up on exact integer arithmetic (`(2·n + d) ÷ (2·d)`, `BigInt` intermediates — no doubles, no overflow). Half-up is defined for non-negative operands; negative values (possible with a negative carry-in) truncate toward zero, matching Dart `~/`.
- Alternatives: per-mille percents; doubles for pacing/projection; clamping percent at 100%.
- Reason: basis points give 0.01% steps without any floating point. Half-up is the least surprising rounding for money-adjacent display math. Percent is deliberately NOT clamped — 150% overspend reads 15000 bps so the UI can show true overshoot. `expectedSpendByNow` = `effective × elapsed ÷ total` (half-up); `projectedTotal` = `spent × total ÷ elapsed` (half-up), 0 when `elapsed == 0` (no observed days → no projection). Percent with `effective <= 0` is undefined as a ratio: any positive spend reads as fully used (10000 bps), zero spend as 0. Pacing: `over` when spent > effective; otherwise `behind`/`ahead`/`onTrack` by comparing spend to the linear expectation (`ahead` = spending slower than pace, `behind` = faster but still within budget). Negative `carryIn` (prior overspend) shrinks the effective budget; carry-out = effective − spent (possibly negative) and chains as the next period's carry-in. Carry applies at the budget level only — per-category progress lines compare a category's own spend to its own allocation (carry is not distributed per category). Transfers and income are never spend: the calculator takes plain spend numbers and the data layer (Task 3) filters transaction types before aggregating.

## 2026-10-01 — `budgetViewProvider` two-level design: DAO watch streams + manual combine-latest

- Decision: `budgetViewProvider` (Phase 2, Task 3, `features/budgets/data/budgets_providers.dart`) is a `StreamProviderFamily<BudgetView?, String>` that watches `budgetStreamProvider(budgetId)` for the row, then subscribes to the expense-transaction window and the allocations join through a manually managed `StreamController` with a combine-latest `emitIfReady`, instead of `asyncExpand`-chaining the watches.
- Alternatives: `watchBudgetById(...).asyncExpand((row) => watchTransactions(...))`.
- Reason: same race as `netWorthProvider` (logged 2026-10-01) — `asyncExpand` cancels and resubscribes the inner watch on every outer emission, and drift's watch-query teardown races the new setup so the inner never re-emits. The manual combine-latest also lets one emission path serve two different stream shapes (transactions list + allocations join) with independent subscriptions. The provider emits `null` as data (not an error) when the budget row disappears, so the detail screen can pop itself via `ref.listen`.

## 2026-10-01 — Budget history: 6 displayed periods + 1 unseen carry-seed period

- Decision: `BudgetSpendSpec.forBudget` builds 7 periods oldest→newest: one unseen period before the 6 displayed ones. `aggregateBudgetSpend` chains rollover carry from the unseen period (carry-in seeded at 0) through all 7, so every displayed period's carry-in derives from real spend. The transaction window is `queryStart` (first period start, inclusive) to `queryEndExclusive` (day after last period end, exclusive).
- Alternatives: 6 periods with the oldest carry-in assumed 0.
- Reason: with only 6 periods, the oldest displayed period's carry-in would be an assumption rather than chained from observed spend. The extra period costs one wider query and makes the whole visible history honest. Cross-currency transactions are dropped (no FX source — consistent with the transfer single-row decision); scoped budgets match exact category ids (parent categories do not roll up children — allocation rows reference leaf categories).

## 2026-10-01 — Budget health: warning at 8000 bps or behind-pacing

- Decision: `budgetHealth` (pure, `domain/budget_progress.dart`) returns `over` when `overBudget`, `warning` when ≥ 8000 bps (80%) used OR pacing is `behind`, else `onTrack`. The progress bar and list rows color by this: `onTrack` = primary, `warning` = tertiary/amber, `over` = error red.
- Alternatives: warning on percent alone; warning only when over.
- Reason: percent-alone misses the "spent little but burning fast" case — behind-pacing at 8% used still warns. 80% is the conventional alert line and matches the default alert-threshold UX. The rule is pure domain logic so the editor, list, and detail screens share it.

## 2026-10-01 — Widget tests: never `.first` on a drift watch stream in FakeAsync

- Decision: in widget tests, one-shot row reads use the DAO's future getters (e.g. `getBudget`) — never `watchX(...).first`. Proven by the `budgetViewProvider` golden test: `await db.budgetsDao.watchBudgetById(budgetId).first` completed, but every subsequent `tester.pump()` and drift write hung forever (infinite microtask loop in the FakeAsync zone after the watch subscription cancelled).
- Alternatives: `.first` with a timeout (timeouts never fire in FakeAsync — the clock only advances on `pump`).
- Reason: same family as the reorder-test lesson (2026-10-01) — drift stream teardown races the fake-async loop. Long-lived watch subscriptions inside providers are unaffected (the Budgets screen tests pump them fine); only the cancel-after-first-event pattern wedges. Production code is unaffected — this is a test-harness-only interaction.

## 2026-10-01 — Widget tests: size the viewport when new content pushes rows below the fold

- Decision: when a screen legitimately grows taller (e.g. the dashboard budget card added above the recent list), set `tester.view.physicalSize` taller in the affected test and `resetPhysicalSize()` in cleanup — `ListView` only builds visible children, so `find` can't see below-the-fold rows on the default 600px test surface. Proven by the dashboard "recent list is capped" test: 5 tiles seeded, only 3 built, with zero data issues (`recent.length` was 5 in every build).
- Alternatives: `scrollUntilVisible` per row (works for positive assertions but cacheExtent can build the "should be absent" row and break negative assertions).
- Reason: the taller surface keeps the test's original assertions byte-for-byte; scrolling changes what exists in the tree and makes capped-list assertions fragile.

## 2026-10-01 — Dashboard budget card placement and derivation

- Decision: the dashboard budget card (Phase 2, Task 4, `features/dashboard/data/dashboard_budgets_providers.dart` + `dashboard_screen.dart`) sits **above** the period summary card — the safe-to-spend figure is the most actionable number on the screen — and derives everything from Task 3's `budgetViewProvider` family via a plain `Provider` (not a second stream): `dashboardBudgetsProvider` watches `activeBudgetsProvider` plus one family per budget and re-derives synchronously on every watched emission, so adds/edits/deletes/undos update the card live. Nothing recomputes progress a second way.
- Alternatives: a `StreamProvider` with its own manual combine-latest (redundant — `budgetViewProvider` already combines); ranking inside the budgets data layer (the ranking is a dashboard concern, not a budgets one).
- Reason: the two-level family already solves the hard reactive plumbing; the dashboard layer only ranks and sums, keeping one source of truth for progress.

## 2026-10-01 — Dashboard risk ranking: over → warning → on-track, percent-used descending

- Decision: pure `rankBudgetsByRisk` orders budget views by risk group first — `BudgetHealth.over` (spent > effective), then `BudgetHealth.warning` (≥ 8000 bps used OR behind-pacing), then `BudgetHealth.onTrack` — reusing Task 3's `budgetHealth` so the dashboard ranks exactly what the budgets screen colors; within a group, higher `percentUsedBasisPoints` first; ties broken by budget name for a stable order.
- Alternatives: percent-used alone (misses the behind-pace case that the health rule deliberately catches); days-remaining as a factor (conflates urgency with risk — a nearly-full period with little spend is not risky).
- Reason: group-then-percent surfaces the budgets that need action first, and reusing `budgetHealth` keeps the dashboard and budgets screens telling one story.

## 2026-10-01 — "Safe to spend today" formula: clamped per-budget daily pace, per currency

- Decision: `safeToSpendByCurrency` = for each eligible budget, `max(remainingMinor, 0) ~/ daysRemaining`, summed per currency code. `remainingMinor` (`effectiveBudget − spent`, so rollover carry is included) and `daysRemaining` come from the canonical period's `BudgetProgress`; eligible = active and non-archived (the `activeBudgetsProvider` set) with `daysRemaining > 0`. Integer minor units end-to-end; the per-budget division truncates toward zero (both operands non-negative after the clamp, so this is a plain floor — a budget never suggests spending a fraction of a cent). An over-budget budget contributes 0, never a negative number (no "borrowing" from other budgets' room); a budget whose period is over contributes nothing; every eligible currency gets a row even when its total is 0.
- Alternatives: `remaining ~/ daysRemaining` without the clamp (one blown budget would drag the whole figure down and suggest the user must "unspend"); dividing the summed totals instead of per budget (hides which budgets are exhausted); doubles (banned by the money rules).
- Reason: per-budget clamping keeps the figure a realistic daily pace — the over-budget budget is already flagged red in the same card, so its punishment is visibility, not a distorted total. Truncation-toward-zero is the conservative direction: it never overstates what is safe.

## 2026-10-01 — Threshold alert crossing, dedupe, and banner semantics

- Decision: alert thresholds are evaluated by a pure `ThresholdTracker` (`features/budgets/domain/thresholds.dart`) fed by a `ThresholdAlerts` Riverpod notifier (`features/budgets/data/threshold_alerts.dart`), with an in-app dismissible `MaterialBanner` on the budgets list. Notification wiring is explicitly Phase 4.
- Crossing semantics: a threshold fires when `previousBps < threshold <= currentBps` — landing exactly on the threshold counts; downward movement (refunds, deleted transactions) never fires. Every threshold crossed in one jump fires, ascending.
- Dedupe: the tracker keeps, per budget, the fired threshold set plus the last observed percent for the current `periodStart`. Later transactions in the same period never re-fire. When `periodStart` changes (period rollover) the fired set and the baseline reset, so the new period alerts from 0% again. The first observation of a budget-period also baselines at 0%, so a budget already past a threshold alerts once per session, then dedupes. Editing the threshold list does not retro-fire (evaluation is purely movement-based).
- Parsing: `alertThresholdsJson` decimal strings convert to basis points with exact integer math (no doubles); more than four decimal places round half-up. Invalid entries are skipped, invalid JSON yields no thresholds, and a null column (the schema's "use the defaults" — no defaults are defined yet) means no alerts. Thresholds rounding to 0 bps are dropped (they could never fire from a 0 baseline).
- Notifier mechanics: a private plain `Provider` gathers the live `BudgetView`s (same derivation shape as the dashboard card); the notifier observes it with `ref.listen`, not `ref.watch` — `Notifier.build` must produce the initial state exactly once, since re-running it on data changes would wipe the unacknowledged list (and reading `state` inside `build` is illegal before the first build completes). The initial value is evaluated in a post-build microtask; evaluation is idempotent so rapid rebuilds can't double-fire. The provider is keep-alive, so the fired-set and the unacknowledged list survive navigating away and back.
- Banner: shows the latest unacknowledged event — "Budget 'Groceries' reached 80%" (threshold percent, via `formatBasisPointsPercent`) — with a "+N more alerts" subline when several are pending; dismissing acknowledges just that event and the next pending one surfaces. No tap navigation (kept minimal).
- Alternatives: a `StreamProvider`-based event stream (more machinery for discrete deduped events); an auto-dispose notifier (would re-alert on every return to the screen — rejected); `ref.watch` in `build` with `return state` (illegal: reading `state` during the first build throws, and rebuilds would wipe the list — proven by test).
- Reason: the pure tracker is trivially unit-testable (crossing, dedupe, rollover); the notifier stays a thin reactive shell over Task 3's progress views with no second computation path.

## 2026-10-01 — One-time budgets: custom doubles as one-time, end strictly after start

- Decision: the `custom` period type is the app's one-time budget, now labeled "One-time" everywhere (`budgetPeriodOneTime`; the `budgetPeriodCustom` ARB key was renamed). One-time budgets have explicit start/end date pickers in the editor (date-only, existing `periods.dart` helpers) and their list rows + detail headers render the explicit range with a prefix: "One-time · Sep 1 – Sep 10" (`budgetPeriodHeaderLabel`, `budgetOneTimeRange`). `BudgetService` validation now requires `customEndDate` strictly after `anchorStartDate` — a single-day range is rejected as meaningless for a budget period. The pure domain math (`budgetPeriod`/`nextBudgetPeriod` in `budget_periods.dart`) still accepts single-day ranges; the service is the gatekeeper.
- Alternatives: a separate `oneTime` period type (rejected — Task 1 already decided custom doubles as one-time, no schema change needed); allowing end == start (rejected — a one-day "budget" has no pacing/progress meaning and the explicit-range UX promises a range).
- Reason: one label ("One-time") instead of the technical "Custom" matches how users think; strict end > start keeps progress math (days elapsed/total, pacing) meaningful.

## 2026-10-01 — One-time vs recurring: template flow replaces copy-to-next-period

- Decision: monthly/weekly budgets offer "Start next period" (existing `copyLastPeriod` semantics: copies every field incl. allocations, advances the anchor, source untouched and active, navigates to the new budget with a SnackBar). One-time (custom) budgets do NOT offer copy — they offer "Use as template", which opens the editor prefilled via `BudgetDraft.fromBudget(budget, allocations)` (keeps dates/amounts/scope/allocations/thresholds; the user adjusts and saves a new budget). The distinction is documented in the detail screen's menu builder and here.
- Alternatives: offering copy-to-next-period for one-time budgets too (rejected — copying shifts the explicit range by its own day count, which is a confusing "recurring" action for something the user framed as one-off; the template flow preserves the one-time framing while reusing all the values).
- Reason: one-time budgets are defined by their explicit dates, so "copy to next period" is the wrong mental model; a prefilled editor is the honest reuse mechanism. Recurring budgets keep the one-tap copy.

## 2026-10-01 — Duplicate-copy policy: block, don't duplicate
- Decision: the UI checks `BudgetService.nextPeriodCopyExists(budgetId)` before `copyLastPeriod` and, when a copy already exists, shows the localized `budgetCopyAlreadyExists` message ("A budget for the next period already exists") instead of writing. A copy "exists" when another budget matches every field the copy would have: name, period type, anchor start date, custom end date, and month-start day — archived and inactive budgets count. `BudgetService` (not the widget) owns the check via a new one-shot `BudgetsDao.getBudgets` getter; the widget only reads the boolean and shows the message.
- Alternatives: allow duplicates (rejected — a double-tap or repeated menu visit produces two same-name budgets for one period, indistinguishable in the list); throwing from `copyLastPeriod` (rejected — the service's contract stays "copy unconditionally", the UI owns the policy).
- Reason: accidental double-copies are near-certain over time and the failure mode (two identical recurring budgets) is confusing and hard to undo visibly; blocking with a clear message is the safe default. Users who genuinely want two budgets for one period can still create the second manually.

## 2026-10-01 — Budget vs actual report v1: layout, scopes, and spend reuse

- Decision: the report (Phase 2, Task 7, `/budgets/:budgetId/report`, opened from the detail screen's menu as "Budget vs actual") shows one `DataTable` with columns Category | Budgeted | Actual | Variance | % used plus a bold totals row, under a horizontal row of 6 period `ChoiceChip`s (newest first, current selected by default) covering the same 6 displayed periods as the detail history. Variance = budgeted − actual; positive (under budget) renders in the theme primary, negative (over) in error red, zero uncolored. The totals row sums the rows (total budgeted, total actual, total variance, and total-actual-over-total-budgeted percent with the same zero-budget convention).
- Period count: 6, matching the existing history depth (`budgetHistoryDepth`) — the report and the detail history always agree on which periods exist.
- Scoped budgets (category/group): one row per allocated category (0 actual where there is no spend), budgeted = the allocation. Rollover carry never enters the rows — carry applies at the budget level only (Task 2 decision), so per-category lines compare allocation vs spend in every period, past or current.
- Overall budgets: rows = top-level categories with spend in the selected period. Each transaction's category is walked up the parent chain and its spend attributed to the top-level ancestor; unknown categories count as their own top level, uncategorized transactions are unattributable and dropped. Budgeted = 0 (overall budgets have no allocations), so variance is negative-actual and any spend reads 100% used — the same zero-budget convention as the progress calculator.
- Spend reuse: per-category spend for the selected period comes from `aggregateBudgetSpend` for scoped budgets — called with a spec anchored on the selected period via `budget.copyWith(anchorStartDate: period.start, …)` so the period is canonical and its `categoryProgress` lines are exactly the detail screen's category math for that period (carry never enters per-category lines, so the narrower window is exact). Overall budgets fold the watched expense rows directly, since top-level discovery is report-specific. Both paths apply the identical filters: expense type, budget currency, selected-period window.
- Data plumbing: `budgetReportSourceProvider` (StreamProvider family, manual combine-latest like `budgetViewProvider`) watches the budget row, expense transactions over the full history window, allocations, and all categories; a plain `budgetReportProvider` family derives the `BudgetReportView` for the selected period (a `StateProvider.autoDispose` family holds the period index, defaulting to the current period). The pure shaping lives in `domain/budget_report.dart` (`buildBudgetReport`: allocations + per-category spend map + period → rows).
- Alternatives: a custom table instead of `DataTable` (rejected — `DataTable` gives the column semantics for free); showing carry-adjusted budgeted amounts per period (rejected — per-category carry distribution was already rejected in Task 2); rolling overall spend up only for the canonical period (rejected — the report needs every displayed period).
- Reason: one table with variance + percent answers "where did the budget go" at a glance; reusing the detail screen's aggregation (not a second computation) keeps the two screens telling one story; the pure domain function is trivially unit-testable.

## 2026-10-01 — Reports period picker + MoM/YoY comparison semantics (Phase 3, Task 3)

- Decision: one shared `ReportPeriodPicker` (8 presets: this/last month, last 3/6 months, YTD, last year, all time, custom with start/end date pickers; default last 6 months) drives a single `reportWindowProvider` that every chart view-model provider watches — picking a period re-runs all charts. All-time resolves to null: the donut and currency list aggregate unbounded, while bars/daily-spend/net-worth use a bounded window (last 12 month-start-day months). The comparison card is hidden for all-time.
- MoM comparison = `previousEqualPeriod` (whole-month windows shift by whole months, month-start-day aware; custom ranges shift back by their own day count — "custom vs previous"). YoY comparison = `samePeriodLastYear` (whole-month windows step back 12 whole monthly periods, not calendar date shifts, so clamped month-start days like the 31st stay in the right month; custom ranges shift calendar dates with Feb 29 → Feb 28 clamping).
- Zero previous period: change is null and the UI shows a localized "—" (no division by zero, ever); both zero → 0 bps. Net and per-category deltas are exact minor-unit differences; percents are integer basis points (half away from zero), formatted to one decimal for display. Category rows are the union of both windows (so vanished/appeared categories show −100% / "—"), sorted current-desc, capped at 6.
- Delta coloring: primary = favorable (income/net up, spend down), error = unfavorable — the opposite direction of the budget-vs-actual report, because here "good" is defined per metric, not per variance sign.
- Budget overlay card stays anchored to the budget's canonical period, NOT the report window (the overlay compares spend against a budget, which owns its own period).
- Alternatives: comparison against a fixed trailing window regardless of selection (rejected — "vs previous" must mean previous *of the selected window*); hiding the card only on error (rejected — an empty window should also hide it via `isEmpty`); calendar-date shifting for YoY (rejected — proven wrong by probe for clamped month-start days).
- Reason: the comparison answers "am I spending more than last month / last year" for exactly the window the user is looking at; integer-only math keeps money exact; the union-of-categories table surfaces new and vanished spending, which is the interesting part of a comparison.

## 2026-10-01 — Report PDF + CSV export (Phase 3, Task 6)

- Dependencies: `pdf` (pure-Dart PDF generation — no Flutter dependency, so the generator is unit-testable without widget scaffolding) and `share_plus` (platform share sheet for both formats via `XFile.fromData` bytes — no path_provider or storage permission needed; its FileProvider merges from the plugin manifest). Alternatives: the `printing` package (rejected — its share API is PDF-centric; share_plus covers PDF bytes and CSV text with one API).
- PDF data flow: `assembleReportExportData` builds `ReportExportData` from the exact view-model providers the on-screen cards read (`reportTypeTotalsProvider`, `donutViewProvider`, `insightsViewProvider`, `periodComparisonViewProvider`) — the PDF's numbers match the screen by construction (acceptance: "PDF opens, matches on-screen numbers"). `buildReportPdf` is pure Dart (`pw.MultiPage`: title + period label, summary table, category breakdown from the donut slices in order, insights, comparison when active, chart images). Money is formatted with the same `formatMoney` the screen uses. An empty report (no currency with data) still exports a valid one-page PDF with the title, period, and the empty message.
- Chart images: `captureReportChartImages` renders the five real chart cards in an `OverlayEntry` positioned far off-screen (Offstage skips painting, so it can't be used), each wrapped in a `RepaintBoundary` with a GlobalKey; waits 2 frames + 600 ms so fl_chart's first-build animation settles, then `toImage(pixelRatio: 2)` → PNG bytes. Missing slots are skipped. The seam is `ReportExporter` (`captureChartImages`/`generatePdf`/`sharePdf`/`buildCsv`/`shareCsv`, via `reportExporterProvider`), which widget tests override with a fake.
- Embedded fonts: the pdf package's built-in Helvetica has no glyph for ₱ (U+20B1) — PHP amounts rendered as tofu. The app bundles subset TTFs in `assets/fonts/` (Noto Sans Regular/Bold subset to Latin + Latin Ext-A + General Punctuation + Currency Symbols, ~62 KB each; Noto Sans Arabic subset to the 4 codepoints of د.إ/ر.س, 4 KB) and the menu loads them via rootBundle, passing bytes (`ReportPdfFonts`) into the pure-Dart generator, which applies them via `ThemeData.withFont` (Arabic as `fontFallback`). A failed font load never breaks the export — it falls back to the built-in fonts.
- CSV format (PLAN.md K2): columns `id,date,type,amount_minor,currency,account,category,payee,note`. Amounts are integer minor units with a separate currency column (unambiguous and re-importable — formatted majors would lose precision and locale context); dates are ISO `yyyy-MM-dd`; account/category are display names (row id when the account is unknown, empty when uncategorized); RFC 4180 escaping; rows sorted ascending by date then id. Rows = the report window's income/expense transactions in the effective currency — transfers are excluded, matching every report aggregate. `TransactionsDao.getTransactions` is the one-shot DAO getter (ascending by occurredAt then id, soft-deletes excluded); UI reads it only through `reportCsvExportDataProvider`.
- Filenames: `budgetwise-report-YYYY-MM-DD.pdf` / `budgetwise-transactions-YYYY-MM-DD.csv`. The export menu (`ReportExportMenu` in the reports AppBar) runs behind a modal progress dialog; failures show a localized SnackBar and the dialog is always dismissed.

## 2026-10-01 — Privacy mode: global amount masking (Phase 3, Task 7)

- Mask representation: a single shared constant, `privacyMaskedAmount` (`'•••'`, defined in `core/money/money_format.dart`), is the *only* masked rendering anywhere — UI, chart axis labels, and PDF. A symbol (not a word) needs no localization and can never leak magnitude. It is never inlined as a string literal in a `Text()` (the no-hardcoded-strings test flags `Text(\s*['"])`); PDF code uses the same const.
- Wiring: one Riverpod flag owns the mode — `PrivacySettings` (JSON bool in the existing Settings table via `SettingsDao`, default `false`, corrupt values read as `false`, mirroring the `SetupSettings` pattern) + `privacySettingsProvider` + `privacyModeProvider` (a `StreamProvider<bool>` that emits `false` while the row is missing, so the app is never stuck masked). A single `MoneyText` ConsumerWidget in `core/widgets/` renders every amount: formatted normally when off, the mask when on. `signed` (default `true` = keep the sign, matching `formatMoney` on the raw value; `false` = absolute, the call-site convention) and `compact` (axis-label style) mirror the old call-site formatting so migration is mechanical.
- Migration rule: any string that *embeds* an amount inside localized text (`budgetSpentOf`, `txReceives`, `budgetHistoryRemaining`, the comparison delta's `+` prefix) is masked at the string level by the nearest ConsumerWidget — the mask replaces the whole amount argument (the masked delta drops its `+` prefix so gains and losses read identically). Chart y-axis callbacks read a watched bool and return the mask. `LegendRow`'s `amount: String` became `minorUnits`/`currencyCode` params so masking happens inside the widget.
- Explicitly excluded: editable amount *inputs* (quick-add fee field, budget editor) keep real digits — the invariant is "no amounts *visible*", and hiding what the user just typed would be hostile; the CSV export keeps real values (data export, not display). The calendar month grid shows day numbers only, so it needs no masking; chart images captured for the PDF respect privacy automatically (they render the real cards); the PDF body takes `privacyEnabled` through `buildReportPdf`/`ReportExporter.generatePdf`, wired from the export menu's current provider value.
- No settings screen exists (features/settings is empty), so the only control is the dashboard AppBar quick toggle (`privacyToggle` key, `privacyToggleOn/Off/Description` ARB keys). Fixture-pumped widget tests pin `privacyModeProvider` off (`overrideWithValue(const AsyncValue.data(false))`) so they don't open a real DB through `appDatabaseProvider`.

## 2026-10-01 — Golden tests: font/clock pinning, privacy off, regeneration (Phase 3, Task 8)

- Coverage: `test/goldens/` goldens the three main Phase 3 screens — dashboard, budgets, reports — in a 4-configuration matrix (phone 390×844 / tablet 820×1180 × light / dark), 16 PNGs total. The reports screen is captured twice per configuration: `reports_top_*` (period picker, MoM comparison, insights strip) and `reports_charts_*` (scrolled to the donut + income-vs-expense bars).
- Font pinning: text never uses system fonts. `setUpAll(loadGoldenFonts)` registers the repo's subset Noto Sans TTFs (`assets/fonts/`, already bundled for the PDF export) under the `GoldenNoto` family via `FontLoader`; `pumpGolden()` applies that family to the whole text theme and adds a `DefaultTextStyle` fallback for non-themed text (fl_chart labels). This is what makes the suite stable in CI — CI Linux and developer laptops render identical glyphs.
- Clock pinning: no fixture calls `DateTime.now()`. The dashboard's current period, the reports period selection (a fixed custom September 2026 range, so no preset resolution can depend on "now"), and every budget's `today` are provider-overridden or injected with fixed dates — "days left", period labels, pacing, and the MoM comparison window (vs Aug 2026) never drift. The pinned "today" is 2026-09-15 (mid-month, so elapsed/remaining splits are non-trivial).
- Privacy mode: OFF in every golden — amounts render as real figures so money-formatting regressions are visible. The same `overrideWithValue(const AsyncValue.data(false))` pattern Task 7's fixture tests use.
- Determinism: `pumpAndSettle()` before every capture settles fl_chart and progress-bar animations; the surface is 1.0 device-pixel ratio; `debugShowCheckedModeBanner` is off so the banner can't mask AppBar regressions. The budgets fixture rows are ordered by name (the provider's order) and the dashboard's expense figures intentionally match the budget spends, so both cards tell one consistent story.
- Regeneration: `flutter test test/goldens/<name>_golden_test.dart --update-goldens` after an intentional UI change; the `test/goldens/README.md` documents the procedure and warns that an unexplained golden diff is a regression, not an update.
- Alternatives: golden-testing the live DB-backed screens (rejected — seeding a real DB reintroduces the clock and makes "days left" drift daily); a single shared `ProviderScope` per file (rejected — `pumpGolden` builds a fresh scope per test so overrides can't leak between configurations).
- Reason: Phase 3 rewrote the reports screen, added the dashboard budget card and privacy masking across every amount display — goldens are the cheapest regression net for that surface, and the pinning choices above are what keep them from being flaky in CI.

## 2026-10-01 — Recurring catch-up engine (Phase 4, Task 2)

- Schema v6: `transactions.dueDate` (nullable `DateTime`, date-only) is the *schedule* date and is immutable; `occurredAt` stays user-editable. The unique index `idx_transactions_recurring_rule_due` on (`recurringRuleId`, `dueDate`) is the idempotency mechanism — SQLite treats NULLs as distinct, so ordinary (non-recurring) transactions can never violate it. New `recurring_skipped_occurrences` table with composite PK (`ruleId`, `dueDate`) records dismissed ask-first occurrences; dismissals survive restarts by construction.
- Watermark derivation (no mutable counter, following Task 1's derived-state decision): auto-post catch-up computes missed occurrences since `max(posted dueDate)` — where "posted" includes soft-deleted rows (`getPostedDueDates`) so a deliberately deleted posting is never re-posted — or `dayBefore(startDate)` when nothing was posted. Ask-first pendings use *full history* (from `dayBefore(startDate)`) minus posted minus skipped, not the watermark, so confirming an older occurrence out of order can't lose the newer pendings.
- Concurrency: `insertRecurringOccurrence` uses `INSERT OR IGNORE` plus a race-winner check (returns true only if the surviving row carries this call's id), so two engine runs racing (e.g. double-open) post exactly one row per occurrence. Verified by a test running two engines concurrently.
- Cross-currency recurring transfers are skipped, never posted: Task 1's rule template has no exchange-rate field, and `AccountBalance.of` throws on rate-less cross-currency transfers. A rate-template field is future work; the skip is logged via `debugPrint`.
- Startup hook: `BudgetWiseApp` became a `ConsumerStatefulWidget` + `WidgetsBindingObserver`; the catch-up runs fire-and-forget (`unawaited`) on init and on `resumed`, errors only `debugPrint`ed so startup is never blocked, and the pendings provider is invalidated after each run. Per-rule try/catch in the engine means one bad rule can't starve the others. Notification wiring lands in Task 4 per the plan — this task only exposes pendings via the provider; no UI screens, no ARB keys.
- Migration subtlety: the v5→v6 `onUpgrade` guards `addColumn` with `from >= 2` — when upgrading from v1, the `from<2` step creates `transactions` with the current DDL (which already includes `dueDate`), so an unconditional `addColumn` fails with "duplicate column name". The migration-test downgrade helpers now share `stripV6Additions` (drop skipped table + unique index + `due_date` column) so the v2/v3/v4 shapes are genuine pre-v6 schemas again.
- Provider refresh pattern: `PendingRecurringConfirmations.confirm`/`dismiss` recompute the list directly (`state = await AsyncValue.guard(...)`) instead of `ref.invalidateSelf()`, so callers observe the refreshed list as soon as the returned future completes — no rebuild race for the UI or tests. (Reactive refresh when the rule set changes still comes from watching `activeRecurringRulesProvider`.)

## 2026-10-01 — Notifications service: permissions, exact alarms, quiet-hours filter (Phase 4, Task 3)

- Dependencies (what/why/versions): `flutter_local_notifications: ^22.3.1` (local scheduling + channels + tap stream), `flutter_timezone: ^5.1.0` (device IANA timezone for `zonedSchedule`), `timezone: ^0.11.1` (TZDateTime arithmetic; note: `initializeTimeZones()` is a top-level function in `package:timezone/data/latest_all.dart`, not `tz.initializeTimeZones()`). API notes for fln 22.x: `initialize({required InitializationSettings settings, ...})` (named), `zonedSchedule({required id, required TZDateTime scheduledDate, required NotificationDetails notificationDetails, required AndroidScheduleMode androidScheduleMode, ...})`, `cancel({required int id})`, and the exact-alarm grant check is `canScheduleExactNotifications()` (no `...Alarms` variant).
- Permissions: Android 13+ `POST_NOTIFICATIONS` and `VIBRATE` are declared by the plugin itself (v16+); the app adds `SCHEDULE_EXACT_ALARM` (user-grantable — deliberately NOT `USE_EXACT_ALARM`, which requires Play approval) and `RECEIVE_BOOT_COMPLETED` plus the README's `ScheduledNotificationReceiver`/`ScheduledNotificationBootReceiver` in `AndroidManifest.xml`. iOS needs no `Info.plist` changes; permissions are runtime-requested. No permission prompt fires at startup: `init()` passes `request*Permission: false`; `requestPermissions()` is called only when the user flips the master switch on in Settings, and a denied result shows a SnackBar with "Open settings" instead of looping the OS dialog.
- Quiet-hours filter lives in the service layer, not the UI: `NotificationSchedulingPolicy` (backed by `NotificationSettings`) gates on master/per-type toggles and shifts a fire time to the end of quiet hours at schedule time — never drops. Overnight ranges (22:00–07:00) are the norm; `start == end` means always on; start is inclusive, end exclusive; all arithmetic is tz-aware (`quietHoursEndAfter`) so a DST jump can't misfire.
- Payload convention: every notification carries a JSON `{"type","id"}` payload (`NotificationPayload`), with types `billReminder` / `budgetAlert` / `digest` / `recurringPosted` kept in sync with the four Android channels. Tap→route handling is Task 8; until then the tap handler is a debugPrint placeholder and a missing/unparseable payload means "open the dashboard".
- Channels are created at init with localized names/descriptions (English fallback only if a schedule somehow precedes any settings-screen visit). Notification ids and the actual bill/budget/digest schedulers land in Task 4; boot-time rescheduling (receivers already registered) also lands in Task 4.
