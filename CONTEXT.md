# CONTEXT.md — BudgetWise agent working memory

Read this file (plus DECISIONS.md and PLAN.md) at the start of every session.

## Done

- **Phase 0, Task 1** (2026-09-30): `flutter create` with org `com.daydreamer20`, project name `budgetwise`, platforms android+ios. Phase-0 packages added (riverpod, drift, go_router, freezed, intl + codegen dev deps). Toolchain pinned in README (Flutter 3.47.5 stable, Dart 3.13.4). `flutter analyze` clean, `flutter test` green. Git repo initialized; initial commit on main.
- **Phase 0, Task 2** (2026-09-30): strict lint config via `very_good_analysis ^11.0.0` (with `strict-casts`/`strict-inference`/`strict-raw-types`, formatter page_width 80). Fixed all 12 template lint violations (docs, `const new()` constructor shorthand, required-param order, sorted pubspec deps, test file ordering/typing) instead of weakening rules. `dart format` clean, `flutter analyze` clean, `flutter test` green. Git hooks skipped as optional (CI in Task 9 will enforce checks).
- **Phase 0, Task 3** (2026-09-30): folder skeleton per PLAN.md §5.2 created (`lib/core/{config,database,utils,widgets,theme}`, `lib/features/{dashboard,accounts,transactions,budgets,bills,reports,settings,onboarding,security}`, `lib/l10n`), each with a `.gitkeep`. `lib/app.dart` deferred to Task 5 (router shell).
- **Phase 0, Task 4** (2026-09-30): Material 3 theme — `AppTheme.light()/dark()` seeded from deep green-teal `0xFF0B6E4F`, optional dynamic-color scheme override (Android 12+ via `dynamic_color`, wired in Task 5); `AppSpacing` 4pt-grid tokens; typography = default M3 type scale. Wired into `main.dart` (light/dark, system mode). 6 tests green (scheme brightness, dynamic override, 4pt grid).
- **Phase 0, Task 5** (2026-09-30): go_router shell — `lib/app.dart` (`BudgetWiseApp`: ProviderScope + DynamicColorBuilder + MaterialApp.router), `StatefulShellRoute` with 4 branches (Dashboard `/`, Transactions, Budgets, Reports) + center ＋ opening `QuickAddSheet` modally; redirect stub for lock/onboarding via stubbed Riverpod providers (real logic in Phases 7–8). Placeholder screens per feature. 6 router tests (tab navigation, sheet, redirects, index mapping). Note: `dynamic_color` pinned to `^1.7.0` — 2.x uses an incompatible `ColorScheme` type.

- **Phase 0, Task 6** (2026-09-30): Drift database — `AppDatabase` (`lib/core/database/app_database.dart`, schema v1) with `AppMeta` singleton table (id=1, schemaVersion, seededDefaults, installId) and `Settings` key-value table (key PK, valueText JSON string); `MigrationStrategy` with `onCreate`/`onUpgrade` stub. Codegen via `build_runner` (39 outputs, committed `.g.dart`). Constructor uses `new(super.e)` to satisfy `use_super_parameters` + `matching_super_parameters` (generated ctor names its param `e`). Migration test on in-memory DB: table creation + settings/app_meta round-trip + `PRAGMA user_version == 1`. `build_runner` build/watch instructions added to README.

- **Phase 0, Task 9** (2026-09-30): GitHub Actions CI (`.github/workflows/ci.yml`) — `verify` job: format check → analyze → test; `build-android` job (needs verify): JDK 17 + `flutter build apk --debug`, uploads `app-debug` artifact. Triggers on push to `main` + PRs, concurrency cancels superseded runs, Flutter pinned to 3.47.5. YAML validated; format/analyze/test steps verified green locally (APK build needs Android SDK — runs in CI).

- **Phase 0, Task 10** (2026-09-30): localization wiring — `flutter_localizations` (SDK) + `flutter: generate: true`; `lib/l10n/app_en.arb` (12 keys, English); generated `lib/l10n/app_localizations*.dart` committed. Delegates + `supportedLocales` wired in `MaterialApp.router`; app title via `onGenerateTitle`. All Task 5 hardcoded strings remediated: 5 bottom-nav labels, 6 placeholder-screen titles, quick-add sheet (title/body/close), `placeholderComingSoon` subtitle. Enforcement: `test/l10n/no_hardcoded_strings_test.dart` scans `lib/` for `Text('literal')`/`label: 'literal'` (negative-probe verified). Note: Flutter 3.47 deprecated the synthetic `flutter_gen` package — `gen-l10n` emits into `lib/l10n/` directly. **Phase 0 is DONE.**

