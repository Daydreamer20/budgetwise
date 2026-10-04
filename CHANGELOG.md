# Changelog

All notable changes to BudgetWise are documented here, following the
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/) spirit and
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

The project was built in phases (0–8, Phase 9 skipped per plan) and hardened in
Phase 10, with every commit conventional and every phase ending green:
`dart format` clean, `flutter analyze` zero issues, full `flutter test` suite
passing. Milestone commit hashes are given per phase.

## [1.0.0] — 2026-10-04

First public release: an offline-first personal budget app for Android and iOS.
All money math is exact (integer minor units, no floating point), all data lives
on-device by default (SQLite via Drift, schema v9), every user-facing string is
localized via ARB, and the release ships with 1780 automated tests green.

### Phase 0 — Foundation (`3584878` → `79498c5`)

Added:
- Flutter app scaffold (`com.daydreamer20.budgetwise`) with Riverpod, Drift,
  go_router, freezed, intl.
- Strict lint baseline (`very_good_analysis` + strict-casts/strict-inference/
  strict-raw-types).
- Material 3 light/dark theme seeded from deep green-teal, optional Android
  dynamic-color override, 4pt spacing tokens.
- go_router shell with 4 tabs (Dashboard, Transactions, Budgets, Reports) and a
  center quick-add button.
- Drift `AppDatabase` v1 (`app_meta`, `settings` key-value table) with
  migration strategy.
- English ARB localization with a test that fails the build on hardcoded UI
  strings.
- GitHub Actions CI: format → analyze → test, then a debug APK build.

### Phase 1 — Core Ledger MVP (`1817955` → `628e77e`)

Added:
- Schema v2: `accounts` (types, opening balance, credit-limit/billing/due,
  archive + reorder), `categories` (self-referencing tree), `transactions`
  (minor-unit amounts, dual-account transfers, decimal-string exchange rates,
  soft delete); tested v1→v2 migration.
- Default category pack (16 expense parents, 21 sub-categories, 7 income
  categories with icons/colors) seeded idempotently on first launch.
- Accounts list with net-worth header, add/edit/archive/reorder, and an exact
  `BigInt`-rational balance use case (fees, FX, transfers).
- Transactions: quick-add sheet with a custom amount keypad, type switcher,
  account/category pickers, date, note; detail sheet with edit, soft-delete
  with undo, and duplicate.
- Cross-currency transfers with rate input, fee field, and an atomic single-row
  `TransferService` use case.
- Day-grouped transaction list with daily nets, month-by-month pagination,
  per-currency month income/expense/net header.
- Dashboard v1: current-period card, 5 most recent transactions, empty states
  with CTAs.
- First-launch setup wizard: currency picker, month-start day (1–31), first
  account, category pack choice (standard/empty) — persisted without a schema
  change.

### Phase 2 — Budgets Engine (`34d03f2` → `b581b95`)

Added:
- Schema v3: `budgets` + `budget_categories`; monthly (month-start-day aware),
  weekly, and one-time (`custom`) period types; rollover with carry-in/out
  including negative carry; alert thresholds.
- Integer-only `BudgetProgressCalculator`: days elapsed/remaining, linear
  expected spend, run-rate projection, on-track/ahead/behind/over pacing —
  verified by a 12-month rollover simulation and a 10k-transaction fuzz test.
- Budgets screen with animated health-colored progress bars, validated editor
  sheet, per-budget detail with 6-period history; copy-to-next-period and
  use-as-template (with duplicate-copy blocking).
- Dashboard card: top-3 budgets by risk plus per-currency "safe to spend today".
- Threshold-crossing alerts with a dismissible in-app banner.
- Budget vs. actual report table with variance and % used.

### Phase 3 — Reports & Analytics (`8e228ea` → `6f92632`)

Added:
- Schema v4: five `transactions` indexes; SQL `GROUP BY` report aggregates
  (by category/day/account/payee/type) behind a composite filter.
- Five fl_chart cards: donut with shares, income-vs-expense bars, daily-spend
  line, cumulative-spend-vs-budget overlay, net-worth trend with exact per-day
  balance reconstruction.
- Shared period picker (8 presets + custom, month-start-day aware) with
  MoM/YoY comparison.
- Insights strip (avg daily spend, top category, busiest day, biggest expense),
  monthly net-savings-rate card, spending calendar with heatmap + day sheet.
- PDF report export (embedded Noto Sans subsets for the ₱ glyph, off-screen
  chart capture) and re-importable minor-unit CSV export.
- Global privacy mode: one-tap amount masking via `MoneyText` across every
  display.
- Golden tests for dashboard/budgets/reports (phone/tablet × light/dark,
  pinned fonts and clock).

### Phase 4 — Bills, Recurring & Notifications (`46579a4` → `03c477b`)

