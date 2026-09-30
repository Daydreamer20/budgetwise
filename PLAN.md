# Budget Application (Flutter + Dart) — AI Coding Agent Development Plan

Version: 1.0
Purpose: A complete, phase-by-phase build plan designed to be executed by an AI coding agent (Claude Code, Cursor, Windsurf, Copilot Workspace, etc.). Each phase has concrete tasks, acceptance criteria, and test requirements so the agent can work autonomously with verifiable checkpoints.
Working title: BudgetWise (rename freely)

---

Table of Contents

1. How to Use This Plan with an AI Coding Agent
2. Product Overview
3. Tech Stack & Package Choices
4. Complete Feature Specification (Modules A–P)
5. Architecture & Project Structure
6. Data Model & Persistence Design
7. Navigation Map
8. Development Phases (0–10) with Tasks & Acceptance Criteria
9. AI Agent Execution Guide (rules, prompt templates, context files)
10. Testing Strategy
11. Global Definition of Done
12. Risks, Pitfalls & Decisions
13. Appendix: Default Category Seed List, Kickoff Prompt

---

1. How to Use This Plan with an AI Coding Agent

1. Paste the Global Instructions (Section 9.2) into the agent's system prompt / rules file (e.g. `.cursorrules`, `CLAUDE.md`) before starting.
2. Work phase by phase, task by task. Give the agent ONE task at a time using the Task Prompt Template (Section 9.3). Do not ask it to "build the whole app" in one prompt.
3. Require a green checkpoint after every task: `flutter analyze` clean + relevant tests passing + a git commit with a conventional message.
4. Maintain context files (`CONTEXT.md`, `DECISIONS.md`) so the agent always knows current progress and past decisions (Section 9.4).
5. Do not skip phases. Later phases assume earlier acceptance criteria are met. Phase 9 (cloud sync) is the only optional one.
6. Human review gates: after Phases 1, 2, 4, 6, and 10, a human should do a manual smoke test on a real device.

---

2. Product Overview

BudgetWise is an offline-first personal budget monitoring app for Android and iOS.

- Core loop: record a transaction in under 5 seconds → see budget impact instantly → get warned before overspending.
- Offline-first: all data lives on-device (SQLite via Drift). No account required. Cloud sync is an optional, deferred phase.
- Privacy-first: no third-party analytics by default; optional app lock and at-rest encryption.
- Platforms: Android + iOS (v1). Responsive layout so tablets work; web/desktop are out of scope for v1.
- Localization: English first, fully i18n-ready (ARB files), RTL-safe layouts.

2.1 Goals
- Frictionless income/expense/transfer tracking across multiple accounts and currencies.
- Category & envelope budgeting with pacing, rollover, and proactive threshold alerts.
- Clear analytics: where money goes, trends, cash flow, net worth.
- Bills, subscriptions, savings goals, and debt tracking in one place.
- Data ownership: full import/export and encrypted local backups.

2.2 Non-goals for v1
- Automatic bank sync / open banking (Plaid etc.) — CSV import is the v1 substitute.
- Investment portfolio tracking beyond a manual balance account.
- Business features (invoicing, taxes, multi-user books).

---

3. Tech Stack & Package Choices

Concern	Choice	Why
Framework	Flutter 3.x stable, Dart 3.x	Single codebase, Material 3
State management	`flutter_riverpod` + `riverpod_annotation` (codegen)	Compile-safe DI + state, testable, no BuildContext coupling
Local database	`drift` (SQLite)	Type-safe SQL, streams for reactive UI, migrations
Encryption at rest (optional toggle)	`sqlcipher_flutter_libs` via Drift encrypted executor	AES-256 DB encryption
Routing	`go_router`	Declarative, deep-link ready
Models	`freezed`, `json_serializable`	Immutable entities, sealed classes for UI states
Charts	`fl_chart`	Pie/bar/line, well maintained
Notifications	`flutter_local_notifications` + `timezone`	Scheduled local reminders
Biometrics / lock	`local_auth`, `flutter_secure_storage`	PIN + fingerprint/face unlock
Files & sharing	`file_picker`, `path_provider`, `share_plus`, `csv`, `pdf`, `printing`	Import/export, PDF reports, backups
Receipt OCR (AI module)	`google_mlkit_text_recognition` + `image_picker`	On-device, free, no API key
Localization	`intl`, `flutter_localizations`, ARB files	Currency/date/number formats
Settings	`shared_preferences` (+ Drift for structured settings)	Simple flags
IDs / utils	`uuid`, `collection`, `equatable`	—
Logging	`talker_flutter` (debug builds only)	In-app log viewer for debugging
Linting	`very_good_analysis` (or `flutter_lints` + custom rules)	Strict, consistent code
Testing	`flutter_test`, `mocktail`, `golden_toolkit`, `integration_test`	Unit → widget → golden → E2E
CI	GitHub Actions: format check, analyze, test, build APK	Green-main discipline

Hard rules for the agent:
- Money is ALWAYS stored as integer minor units (cents) + ISO currency code. Never `double`. Provide a `Money` value type and use it everywhere.
- All user-facing strings go through localization (no hardcoded strings in UI).
- No new package may be added without noting it in `DECISIONS.md`.

---

4. Complete Feature Specification

Priority tags: P0 = must-have (core value), P1 = should-have (v1), P2 = nice-to-have (post-v1 / if time allows).

