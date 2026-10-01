# Phase 2 Progress Log — Budgets Engine

Remote HEAD at start: `34d03f2` (Phase 2, Task 1 pushed).

## Task 1 — Drift tables, DAOs, CRUD, copy-last-period
- Commit: `34d03f2` — `feat(budgets): tables, DAOs, CRUD and copy-last-period use case`
- Tests: 286/286 green. Already pushed by parent before coordination started.

## Task 2 — BudgetProgressCalculator (pure domain)
- Status: DONE (2026-10-01, verified locally)
- Commit: `216b822` — `feat(budgets): pure BudgetProgressCalculator with rollover, pacing, projection`
- Tests: 317/317 green (286 prior + 31 new: boundaries, rounding, 3-period rollover chain, 150% overspend, weekly, month-start-day 15, custom range, leap year, pacing, scoped aggregation, 12-month rollover simulation, 10k-transaction fuzz)
- Notes: integer-only math (basis points, BigInt intermediates), injected "today", rounding decisions logged in DECISIONS.md

## Task 3 — Budgets screen
- Status: DONE (2026-10-01, verified locally)
- Commit: `5167823` — `Phase 2 Task 3: budgets screen with progress bars, editor sheet, and detail history`
- Tests: 333/333 green (317 prior + 16 new: spend aggregation, health thresholds, golden recomputation, live bar update, over-budget visual state)
- Notes: two-level `budgetViewProvider` mirroring netWorthProvider; warning rule + `.first`-on-drift-watch test rule logged in DECISIONS.md

## Task 4 — Dashboard budget card
- Status: DONE (2026-10-01, verified locally)
- Commit: `eb4ad71` — `feat(dashboard): budget card with top-3 by risk and safe-to-spend-today`
- Tests: 338/338 green (333 prior + 5 new: risk order + top-3 cutoff, safe-to-spend vs independent formula, live update, no-budgets CTA, navigation)
- Notes: risk = over → warning → on-track then % desc; safe-to-spend = Σ max(remaining,0)/daysRemaining per currency; pre-existing dashboard test needed taller viewport fix (logged in DECISIONS.md)

## Task 5 — Threshold evaluation service
- Status: DONE (2026-10-01, verified locally)
- Commit: `5d0dcc2` — `feat(budgets): threshold evaluation service with in-app banner`
- Tests: 356/356 green (338 prior + 18 new: 17 pure crossing/dedupe/rollover unit + 1 banner widget)
- Notes: pure `ThresholdTracker` (per-(budgetId,periodStart) fired sets); `ref.listen` not `ref.watch` in the alerts notifier; banner on budgets screen with dismiss; notifications deferred to Phase 4

## Task 6 — One-time budgets + templates
- Status: DONE (2026-10-01, verified locally)
- Commit: `96be9ab` — `feat(budgets): one-time budgets and copy-as-template flows`
- Tests: 368/368 green (356 prior + 12 new: 7 service unit + 5 widget)
- Notes: custom period relabeled "One-time" with explicit start/end; strict end>start validation; duplicate-copy blocked via `nextPeriodCopyExists`; `BudgetDraft.fromBudget` template prefill; no schema change (v3)

## Task 7 — Budget vs Actual report
- Status: DONE (2026-10-01, verified locally)
- Commit: `7906b25` — `feat(budgets): budget vs actual report v1`
- Tests: 381/381 green (368 prior + 13 new: 11 pure domain + 2 widget)
- Notes: pure `buildBudgetReport` (per-category rows with budgeted/actual/variance/bps); 6-period ChoiceChips; route `/budgets/:budgetId/report` from detail menu; overall-scope rows = top-level categories with spend (budgeted 0); no schema change (v3)

## Task 8 — Widget tests (Phase 2)
- Status: DONE (2026-10-01, verified locally)
- Commit: `b581b95` — `test(budgets): phase 2 integration widget tests`
- Tests: 385/385 green (381 prior + 4 new: category-scoped end-to-end, over-budget via UI, dashboard integration, weekly copy-to-next)
- Notes: CONTEXT.md has the Phase 2 completion summary; human review gate is Hekki's device testing

---

**Phase 2 complete.** Commits `216b822` → `b581b95` (7 commits), all on top of `34d03f2`. Working tree clean (only this log untracked). Nothing pushed — awaiting Hekki's approval.

## Task 4 — Dashboard budget card
- Status: pending
- Commit: —
- Tests: —

## Task 5 — Threshold evaluation service
- Status: pending
- Commit: —
- Tests: —

## Task 6 — One-time budgets + templates
- Status: pending
- Commit: —
- Tests: —

## Task 7 — Budget vs Actual report
- Status: pending
- Commit: —
- Tests: —

## Task 8 — Widget tests (Phase 2)
- Status: pending
- Commit: —
- Tests: —
