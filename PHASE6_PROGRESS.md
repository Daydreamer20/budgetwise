# Phase 6 — Data Management — progress log

Coordinated by the Phase 6 coordinator subagent. One worker per task, sequential.
Remote HEAD before Phase 6: `cb9d4c6` (1047/1047 tests). No pushes — Hekki approves pushes.

| Task | Worker result | Commit | Tests |
|---|---|---|---|
| 1. CSV import wizard (column mapping, preview, error report, duplicate detection) | done — 5-step wizard (/settings/import): file pick (10 MB cap), column mapping with header guessing, preview with per-row error cards, duplicate review with include/exclude, review + atomic commit | _pending_ | 1099 (1047 + 52 new) |
| 2. CSV export of current filter; account statement PDF with running balance | _pending_ | — | — |
| 3. Backup (zip DB + attachments, optional AES/PBKDF2) + restore (schema check, safety snapshot, transactional) | _pending_ | — | — |
| 4. Auto-backup scheduler (weekly, keep-last-N) via notifications scheduler | _pending_ | — | — |
| 5. Demo-data seeder (deterministic, 6 months, 4 accounts, budgets, bills) + sandbox mode on separate DB file | _pending_ | — | — |
