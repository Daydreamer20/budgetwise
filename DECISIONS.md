# DECISIONS.md — BudgetWise architecture decision log

Format: date, decision, alternatives considered, reason. New packages MUST be logged here (PLAN.md hard rule).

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

## 2026-09-30 — `very_good_analysis` as the lint set

- Decision: add `very_good_analysis ^11.0.0` (dev) and include it in `analysis_options.yaml`, with `strict-casts`, `strict-inference`, `strict-raw-types` enabled and formatter `page_width: 80`.
- Alternatives: default `flutter_lints`.
- Reason: PLAN.md Phase 0 Task 2 prescribes `very_good_analysis` for strict analysis. All 12 template violations were fixed (docs, constructor shorthand, param order, sorted deps) — no rules weakened.
