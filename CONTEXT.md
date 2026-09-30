# CONTEXT.md — BudgetWise agent working memory

Read this file (plus DECISIONS.md and PLAN.md) at the start of every session.

## Done

- **Phase 0, Task 1** (2026-09-30): `flutter create` with org `com.daydreamer20`, project name `budgetwise`, platforms android+ios. Phase-0 packages added (riverpod, drift, go_router, freezed, intl + codegen dev deps). Toolchain pinned in README (Flutter 3.47.5 stable, Dart 3.13.4). `flutter analyze` clean, `flutter test` green. Git repo initialized; initial commit on main.
- **Phase 0, Task 2** (2026-09-30): strict lint config via `very_good_analysis ^11.0.0` (with `strict-casts`/`strict-inference`/`strict-raw-types`, formatter page_width 80). Fixed all 12 template lint violations (docs, `const new()` constructor shorthand, required-param order, sorted pubspec deps, test file ordering/typing) instead of weakening rules. `dart format` clean, `flutter analyze` clean, `flutter test` green. Git hooks skipped as optional (CI in Task 9 will enforce checks).
- **Phase 0, Task 3** (2026-09-30): folder skeleton per PLAN.md §5.2 created (`lib/core/{config,database,utils,widgets,theme}`, `lib/features/{dashboard,accounts,transactions,budgets,bills,reports,settings,onboarding,security}`, `lib/l10n`), each with a `.gitkeep`. `lib/app.dart` deferred to Task 5 (router shell).
- **Phase 0, Task 4** (2026-09-30): Material 3 theme — `AppTheme.light()/dark()` seeded from deep green-teal `0xFF0B6E4F`, optional dynamic-color scheme override (Android 12+ via `dynamic_color`, wired in Task 5); `AppSpacing` 4pt-grid tokens; typography = default M3 type scale. Wired into `main.dart` (light/dark, system mode). 6 tests green (scheme brightness, dynamic override, 4pt grid).
- **Phase 0, Task 5** (2026-09-30): go_router shell — `lib/app.dart` (`BudgetWiseApp`: ProviderScope + DynamicColorBuilder + MaterialApp.router), `StatefulShellRoute` with 4 branches (Dashboard `/`, Transactions, Budgets, Reports) + center ＋ opening `QuickAddSheet` modally; redirect stub for lock/onboarding via stubbed Riverpod providers (real logic in Phases 7–8). Placeholder screens per feature. 6 router tests (tab navigation, sheet, redirects, index mapping). Note: `dynamic_color` pinned to `^1.7.0` — 2.x uses an incompatible `ColorScheme` type.

- **Phase 0, Task 6** (2026-09-30): Drift database — `AppDatabase` (`lib/core/database/app_database.dart`, schema v1) with `AppMeta` singleton table (id=1, schemaVersion, seededDefaults, installId) and `Settings` key-value table (key PK, valueText JSON string); `MigrationStrategy` with `onCreate`/`onUpgrade` stub. Codegen via `build_runner` (39 outputs, committed `.g.dart`). Constructor uses `new(super.e)` to satisfy `use_super_parameters` + `matching_super_parameters` (generated ctor names its param `e`). Migration test on in-memory DB: table creation + settings/app_meta round-trip + `PRAGMA user_version == 1`. `build_runner` build/watch instructions added to README.

- **Phase 0, Task 8** (2026-09-30): period math in `lib/core/utils/periods.dart` — `DatePeriod` (immutable, inclusive, `const new` ctor per lint), `monthlyPeriod` (month-start-day 1–31, clamps in short months), `weeklyPeriod` (configurable week start, default Monday), `customPeriod` (validates), next/previous navigation (contiguous, inverse), `daysInMonth`. Calendar-only arithmetic (no `Duration`) so DST transitions can't skew results; `dayCount` via UTC midnights. 31 tests incl. property tests (every date contained in its period, next/previous inverses, contiguity over 24–30 periods) and DST tests verified under `TZ=America/New_York`. Total suite: 95 tests.

## In Progress

- Nothing — Task 8 complete. Next is **Phase 0, Task 9**: GitHub Actions CI (format → analyze → test → build APK debug).

## Next (Phase 0 remaining tasks)

1. Task 9 — GitHub Actions CI: format → analyze → test → build APK (debug)
2. Task 10 — localization wiring (ARB, `en`) + no-hardcoded-strings lint

## Known Issues

- None yet.

## Key file map

- `PLAN.md` — full development plan (Phases 0–10), source of truth for requirements
- `DECISIONS.md` — architecture/dependency decision log
- `README.md` — pinned toolchain + package list
- `lib/main.dart` — app entry point (default counter template until Task 4/5)
- `pubspec.yaml` — dependencies (see README for the Phase-0 list)