Module A — Onboarding & Settings
- A1 (P0) First-run onboarding carousel (3–4 screens: track, budget, alerts, privacy).
- A2 (P0) Setup wizard: base currency, month start day, first account, category preset selection.
- A3 (P0) Settings: profile name, base currency, locale, first day of week, month start day, number format override.
- A4 (P0) Theme settings: light / dark / system, Material You dynamic color toggle, seed color picker.
- A5 (P1) Category manager and tag manager screens.
- A6 (P1) Notification preferences (per type, quiet hours).
- A7 (P1) Security settings (lock on/off, auto-lock timer).
- A8 (P1) About page: version, open-source licenses, privacy policy link.
- A9 (P0) Danger zone: erase all data with double confirmation.

Module B — Accounts & Wallets
- B1 (P0) Account CRUD with types: cash, bank/checking, savings, credit card, e-wallet, investment (manual), loan.
- B2 (P0) Opening balance + as-of date; current balance = opening + sum(transactions).
- B3 (P0) Per-account currency; per-account color/icon; reorder; archive/hide.
- B4 (P0) Transfers between accounts, incl. cross-currency (exchange rate field) and transfer fee.
- B5 (P1) Credit card extras: credit limit, statement/billing day, payment due day, utilization indicator.
- B6 (P1) Net worth card (sum of accounts converted to base currency).
- B7 (P1) Per-account filter applied app-wide (reports, budgets, transactions).
- B8 (P2) Account reconciliation flow (mark transactions as cleared up to a statement balance).

Module C — Transactions
- C1 (P0) Quick-add sheet: amount-first custom keypad, type switcher (expense/income/transfer), account, category, date/time, note, save in <5s.
- C2 (P0) Full fields: payee/merchant, tags, attachments, recurring link.
- C3 (P0) Edit, delete (with undo snackbar), duplicate.
- C4 (P1) Split transaction across multiple categories with remainder validation.
- C5 (P1) Receipt attachments: camera or gallery, view full-screen, stored in app documents dir.
- C6 (P1) Refund/reimbursement flag linked to the original transaction (excluded correctly from budget math).
- C7 (P0) Transaction list: grouped by day, sticky month headers, running totals; infinite scroll (paginated).
- C8 (P1) Search & filters: text, amount range, date range, category, account, tag, type, has-attachment; saved filter presets.
- C9 (P1) Swipe actions (edit / duplicate / delete) and bulk select (delete, recategorize, retag, export selection).
- C10 (P2) Trash (soft delete) with 30-day purge.

Module D — Categories
- D1 (P0) Two-level hierarchy (parent → subcategory), income vs expense kinds.
- D2 (P0) Icon + color per category; icon picker from a bundled set.
- D3 (P0) Default category packs seeded on first run (see Appendix A); fully editable.
- D4 (P1) Archive, merge (reassign all transactions), per-category monthly total on the list.
- D5 (P1) Keyword rules: "if note/payee contains X → category Y" with priority ordering; powers auto-categorization.
- D6 (P1) Uncategorized queue with bulk-fix flow.

Module E — Budgets (core differentiator)
- E1 (P0) Budget CRUD: scope = overall / single category / group of categories; amount; period = weekly / monthly / custom date range.
- E2 (P0) Progress engine: spent / remaining / % used / days elapsed / days left; recomputed reactively from transaction streams.
- E3 (P0) Pacing: "safe to spend per day" = remaining ÷ days left; ahead/behind indicator.
- E4 (P1) Rollover: carry leftover or overspend into next period, toggle per budget.
- E5 (P1) Alerts at configurable thresholds (default 50/80/100%), fired as local notifications.
- E6 (P1) Budget templates: copy last period's budgets to the new period in one tap.
- E7 (P1) One-time budgets (trip, event) with explicit date range.
- E8 (P2) Envelope mode: allocate income into envelopes, move money between envelopes, "available to assign" figure.
- E9 (P1) End-of-period forecast: projected spend based on current daily pace.
- E10 (P0) Budgets screen (list with progress bars) + dashboard budget card; history of past periods.

Module F — Bills & Recurring Transactions
- F1 (P0) Recurring rules: daily / weekly / biweekly / monthly / yearly / custom interval; optional end date or occurrence count.
- F2 (P0) Auto-post mode (creates transaction silently at due time) or ask-first mode (notification → confirm/edit).
- F3 (P0) Catch-up: on app open, generate any missed occurrences.
- F4 (P1) Bill reminders X days before due (configurable per bill).
- F5 (P1) Upcoming bills view (next 30 days), overdue highlighting, "mark paid" linking a transaction.
- F6 (P1) Subscriptions view: list of recurring expenses with monthly + yearly equivalent cost, total burn.
- F7 (P2) Variable-amount recurring (prompt for amount each time).

Module G — Goals, Savings & Debts
- G1 (P1) Savings goals: name, target amount, optional target date, linked account, icon/color.
- G2 (P1) Contributions/withdrawals, optionally linked to real transactions; progress ring.
- G3 (P1) On-track projection: required monthly saving vs actual pace.
- G4 (P1) Milestone notifications (25/50/75/100%).
- G5 (P1) Person debts: lent / borrowed, counterparty, due date, partial payments, history.
- G6 (P2) Loan ledger: principal, simple interest, payoff schedule; snowball vs avalanche comparison table.

