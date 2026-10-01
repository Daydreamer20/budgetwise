# Phase 5 — Goals & Debts — progress log

Coordinated by the Phase 5 coordinator subagent. One worker per task, sequential.
Remote HEAD before Phase 5: `03c477b` (859/859 tests). No pushes — Hekki approves pushes.

| Task | Worker result | Commit | Tests |
|---|---|---|---|
| 1. Drift: goals, goal_contributions, debts, debt_payments | Done — v8 schema + GoalsDao/DebtsDao, migration 7→8 tested, decisions in DECISIONS.md | `c24f7be` | 899 |
| 2. Goals: CRUD, contribute/withdraw, progress ring, on-track projection, milestone notifications | Done — full goals feature, milestone notification plumbing, link-detach wiring in TransactionsDao; previous worker's tree completed + repaired (widget-test hangs, 40 analyzer infos, golden regeneration) | `383f251` | 978 |
| 3. Debts: lent/borrowed ledger, partial payments, close/reopen, dashboard summary card | Done — full debts feature: `/debts` list (Open/Closed filter, direction chips, overdue section), debt editor sheet, record-payment sheet with linked-transaction picker, debt detail (payment history, close/reopen/delete; close-confirm names the forgiven remainder), dashboard summary card (per-currency lent/borrowed outstanding); currency immutable once payments exist; ~58 new ARB keys; dashboard goldens regenerated | `e4c0458` | 1021 |
| 4. Monthly net-savings-rate metric in reports | Done — `SavingsRateCard` (overall income-weighted rate + per-month rows) between insights strip and donut; pure integer basis-point math, half-away-from-zero; zero-income → "—" (0% when both zero); derives from the bar chart's month buckets (no new SQL); 2 ARB keys; decisions in DECISIONS.md; tablet top goldens regenerated | `f3ab518` | 1037 |
| 5. Widget tests (goal lifecycle, link detach) + projection unit tests | Done — 10 new tests (2 lifecycle widget, 4 link-detach acceptance, 4 projection edge); fixed goals link-picker cold-start spinner bug (Consumer watch, same as Task 3 debts repair); decisions in DECISIONS.md | `af29b4d` | 1047 |
