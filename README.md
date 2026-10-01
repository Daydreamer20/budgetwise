# budgetwise

[![CI](https://github.com/Daydreamer20/budgetwise/actions/workflows/ci.yml/badge.svg)](https://github.com/Daydreamer20/budgetwise/actions/workflows/ci.yml)

**BudgetWise** (working title) — an offline-first personal budget monitoring app for Android and iOS, built with Flutter + Dart.

See [PLAN.md](PLAN.md) for the full AI coding-agent development plan (Phases 0–10).

## Pinned toolchain (Phase 0, Task 1)

| Tool | Version |
|------|---------|
| Flutter | 3.47.5 (stable channel) |
| Dart | 3.13.4 |

`pubspec.lock` pins every dependency to its resolved version; do not hand-edit it.

## Phase-0 packages

Runtime:

- `flutter_riverpod ^3.4.3` + `riverpod_annotation ^4.0.7` — state management & DI (codegen)
- `drift ^2.35.0` + `drift_flutter ^0.3.1` — local SQLite database (type-safe, reactive streams)
- `go_router ^18.0.2` — declarative routing
- `dynamic_color ^1.7.0` — Android 12+ wallpaper-based dynamic theming
- `freezed_annotation ^3.1.0` — immutable models / sealed UI states
- `intl ^0.20.3` — localization, currency/date/number formatting
- `meta ^1.19.0` — `@immutable` and other annotations for pure-Dart code
- `flutter_localizations` (Flutter SDK) — Material/Cupertino localized delegates

Dev (codegen & testing):

- `build_runner ^2.16.1` — code generation runner
- `riverpod_generator ^4.0.9` — Riverpod codegen
- `drift_dev ^2.35.0` — Drift codegen
- `freezed ^4.0.2` — freezed codegen
- `json_serializable ^6.14.1` — JSON codegen
- `very_good_analysis ^11.0.0` — strict lint set (see `analysis_options.yaml`)

## Project setup

- Application ID prefix (org): `com.daydreamer20`
- Platforms: Android + iOS (web/desktop are out of scope for v1)
- See [CONTEXT.md](CONTEXT.md) for current progress and [DECISIONS.md](DECISIONS.md) for architecture decisions.

## Code generation
Drift, Riverpod, freezed, and JSON code is generated with `build_runner`.
Generated files (`*.g.dart`, `*.freezed.dart`) are committed to the repo.

One-off build (after changing a table, provider, or model):

```sh
dart run build_runner build --delete-conflicting-outputs
```

Watch mode during development (rebuilds on save):

```sh
dart run build_runner watch --delete-conflicting-outputs
```

## Localization

User-facing strings live in `lib/l10n/app_en.arb` (English template).
`flutter: generate: true` in `pubspec.yaml` makes the Flutter tool generate
`lib/l10n/app_localizations*.dart` (committed, like other generated code).
Add a key to the ARB, use it via `AppLocalizations.of(context)!`, and the
`no hardcoded user-facing strings` test in `test/l10n/` will fail CI if a
literal `Text('...')` or `label: '...'` slips into `lib/`.

## Golden tests

`test/goldens/` holds pixel-comparison tests for the dashboard, budgets,
and reports screens (phone/tablet × light/dark). Fonts and the clock are
pinned so they pass identically on CI Linux and developer machines; see
`test/goldens/README.md` for the stability design and how to regenerate
with `flutter test --update-goldens` after intentional UI changes.

## CI

`.github/workflows/ci.yml` runs on every push to `main` and every pull request:

1. `dart format --output=none --set-exit-if-changed .` — formatting check
2. `flutter analyze` — zero issues required
3. `flutter test` — full suite must pass
4. `flutter build apk --debug` — debug APK built and uploaded as the `app-debug` artifact

Flutter is pinned to the version in [Pinned toolchain](#pinned-toolchain-phase-0-task-1) so CI uses the same toolchain verified locally.

Always re-run `dart format .`, `flutter analyze`, and `flutter test` after
regenerating.