Module H — Dashboard, Reports & Analytics
- H1 (P0) Dashboard: current-period summary card (income / expense / net), budget overview, recent transactions, upcoming bills, goal progress.
- H2 (P0) Spending by category (donut) and income vs expense (bar) for a selectable period.
- H3 (P1) Daily spending line/bar, cumulative spend vs budget line, net worth trend, cash-flow by month.
- H4 (P1) Top payees, category trend across months, per-account breakdown.
- H5 (P1) Calendar heatmap of spending intensity.
- H6 (P1) Period comparison: month-over-month, year-over-year, custom range vs previous.
- H7 (P1) Insights strip: average daily spend, biggest expense, most-used category, busiest day.
- H8 (P1) Export any report as PDF or CSV; per-account statement with running balance.

Module I — Calendar & Alternative Views
- I1 (P1) Month calendar: per-day totals, transaction dots, tap → day detail sheet.
- I2 (P2) Payee view: aggregate all transactions per merchant.
- I3 (P1) Timeline vs grouped-list toggle on the transactions screen.

Module J — Notifications & Reminders
- J1 (P0) Budget threshold alerts (from E5).
- J2 (P0) Bill due reminders (from F4), exact scheduling with timezone correctness.
- J3 (P1) Daily/weekly digest ("yesterday you spent X; budget Y remaining") — user-configurable time.
- J4 (P1) Goal milestones (G4), recurring-posted notices (F2).
- J5 (P2) Unusual-spend alert (heuristic: >2× category daily average).
- J6 (P1) Global toggles per notification type + quiet hours. Android 13+ runtime permission flow.

Module K — Data Management
- K1 (P1) CSV import wizard: pick file → map columns → set date format, delimiter, decimal separator, sign convention → preview → import; duplicate detection (hash of date+amount+account+note).
- K2 (P1) CSV export of filtered transactions; XLSX optional.
- K3 (P1) Full backup: single file (DB + attachments, optionally AES-encrypted with user password) → save/share; restore with validation.
- K4 (P1) Scheduled auto-backup to a user-chosen folder (weekly), keep last N.
- K5 (P0, dev) Demo-data seeder + "explore with demo data" sandbox mode for onboarding screenshots/tests.

Module L — Security & Privacy
- L1 (P1) App lock: PIN (with secure-storage hash) and/or biometrics; auto-lock timer (immediate / 1 / 5 / 15 min); lock on app switch (app-switcher privacy blur).
- L2 (P1) Privacy mode: one-tap hide of all amounts (•••) — quick toggle on dashboard.
- L3 (P2) SQLCipher at-rest encryption toggle (migrates DB on enable/disable).
- L4 (P0) No analytics/tracking SDKs; crash reporting strictly opt-in.

Module M — Multi-Currency & Localization
- M1 (P0) Base currency + per-account/per-transaction currency; amounts shown in original + converted.
- M2 (P1) Exchange-rate table: manual entry; optional pluggable online provider (cached daily, feature-flagged).
- M3 (P0) Full i18n via ARB; locale-aware dates/numbers with manual overrides; RTL-safe layout.

Module N — AI-Powered Features (isolated `features/ai`, all feature-flagged)
- N1 (P1) Receipt scan: camera → on-device OCR (ML Kit) → prefill amount, date, merchant guess → user confirms.
- N2 (P1) Auto-categorization: keyword rules (D5) first; then learn from user corrections (local frequency model).
- N3 (P1) Natural-language quick add: "coffee 4.50 at Starbucks yesterday" → parsed draft transaction.
- N4 (P2) Smart insights: anomaly detection, "30% more on food this week", template-generated monthly summary (fully offline).
- N5 (P2) Optional chat assistant: ONLY if the user configures their own remote LLM endpoint/key; otherwise a local FAQ/rules assistant. Never send data without explicit consent.

Module O — System Integration
- O1 (P2) Home-screen widgets (Android/iOS): remaining budget this month + quick-add shortcut.
- O2 (P2) App icon quick actions ("Add expense").
- O3 (P2) Android share-sheet target: receiving text creates a draft transaction.

Module P — UX, Accessibility & Polish
- P1 (P0) Material 3, dark/light, dynamic color; consistent spacing/typography tokens.
- P2 (P1) Responsive: phone, tablet two-pane, landscape charts; foldable-safe.
- P3 (P1) Accessibility: semantic labels, 200% text-scale sanity, color-blind-safe chart palette option, minimum touch targets.
- P4 (P1) Haptics on key actions; skeleton loaders; friendly empty states with CTAs.
- P5 (P2) In-app feature discovery tips (shown once, dismissible).

---

5. Architecture & Project Structure

Pattern: Clean Architecture, feature-first, with Riverpod as the composition root.

5.1 Layers and dependency rules

```
presentation  →  application  →  domain  ←  data
```

- domain — pure Dart: entities, value objects (`Money`, `DateRange`), repository interfaces, failure types. No Flutter, no Drift imports.
- application — use cases / services orchestrating repositories (e.g. `AddTransaction`, `ComputeBudgetProgress`). Pure Dart + Riverpod providers allowed.
- data — Drift tables/DAOs, datasource impls, repository implementations, DTO↔entity mappers.
- presentation — screens, widgets, Riverpod controllers/notifiers, view states (freezed sealed classes).

