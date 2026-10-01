# Phase 4 — Bills, Recurring & Notifications — progress log

Coordinated by the Phase 4 coordinator subagent. One worker per task, sequential.
Remote HEAD before Phase 4: `6f92632` (596/596 tests). No pushes — Hekki approves pushes.

| Task | Worker result | Commit | Tests |
|---|---|---|---|
| 1. recurring_rules table + pure ScheduleGenerator | done — DST-safe calendar math, anchor-preserving clamping, v4→v5 migration | `46579a4` | 667/667 |
| 2. Recurring engine (auto-post / ask-first, idempotent) | done — v6 schema (dueDate + unique rule/due index, skipped-occurrences table), startup/resume hook, double-open race tested | `fe3a7aa` | 693/693 |
| 3. Notifications service (init, permissions, exact alarms, quiet hours) | done — fln behind mockable interface, quiet-hours shift-at-schedule, payload convention, settings screen, platform config | `bb0afb4` | 734/734 |
| 4. Bill reminders, threshold alerts wired, digest, recurring-posted notices | done — reminders X days before, Phase 2 threshold events → notifications, daily/weekly digest, posted notices | `9f63e4e` | 781/781 |
| 5. Upcoming bills screen (30 days, overdue, mark paid) | done — pure `buildBillOccurrences`, overdue/upcoming/paid sections, markPaid via engine (unique (rule,dueDate) index suppresses), /bills route; no schema change (v6 suffices) | `7c6d49f` | 797/797 |
| 6. Subscriptions view (monthly/yearly burn totals) | done — v6→v7 migration (isSubscription flag), burn card with half-up normalization, grouped list with flag/unflag, /subscriptions route | `61e828c` | 827/827 |
| 7. iOS scheduled-notification limit (rolling reschedule) + DECISIONS.md doc | done — pure `selectScheduledWindow`, iOS→64 cap / Android uncapped, immediate-fire alerts bypass window, rolling via existing rescheduleAll triggers, DECISIONS.md policy + manual iOS test procedure | `6afe311` | 841/841 |
| 8. Fake-clock scheduling tests + payload → deep-link integration tests | done — `routeForPayload` tap wiring (router never imported by service), 18 new tests, duplicate Task 2/7 coverage checked first and skipped; cold-start launch deferred to device verification | `03c477b` | 859/859 |

All 8 Phase 4 tasks complete. 859/859 tests green, format clean, analyze zero issues. Not pushed (remote HEAD `6f92632`); human review gate applies (notifications are device-sensitive).

Acceptance criteria status: (a) moved-forward clock catch-up → exactly the missed occurrences, once — covered by Task 2 tests; (b) tapping a notification lands on the correct entity screen — covered by Task 8 widget integration tests with mocked plugin; (c) reminder fires at correct local time across timezone change — device-only, manual procedure documented in CONTEXT.md (Tasks 3/4) and DECISIONS.md (Task 7).