- **Phase 1, Task 1** (2026-09-30): Drift v2 schema + DAOs. New tables per PLAN.md §6: `accounts` (`AccountType` enum, opening balance/date, credit-limit/billing/due fields, archive + sortOrder), `categories` (`CategoryKind` enum, self-referencing `parentId`, archive + sortOrder), `transactions` (`TransactionType` enum, minor-unit amounts + `currencyCode`, dual-account transfers, decimal-string `exchangeRate`, soft delete). Money is INTEGER minor units, never `double`; enums stored via `textEnum` (queried with `equalsValue`). DAOs (`AccountsDao`, `CategoriesDao`, `TransactionsDao`) with reactive `watch*` streams (sortOrder/occurredAt ordering, kind/type/account/category/date-range filters, archive + soft-delete handling), CRUD, `reorderAccounts` in one DB transaction. `schemaVersion` bumped to 2 with a tested `onUpgrade` 1→2. Notes: `@ReferenceName` disambiguates the two transactions→accounts FKs for codegen; DAO constructors use `new(super.attachedDatabase)` to satisfy the strict lints; added `uuid ^4.6.0` (logged in DECISIONS.md). 23 new tests (migration with v1-data preservation, DAO stream/filter/order/soft-delete tests) — **119 tests green**, analyzer clean.

- **Phase 1, Task 2** (2026-09-30): default category seeding — new `lib/core/database/seed/`: `category_seeds.dart` (full Appendix A pack: 16 expense parents + 21 subcategories + 7 income categories, each with Material icon codepoint + opaque ARGB color), `account_seeds.dart` (`AccountSeed` + `defaultCashAccount()` for the Task 8 setup wizard), `seed_service.dart` (`SeedService.seedDefaultsIfNeeded()` — inserts the pack via `CategoriesDao` only when `AppMeta.seededDefaults` is false, creating the singleton meta row when missing, all in one transaction; `createCashAccount()` insert helper). Notes: `IconData.codePoint` is not a const expression, so the pack is a top-level `final` list; icons stored as decimal codepoint strings and colors as "#RRGGBB" (UI reconstructs via `IconData(int.parse(key), fontFamily: 'MaterialIcons')`); seed names are data constants, never `Text()` widgets (no-hardcoded-strings test stays green). 7 new tests (idempotency, Appendix A structure/kinds/ordering, icon+color storage, cash account helper) — **126 tests green**, analyzer clean.

- **Phase 1, Task 3** (2026-10-01): accounts feature — new `lib/features/accounts/`: `domain/account_balance.dart` (pure `AccountBalance.of` — exact BigInt rational FX math, round half-up, no doubles; `ArgumentError` on currency mismatch/missing rate), `data/accounts_providers.dart` (`accountsStreamProvider`, `archivedAccountsStreamProvider`, `accountBalanceProvider` family, `netWorthProvider` per-currency totals), `presentation/` (`accounts_screen.dart` with net-worth header + `ReorderableListView` + archive buttons + FAB, `archived_accounts_screen.dart`, `account_editor_sheet.dart` add/edit form with validation + delete confirm, `account_tile.dart`, `account_format.dart`). `netWorthProvider` combines accounts/transactions streams manually (not `asyncExpand` — rapid outer emissions lose inner subscriptions with drift watch queries). Router: `/accounts` + nested `/accounts/archived` under dashboard branch; dashboard has "Manage accounts" button. 31 new `accounts*` ARB keys. 22 new tests (13 `AccountBalance` unit incl. transfers/fees/FX, 8 widget, 1 DAO) — **148 tests green**, analyzer clean. Notes: `IconData` ctor params are `@mustBeConst` — account icons stored as preset-list index, looked up from `accountPresetIcons`; `StreamProviderFamily` needs `flutter_riverpod/misc.dart` import; `ReorderableListView.onReorderItem` (newIndex already adjusted); widget-test DB cleanup = unmount → pump 10ms → close (drift `Timer.run` on stream cancel). Known: physical drag on `ReorderableListView` races with test unmount (keep-alive microtask loop) — reorder widget test asserts drag-handle wiring only; persistence covered by DAO `reorderAccounts` test.

## In Progress

- Phase 1, Task 3 complete — Task 4 next (per PLAN.md).

## Next

1. Phase 1, Task 4 (per PLAN.md).

## Known Issues

- None yet.

## Key file map

- `PLAN.md` — full development plan (Phases 0–10), source of truth for requirements
- `DECISIONS.md` — architecture/dependency decision log
- `README.md` — pinned toolchain + package list
- `lib/main.dart` — app entry point (default counter template until Task 4/5)
- `pubspec.yaml` — dependencies (see README for the Phase-0 list)
- `lib/core/database/tables/{accounts,categories,transactions}.dart` — v2 Drift tables + enums
- `lib/core/database/daos/` — `AccountsDao`, `CategoriesDao`, `TransactionsDao` (reactive streams + CRUD)
- `lib/core/database/seed/` — `category_seeds.dart` (Appendix A pack), `account_seeds.dart` (`AccountSeed` + `defaultCashAccount()`), `seed_service.dart` (`SeedService`)
- `test/core/database/` — migration test + DAO stream/filter/ordering tests (+ `test_database.dart` helper)