Rules for the agent:
1. Inner layers never import outer layers. `domain/` and `application/` must compile without Flutter (they should be unit-testable with plain `dart test`).
2. UI reads data ONLY via providers exposing streams/futures from use cases — never queries the DB directly.
3. All repo methods return `Result<T, Failure>` (sealed) or throw domain failures mapped at the UI boundary — pick one approach in Phase 0 and stay consistent.
4. Reactive by default: lists and balances are Drift `watch()` streams end-to-end, so every screen updates itself.

5.2 Folder structure

```
lib/
  main.dart                    # bootstrap: Drift, Riverpod scope, notifications, lock
  app/
    app.dart                   # MaterialApp.router, theme, locale
    router.dart                # go_router config + redirect (lock/onboarding)
    theme.dart                 # ColorScheme, TextTheme, components
    providers.dart             # global providers wiring
  core/
    constants/                 # spacing, durations, asset paths
    error/                     # Failure hierarchy, Result type
    money/                     # Money value type, currency registry, formatters
    utils/                     # date utils (period math), id gen, hashing
    extensions/                # small, reviewed extensions only
  features/
    accounts/    {domain/, data/, application/, presentation/}
    transactions/{domain/, data/, application/, presentation/}
    categories/  {domain/, data/, application/, presentation/}
    budgets/     {domain/, data/, application/, presentation/}
    recurring/   {domain/, data/, application/, presentation/}
    goals/       {domain/, data/, application/, presentation/}
    debts/       {domain/, data/, application/, presentation/}
    reports/     {domain/, data/, application/, presentation/}
    dashboard/   {application/, presentation/}   # composes other features
    calendar/    {application/, presentation/}
    settings/    {domain/, data/, application/, presentation/}
    security/    {domain/, data/, application/, presentation/}
    backup/      {domain/, data/, application/, presentation/}
    import_export/{domain/, data/, application/, presentation/}
    notifications/{data/, application/}          # scheduling service
    ai/          {domain/, data/, application/, presentation/}  # flags-gated
    onboarding/  {presentation/, application/}
  l10n/                        # ARB files
test/                          # mirrors lib/
integration_test/              # E2E flows
CONTEXT.md                     # agent-maintained progress file
DECISIONS.md                   # architecture/ADR log
```

5.3 Cross-cutting patterns
- One notifier per screen, freezed view-state (`Loading/Data/Error` or feature-specific sealed states).
- Period math in ONE place: `core/utils/periods.dart` — month-start-day aware periods, weekly, custom. Budgets, reports, dashboard all consume it (this prevents the classic "budget month ≠ report month" bug).
- Balance computation: derived, never stored (except cached with invalidation if profiling proves a need).
- Attachments: files in `getApplicationDocumentsDirectory()/attachments/`, DB stores relative paths only.

---

6. Data Model & Persistence Design

Drift tables (all have `id TEXT` UUID PK, `createdAt`, `updatedAt`; money as `INTEGER` minor units + `currencyCode TEXT`).

Table	Key fields	Notes
`accounts`	name, type(enum), currencyCode, openingBalanceMinor, openingDate, creditLimitMinor?, billingDay?, dueDay?, color, icon, isArchived, sortOrder	loan accounts carry negative balances naturally
`categories`	parentId?, name, kind(income/expense), icon, color, isArchived, sortOrder	two levels enforced in use case, not DB
`transactions`	type(expense/income/transfer), amountMinor, currencyCode, accountId, toAccountId?, categoryId?, payee?, note?, occurredAt, exchangeRate?, transferFeeMinor?, recurringRuleId?, splitParentId?, refundOfId?, deletedAt?	transfer = one row linking two accounts; splits share `splitParentId`
`tags` / `transaction_tags`	name / (transactionId, tagId)	many-to-many
`attachments`	transactionId, relativePath, mimeType, ocrText?	OCR text cached for N1
`budgets`	name?, scope(overall/category/group), amountMinor, currencyCode, periodType(weekly/monthly/custom), anchorStartDate, customDays?, rolloverEnabled, alertThresholdsJson, isActive	group scope via `budget_categories` link table
`recurring_rules`	type, amountMinor?, isVariableAmount, accountId, toAccountId?, categoryId?, payee?, note?, frequency, interval, nextRunAt, endsAt?, occurrencesLeft?, autoPost, remindDaysBefore	schedule fields consumed by pure `ScheduleGenerator`
`goals`	name, targetMinor, targetDate?, accountId?, icon, color, isArchived
`goal_contributions`	goalId, amountMinor (±), date, note?, transactionId?
`debts`	counterparty, direction(lent/borrowed), principalMinor, interestRatePct?, dueDate?, status(open/closed)
`debt_payments`	debtId, amountMinor, date, note?, transactionId?
`category_rules`	keyword, categoryId, priority, matchField(payee/note/any)
`exchange_rates`	baseCode, quoteCode, rateText, fetchedAt	rate stored as decimal string, parsed to rational — never double
`settings`	key TEXT PK, valueText	structured settings via typed wrapper
`app_meta`	schemaVersion, seededDefaults, installId

Migration discipline: every schema change bumps Drift `schemaVersion` with a tested `MigrationStrategy`; add a DAO-level migration test seeding v(N−1) data. This is a hard requirement in the Definition of Done.

---

7. Navigation Map (go_router)

