# CONTEXT.md — BudgetWise agent working memory

Read this file (plus DECISIONS.md and PLAN.md) at the start of every session.

## Done

- **Phase 0, Task 1** (2026-09-30): `flutter create` with org `com.daydreamer20`, project name `budgetwise`, platforms android+ios. Phase-0 packages added (riverpod, drift, go_router, freezed, intl + codegen dev deps). Toolchain pinned in README (Flutter 3.47.5 stable, Dart 3.13.4). `flutter analyze` clean, `flutter test` green. Git repo initialized; initial commit on main.
- **Phase 0, Task 2** (2026-09-30): strict lint config via `very_good_analysis ^11.0.0` (with `strict-casts`/`strict-inference`/`strict-raw-types`, formatter page_width 80). Fixed all 12 template lint violations (docs, `const new()` constructor shorthand, required-param order, sorted pubspec deps, test file ordering/typing) instead of weakening rules. `dart format` clean, `flutter analyze` clean, `flutter test` green. Git hooks skipped as optional (CI in Task 9 will enforce checks).
- **Phase 0, Task 3** (2026-09-30): folder skeleton per PLAN.md §5.2 created (`lib/core/{config,database,utils,widgets,theme}`, `lib/features/{dashboard,accounts,transactions,budgets,bills,reports,settings,onboarding,security}`, `lib/l10n`), each with a `.gitkeep`. `lib/app.dart` deferred to Task 5 (router shell).
- **Phase 0, Task 4** (2026-09-30): Material 3 theme — `AppTheme.light()/dark()` seeded from deep green-teal `0xFF0B6E4F`, optional dynamic-color scheme override (Android 12+ via `dynamic_color ^2.1.0`, wired in Task 5); `AppSpacing` 4pt-grid tokens; typography = default M3 type scale. Wired into `main.dart` (light/dark, system mode). 7 tests green (scheme brightness, dynamic override, 4pt grid).

## In Progress

- Nothing — Task 4 complete. Next is **Phase 0, Task 5**: go_router shell with bottom-nav placeholder screens + lock/onboarding redirect stub.

## Next (Phase 0 remaining tasks)

1. Task 2 — strict lint config (very_good_analysis), dart format config, git hooks optional
2. Task 3 — folder skeleton per PLAN.md §5.2
3. Task 4 — Material 3 theme (light/dark, seed color, dynamic color), typography/spacing tokens
4. Task 5 — go_router shell with bottom-nav placeholder screens, lock/onboarding redirect stub
5. Task 6 — Drift database class + codegen pipeline (`app_meta` + `settings` migration)
6. Task 7 — `Money` value type + currency registry + formatters, with unit tests
7. Task 8 — `core/utils/periods.dart` period math, fully unit-tested
8. Task 9 — GitHub Actions CI: format → analyze → test → build APK (debug)
9. Task 10 — localization wiring (ARB, `en`) + no-hardcoded-strings lint

## Known Issues

- None yet.

## Key file map

- `PLAN.md` — full development plan (Phases 0–10), source of truth for requirements
- `DECISIONS.md` — architecture/dependency decision log
- `README.md` — pinned toolchain + package list
- `lib/main.dart` — app entry point (default counter template until Task 4/5)
- `pubspec.yaml` — dependencies (see README for the Phase-0 list)