Added:
- Schema v5→v7: `recurring_rules` (daily/weekly/monthly/yearly, DST-safe
  calendar schedule generator, month-end clamping, catch-up), `dueDate` with a
  unique idempotency index, `recurring_skipped_occurrences`, and the
  `is_subscription` flag.
- Recurring engine: auto-post and ask-first modes, idempotent catch-up on app
  start/resume; recurring-posted notifications.
- Notification service: permissions flow, exact alarms, quiet-hours shifting,
  typed payload deep-links (bill/budget/digest/recurring), iOS 64-notification
  rolling window.
- Upcoming bills screen (30-day window, overdue state, mark-paid), bill
  reminders X days before, budget-threshold alerts wired, daily/weekly digest.
- Subscriptions view with monthly/yearly burn normalization.

### Phase 5 — Goals & Debts (`50baa68` → `cb9d4c6`)

Added:
- Schema v8: `goals`, `goal_contributions` (signed amounts; optional link to a
  real transaction that detaches gracefully on money-relevant edits),
  `debts`, `debt_payments`.
- Goals: CRUD, contribute/withdraw with validation, animated progress ring,
  on-track projection, milestone notifications (25/50/75/100%, fire once
  ever), dashboard top-goal card.
- Debts: lent/borrowed ledger, partial payments, close (with forgiven-remainder
  confirmation)/reopen, overdue tracking, dashboard outstanding summary.

### Phase 6 — Data Management (`ca8e5d6` → `7ea3420`)

Added:
- CSV import wizard: column mapping, date/delimiter/decimal/sign conventions,
  row preview + error report, content-hash duplicate detection with review.
- Account statement PDF with running balance; CSV export of the current
  transaction filter (privacy-mode-proof, re-importable).
- Full backup/restore (`.bwbackup`): plain ZIP or AES-256-GCM with
  PBKDF2-HMAC-SHA-256 (210k iterations), schema-version checks, pre-restore
  safety snapshot, transactional two-phase restore.
- Weekly auto-backup (unencrypted, keep-last-4) and a deterministic demo-data
  seeder with sandbox mode on a separate DB file.

### Phase 7 — Security, Theming & Polish (`1f721c3` → `9373af9`)

Added:
- App lock: PBKDF2-hashed PIN in secure storage, biometrics, auto-lock timer,
  app-switcher blur, router-level lock gate, forgot-PIN wipe escape hatch.
- Optional SQLCipher at-rest encryption with transactional migration + rollback.
- Settings consolidation (theme/dynamic color/seed color, locale + number
  format, month-start day, notifications, about/licenses).
- Accessibility pass (semantics, 200% text scale, color-blind-safe chart
  palette, 48dp touch targets), tablet/foldable two-pane layouts, haptics,
  skeleton loaders, polished empty states, one-time discovery tips.
- Fixed: Android build failure from the notifications plugin (core library
  desugaring).

### Phase 8 — AI Features, feature-flagged (`0554fa7` → `698b748`)

Added (all on-device by default, degrade gracefully):
- Receipt scanning with ML Kit OCR and extraction heuristics, prefill-only
  (never auto-saves).
- Auto-categorization: PH keyword rules plus a local frequency model that
  suggests after 3 corrections.
- Natural-language quick-add with a deterministic offline grammar parser.
- Smart insights: integer-only >2σ anomaly detection and a template monthly
  summary.
- Optional remote-LLM chat behind explicit opt-in (own endpoint + key in
  secure storage, offline FAQ fallback).

### Phase 10 — Hardening & Release (`a875e8f` → `bc09c82`)

Added:
- Full regression + coverage report: 1780/1780 green; coverage targets met
  (domain 93.19%, application 90.68%, core 95.59%; every DAO and all 8
  migrations tested); calendar golden tests.
- Scripted migration drill for all schema versions v1→v9 (genuine old-shape
  seeded DBs, hand-computed balance anchors, negative probe).
- Error UX audit: every Failure maps to a user-meaningful message; crash
  reporting is a local journal, opt-in, default OFF (no tracking SDKs).
- Store assets: hand-authored adaptive icon (incl. monochrome themed entry),
  feature graphic, store listing, privacy policy (in-app + `store/`).
- Release builds: signed AAB with explicit R8/ProGuard rules, signing from
  env/`key.properties`, iOS archive verified; CI builds the release AAB with
  `versionCode = git rev-list --count HEAD` and `versionName` from the pubspec.
- This changelog; release tag `v1.0.0`.

Notes:
- Phase 9 (cloud sync) was intentionally skipped per the plan; it remains
  optional.
- Human review gates (install on a real device, exercise real data) apply to
  earlier phases; the physical-device smoke test checklist for this release is
  `docs/smoke-test-v1.0.0.md`.