```
/lock                       (security gate; redirect wrapper)
/onboarding
/setup                      (wizard)
/                           (dashboard shell: bottom nav)
  /transactions             list + filters
  /transactions/new         quick-add
  /transactions/:id         detail/edit
  /budgets                  list
  /budgets/:id              detail (history, edit)
  /bills                    upcoming + recurring rules
  /goals                    goals + debts tabs
  /reports                  chart hub (+ sub-routes per report)
  /calendar
  /accounts                 list, /accounts/:id detail+statement
  /settings
    /settings/categories    /settings/tags
    /settings/security      /settings/notifications
    /settings/backup        /settings/import
    /settings/about
```

Bottom nav (5): Dashboard · Transactions · (＋ quick-add, center) · Budgets · Reports. Everything else reachable via settings/app bars. The center ＋ opens the quick-add sheet modally from anywhere.

---

8. Development Phases

Effort estimates assume an AI agent with human review gates, not calendar days. Every phase ends with: `flutter analyze` clean, all tests green, git commit(s), CONTEXT.md updated.

Phase 0 — Foundation & Tooling
Goal: a runnable, lint-clean app shell the agent can build on safely.

Tasks:
1. `flutter create` (org identifier set), pin Flutter/Dart versions in README; add all Phase-0 packages (riverpod, drift, go_router, freezed, intl).
2. Strict `analysis_options.yaml` (very_good_analysis), `dart format` config, git hooks optional.
3. Folder skeleton per Section 5.2; `CONTEXT.md`, `DECISIONS.md` created.
4. Theme: Material 3 light/dark from seed color + dynamic color support; typography and spacing tokens.
5. go_router shell with bottom-nav placeholder screens; redirect hook stub for lock/onboarding.
6. Drift database class + codegen pipeline (`build_runner` watch instructions in README); first migration = `app_meta` + `settings`.
7. `Money` value type + currency registry (ISO 4217 subset) + formatters, with property-style unit tests (rounding, negative, zero, large values).
8. `core/utils/periods.dart`: period math (monthly with configurable start day, weekly, custom) — fully unit-tested edge cases (month boundaries, Feb, DST).
9. GitHub Actions CI: format → analyze → test → build APK (debug).
10. Localization wiring (ARB, `en` only for now) + a lint that forbids hardcoded strings in `presentation/`.

Acceptance criteria:
- App builds and runs on Android + iOS simulators; 5 placeholder tabs navigate.
- `flutter analyze` zero issues; `flutter test` green (Money + periods suites ≥ 40 tests).
- CI green on main. CONTEXT.md lists decisions made.

Phase 1 — Core Ledger MVP
Goal: user can create accounts and record/view/edit transactions; balances are always correct. (Implements A2 partial, B1–B4, C1–C3, C7, D1–D3.)

Tasks:
1. Drift tables + DAOs: accounts, categories, transactions, settings; migration v1→v2; DAO stream tests on in-memory DB.
2. Seed default categories (Appendix A) on first launch; seed "Cash" account option in setup wizard.
3. Accounts feature: CRUD screens, archive, reorder; balance use case (`opening + Σtransactions`), unit-tested incl. transfers and fees.
4. Transactions feature: quick-add sheet (custom amount keypad, type switcher, account/category pickers, date, note); edit/delete/duplicate with undo.
5. Transfers: same-currency and cross-currency (rate input), fee field; atomic two-balance update in one DB transaction — unit test atomicity.
6. Transaction list: day-grouped, paginated, reactive stream; month header with per-month totals.
7. Dashboard v1: current-period income/expense/net card + recent transactions; empty states.
8. Setup wizard v1: currency, month-start day, first account, category pack choice.
9. Widget tests: add-expense happy path; edit updates list + balance; delete + undo.

Acceptance criteria:
- Record income/expense/transfer in <5 seconds from cold screen; all lists update instantly without restart.
- Balance math passes a fuzz test: 10k random operations (add/edit/delete/transfer) — derived balance equals an independent recomputation every time.
- Editing/deleting any historical transaction correctly re-derives balances and period totals.

Human review gate: install on a device, use it for a day of real expenses.

Phase 2 — Budgets Engine
Goal: the "budget monitoring" core. (Implements E1–E7, E9, E10, J1 partially.)

Tasks:
1. Drift tables: budgets, budget_categories; use cases: CRUD, copy-last-period.
2. `BudgetProgressCalculator` (pure, domain): spent/remaining/%/days/pacing/projection, rollover carry-in. Unit tests: boundary days, rollover chains of 3+ periods, overspend >100%, weekly budgets, month-start-day ≠ 1, custom ranges, leap years.
3. Budgets screen: active list with animated progress bars, color states (on-track/warning/over), per-budget detail with period history.
4. Dashboard budget card: top 3 budgets by risk + "safe to spend today".
5. Threshold evaluation service: on transaction stream change, compute crossed thresholds → emit events (notification wiring lands in Phase 4; for now in-app banner).
6. One-time budgets with explicit ranges; budget templates (copy previous period).
7. Budget vs Actual report v1 (table): per category, per period, with variance.
8. Widget tests: create budget → add transactions → progress updates live; over-budget visual state.

Acceptance criteria:
- Every number on the budgets screen matches a golden SQL aggregate on seeded data (DAO test).
- Rollover math provably correct across 12 simulated months (unit test).
- 10k-transaction fuzz: progress calculator output equals brute-force recomputation.

Human review gate.

Phase 3 — Reports & Analytics
Goal: insight. (Implements H1–H8, I1, I3, M1 display rules.)

