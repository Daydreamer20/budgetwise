# Phase 6 — Data Management — progress log

Coordinated by the Phase 6 coordinator subagent. One worker per task, sequential.
Remote HEAD before Phase 6: `cb9d4c6` (1047/1047 tests). No pushes — Hekki approves pushes.

| Task | Worker result | Commit | Tests |
|---|---|---|---|
| 1. CSV import wizard (column mapping, preview, error report, duplicate detection) | done — 5-step wizard (/settings/import): file pick (10 MB cap), column mapping with header guessing, preview with per-row error cards, duplicate review with include/exclude, review + atomic commit | _pending_ | 1099 (1047 + 52 new) |
| 2. CSV export of current filter; account statement PDF with running balance | done — transactions AppBar export button (CSV of loaded-month range, income+expense, re-importable); account statement PDF from editor sheet (running balances, opening/closing, privacy-aware); transfer exclusion + localization boundary logged in DECISIONS.md | `d5ad742` | 1133/1133 |
| 3. Backup (zip DB + attachments, optional AES/PBKDF2) + restore (schema check, safety snapshot, transactional) | done — zip(DB + attachments) as .bwbackup, AES-256-GCM via cryptography (PBKDF2 210k), VACUUM INTO snapshot, two-phase transactional restore (newer-schema refusal, zero-partial-state failures), save/share via file_picker + share_plus, /settings/backup UI, Task 4 auto-backup seam (BackupSettings keys) | `ba1e97f` | 1164/1164 |
| 4. Auto-backup scheduler (weekly, keep-last-N) via notifications scheduler | done — weekly trigger notification (id 4, channel budgetwise_auto_backup, per-type toggle, tap → /settings/backup) + AutoBackupEngine due-check with catch-up on app boot; first enable schedules without backfilling; always unencrypted (disclosed); prefix-scoped keep-last-N pruning; unwritable folder → folderUnwritable error + auto-disable; DST-safe fire-time math; settings sheet replaces coming-soon placeholder; no new deps, no manifest/plist changes, no schema change | `4b7468c` | 1209/1209 |
| 5. Demo-data seeder (deterministic, 6 months, 4 accounts, budgets, bills) + sandbox mode on separate DB file | _pending_ | — | — |