Tasks:
1. Reports repository: aggregated queries (by category/day/account/payee) with composite filters; DAO tests on seeded dataset; add DB indexes, verify query plans.
2. Charts with fl_chart: donut (category), grouped bar (income vs expense), line (daily spend), cumulative-vs-budget overlay, net-worth trend (requires per-day balance reconstruction util — unit test it).
3. Period picker (preset ranges + custom) shared across reports; period comparison (MoM/YoY).
4. Insights strip: avg daily spend, biggest expense, top category, busiest day — pure functions, unit-tested.
5. Calendar screen with heatmap + day sheet.
6. PDF export of a report (charts rendered to images off-screen); CSV export of filtered rows.
7. Privacy-mode (L2) global amount-masking toggle wired through a `MoneyText` widget used everywhere.
8. Golden tests: dashboard, budgets, reports in light/dark/tablet sizes.

Acceptance criteria:
- Every chart figure traceable to a DAO aggregate test; no chart computes its own math (widgets receive pre-aggregated view models).
- Golden suite stable in CI (fixed fonts/clock).
- PDF opens, matches on-screen numbers.

Phase 4 — Bills, Recurring & Notifications
Goal: the app anticipates money events. (Implements F1–F6, J1–J4, J6.)

Tasks:
1. Drift: recurring_rules; pure `ScheduleGenerator` (frequency × interval, nextRunAt, catch-up) — heavy unit tests: DST transitions, Feb 29, month-end (31st → Feb clamp), interval>1, end conditions.
2. Recurring engine: on app start/resume, generate due occurrences (auto-post) or surface pending confirmations (ask-first); idempotent (unique constraint per rule+due date) — test double-open race.
3. Notifications service: init, timezone setup, Android 13+/iOS permission flows, exact alarms; schedule/cancel API; quiet-hours filter.
4. Bill reminders X days before; budget threshold alerts wired (from Phase 2 events); digest notification (daily/weekly at chosen time); recurring-posted notices.
5. Upcoming bills screen (30 days) + overdue state + "mark paid" linking a transaction.
6. Subscriptions view with monthly/yearly burn totals.
7. iOS scheduled-notification limit handling (rolling reschedule of the next N) — document in DECISIONS.md.
8. Tests: scheduling with a fake clock; notification payload → deep link to the right screen (integration test with mocked plugin).

Acceptance criteria:
- With device clock moved forward, catch-up creates exactly the missed occurrences, once.
- Reminder fires at the correct local time across a timezone change (documented manual test).
- Tapping any notification lands on the correct entity screen.

Human review gate (notifications are device-sensitive).

Phase 5 — Goals & Debts
Goal: forward-looking money. (Implements G1–G5, J4.)

Tasks:
1. Drift: goals, goal_contributions, debts, debt_payments.
2. Goals: CRUD, contribute/withdraw (optional link to a real transaction), progress ring, on-track projection (pure function, tested), milestone events → notifications.
3. Debts: lent/borrowed ledger, partial payments, close/reopen, summary card on dashboard.
4. Monthly net-savings-rate metric added to reports.
5. Widget tests for the goal lifecycle; unit tests for projection math.

Acceptance criteria: goal with linked transactions stays consistent if the linked transaction is edited/deleted (link detaches gracefully — tested).

Phase 6 — Data Management
Goal: data ownership. (Implements K1–K5, B7 global filters if deferred.)

Tasks:
1. CSV import wizard: column mapping, date format, delimiter, decimal/thousands, sign conventions, account target; row-level preview + error report; duplicate detection via content hash (with "review duplicates" step). Parser is pure Dart — table-driven tests with fixture files (varied banks' formats, CRLF, quoted commas, encodings).
2. CSV export of current filter; account statement PDF with running balance.
3. Backup: zip(DB + attachments) → optional AES (password, PBKDF2) → share/save; restore with schema-version check + pre-restore safety snapshot. Roundtrip integration test incl. attachments and an encrypted variant.
4. Auto-backup scheduler (weekly, keep-last-N) using the notification service's scheduler.
5. Demo-data seeder (deterministic, realistic: 6 months, 4 accounts, budgets, bills) + "explore demo data" mode that runs on a separate DB file.

Acceptance criteria:
- Import → export → re-import roundtrip is lossless for a fixture dataset (test).
- Restore on a fresh install reproduces balances byte-identically (integration test).
- Corrupted/password-wrong backups fail gracefully with a clear error (no partial state — restore is transactional).

Human review gate.

Phase 7 — Security, Theming & Polish
Goal: trust + delight. (Implements L1–L4, A1–A9 completeness, P1–P4.)

Tasks:
1. App lock: PIN (PBKDF2 hash in secure storage) + biometrics via local_auth; auto-lock timer; app-switcher blur; router-level lock gate; "forgot PIN" = wipe-data escape hatch (documented).
2. Optional SQLCipher migration on enable/disable (transactional, with rollback) — flagged P2, can slip to v1.1.
3. Settings completeness: theme/dynamic color/seed color; locale + number format overrides; month-start day; notification prefs UI; about/licenses.
4. Accessibility pass: semantics, text-scale 200% sanity on key screens, color-blind-safe chart palette option, touch targets ≥48dp.
5. Tablet/foldable two-pane layouts for transactions and reports; landscape charts.
6. Haptics, skeleton loaders, polished empty states; feature-discovery tips (once-only).
7. Performance pass: list pagination audit, image thumbnails for attachments, cold-start measurement (<2s to interactive on mid-range Android — record in CONTEXT.md).

Acceptance criteria: locked app reveals nothing via recents, deep links, or notifications (content hidden in notification bodies when locked — tested).

Phase 8 — AI Features (feature-flagged)
Goal: speed + insight. (Implements N1–N4; N5 optional.)

Tasks:
1. Receipt scan: image_picker → ML Kit OCR → extraction heuristics (total-line detection, date formats, currency symbols) → prefill quick-add sheet for user confirmation. Heuristics unit-tested against a fixture corpus of receipt texts; measure accuracy, record in CONTEXT.md.
2. Auto-categorization: apply keyword rules on save; on user correction, bump local frequency model; suggest category in quick-add after 3 corrections. Tested with fixture payee lists.
3. NL quick-add: deterministic parser (amount, date words like "yesterday/last Friday", merchant after "at", category via rules) — grammar-based, fully offline; unit-test the grammar.
4. Insights v2: anomaly detection (spend >2σ vs category baseline), template-based monthly summary text.
5. (Optional N5) Remote LLM chat behind explicit opt-in + own API key; privacy warning; disabled by default.

Acceptance criteria: every AI feature degrades gracefully (OCR failure → manual entry unchanged); all AI processing is on-device by default; flags listed in settings with clear descriptions.

Phase 9 — (OPTIONAL) Cloud Sync
Goal: multi-device, still privacy-respecting. Deferred until v1 is stable.

Tasks (sketch — write a separate detailed plan before starting):
1. Choose backend (Supabase or Firebase) — record in DECISIONS.md.
2. Auth (email/anonymous), per-user data isolation, row-level security.
3. Sync strategy: last-write-wins with deviceId + updatedAt, tombstones for deletes, attachments via object storage.
4. Optional E2E encryption layer (keys never leave devices).
5. Conflict and offline-queue integration tests with a local backend container.

Phase 10 — Hardening & Release
Goal: shippable.

Tasks:
1. Full regression: unit/widget/golden/integration suites green; coverage report (targets in Section 10).
2. Migration drill: install v1.0 build, fill data, upgrade to current build, verify (scripted with seeded DBs per schema version).
3. Error UX audit: every Failure has a user-meaningful message; crash reporting opt-in wired (e.g. Crashlytics, default OFF).
4. Store assets: adaptive icon, screenshots (generated from demo-data mode), feature graphic, store listing text, privacy policy page.
5. Release builds: Android App Bundle (signed, R8/ProGuard rules for Drift/ML Kit verified), iOS archive (bitcode/dsyms as applicable); version code automation in CI.
6. `CHANGELOG.md` from conventional commits; tag v1.0.0.

Acceptance criteria: release build passes a scripted 20-step smoke test on physical low-end Android + an iPhone; zero analyzer warnings; CI publishes artifacts.

---

9. AI Agent Execution Guide

9.1 Working agreement (rules the agent must follow)
1. One task per prompt. Never start the next task until the current one meets its acceptance criteria.
2. After every task: run `dart format`, `flutter analyze`, `flutter test` — all must pass. Then commit with a conventional message (`feat(budgets): rollover calculation`).
3. Never weaken lint rules, skip tests, or comment out failing code to make checks pass. If stuck, stop and report options.
4. Never add a dependency without logging it in `DECISIONS.md` (what + why).
5. Money math only via the `Money` type; dates/periods only via `core/utils/periods.dart`.
6. Database schema changes require: migration + migration test + CONTEXT.md note.
7. Keep `CONTEXT.md` current: after each task, update "Done / In progress / Next / Known issues".

9.2 Global instructions block (paste into CLAUDE.md / .cursorrules / agent system prompt)

```
You are building "BudgetWise", an offline-first Flutter budget app.
Architecture: Clean Architecture, feature-first (see docs). Layers:
presentation → application → domain ← data. Inner layers never import outer.
State: Riverpod (codegen). DB: Drift. Router: go_router. Models: freezed.
Hard rules:
- Money = integer minor units + ISO code via the Money type. Never double.
- All period/date logic lives in core/utils/periods.dart — reuse it.
- UI reads data only via Riverpod providers/use cases, never direct SQL.
- No hardcoded user-facing strings (use ARB localization).
- Every feature gets unit tests for domain logic and widget tests for flows.
- After each change: dart format, flutter analyze, flutter test must pass.
- Commit conventionally after each completed task; update CONTEXT.md.
Style: small composable widgets; sealed freezed view states; no print();
errors modeled as Failures, mapped to friendly messages at the UI boundary.
```

9.3 Task prompt template (one per task)

```
Context: Read CONTEXT.md, DECISIONS.md, and the relevant section of
Budget_App_AI_Coding_Agent_Plan.md (Phase X, Task Y).
Task: <exact task text from the plan>.
Constraints: follow global rules; touch only files relevant to this task;
write/extend tests per the plan's testing strategy.
Acceptance: <paste the acceptance criteria for this task>.
When done: run format/analyze/test, update CONTEXT.md, commit
with message "<conventional message>", then report a 5-line summary
(what changed, tests added, anything deferred).
```

9.4 Context files the agent maintains
- CONTEXT.md — Done / In Progress / Next / Known Issues / key file map. Regenerated if it drifts.
- DECISIONS.md — ADR-lite log: date, decision, alternatives, reason (e.g. "Riverpod over Bloc", "SQLCipher deferred to v1.1").
- These two files are the agent's long-term memory; they are read at the start of every session.

9.5 Human review checklist (per review gate)
- Acceptance criteria of the phase demonstrably met on a real device.
- Test suite passes locally, not only in CI.
- CONTEXT.md and DECISIONS.md are accurate.
- No unreviewed dependency additions; `flutter pub outdated` snapshot recorded.
- UI matches Material 3 theming in both dark and light.

---

10. Testing Strategy

Layer	What	Tools	Coverage target
Unit (pure Dart)	Money, period math, budget calculator, schedule generator, CSV parser, OCR heuristics, insights	`test` / `flutter_test`	≥90% of `domain/`, `application/`, `core/`
Unit (pure Dart)	Money, period math, budget calculator, schedule generator, CSV parser, OCR heuristics, insights	`test` / `flutter_test`	≥90% of `domain/`, `application/`, `core/`
Data	Drift DAOs + migrations on in-memory/native SQLite	`drift_dev` test helpers	every DAO + every migration
Widget	key flows per feature (add txn, create budget, filters, lock screen) with fake repositories	`flutter_test`, `mocktail`	all P0/P1 screens
Golden	dashboard, budgets, reports, calendar — light/dark, phone/tablet	`golden_toolkit`	stable in CI with fixed clock/fonts
Integration	(1) onboarding → add txn → budget → report happy path; (2) backup → wipe → restore roundtrip; (3) notification deep links	`integration_test`	run on one Android + one iOS device before each release

Special testing notes for the agent:
- Money fuzz tests: random-operation sequences where derived balances are compared against an independent naive recomputation (Phases 1–2).
- Time tests: every date-dependent test injects a clock; never use `DateTime.now()` outside a single `Clock` provider.
- Fixture corpus: CSV files from varied bank formats and OCR text samples live in `test/fixtures/`.

---

11. Global Definition of Done (applies to every task)

1. `dart format .` produces no changes.
2. `flutter analyze` — zero issues at strict lint.
3. `flutter test` — all green, including new tests for the task.
4. No `print`, no `debugPrint` in committed code; no TODO without a linked issue in CONTEXT.md.
5. All new user-facing strings localized; all money displayed via `MoneyText`.
6. New DB schema → migration + migration test + CONTEXT.md entry.
7. Conventional-commit message; CONTEXT.md updated.
8. For UI changes: golden tests added/updated; dark mode verified.

---

12. Risks, Pitfalls & Decisions

Risk	Mitigation
Money rounding bugs (the #1 killer of budget apps)	Integer minor units only; conversions via stored decimal-string rates with explicit rounding mode; fuzz tests
Period math divergence (budget month vs report month disagree)	Single `periods.dart` source of truth, honoring the user's month-start-day
Android exact-alarm permission (Android 12+/13+/14+ differences)	Request flows tested per API level; graceful fallback to inexact + next-open catch-up
iOS 64 scheduled-notification cap	Rolling reschedule of nearest N notifications on each app open
Drift migration regressions destroying user data	Mandatory migration tests with seeded old-version DBs; pre-restore safety snapshot; auto-backup before any migration
SQLCipher build complexity/size	Feature-flagged, deferred to Phase 7 P2; can slip to v1 without it
OCR accuracy disappoints users	Always prefill-and-confirm, never auto-save; accuracy measured on fixture corpus and shown honestly in settings
Exchange-rate provider ToS/cost	Manual rates by default; online provider pluggable, feature-flagged, cached
Reactive stream rebuild storms	Selective providers (`select`), pagination, profile with DevTools in Phase 7
Agent context drift over a long build	CONTEXT.md + DECISIONS.md read at every session start; phases are self-contained

Deferred-on-purpose (do not let the agent start these in v1): automatic bank sync, investments beyond manual balances, multi-user/shared budgets, web/desktop targets.

---

13. Appendix

Appendix A — Default category seed list (income / expense)

Expense: Food & Dining (Groceries, Restaurants, Coffee), Transport (Fuel, Public Transit, Taxi, Parking), Housing (Rent/Mortgage, Utilities, Maintenance), Shopping (Clothing, Electronics, Home), Health (Pharmacy, Doctor, Fitness), Entertainment (Streaming, Games, Events), Education, Travel (Flights, Hotels), Personal Care, Kids & Family, Pets, Gifts & Donations, Insurance, Taxes & Fees, Subscriptions, Other.
Income: Salary, Freelance, Business, Investments, Gifts, Refunds, Other.

Appendix B — Kickoff prompt for the AI coding agent

```
Read CLAUDE.md (global rules), CONTEXT.md, DECISIONS.md, and
Budget_App_AI_Coding_Agent_Plan.md.
We are starting Phase 0. Execute Phase 0, Task 1 only, following the
task prompt template in Section 9.3. Stop after the task's acceptance
criteria are met, tests pass, and you've committed. Then summarize.
```

Appendix C — Suggested git branch strategy
`main` always green (CI-gated). One short-lived branch per task: `feat/phase2-rollover`. Squash-merge on green. Tags per phase: `phase-0`, …, `v1.0.0`.

---

End of plan. When requirements change, update this document first, then CONTEXT.md, then let the agent proceed.
