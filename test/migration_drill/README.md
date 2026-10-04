# Migration drill

Scripted, repeatable verification that every historical BudgetWise schema
(v1–v8) upgrades to the current schema (v9) through the real
`MigrationStrategy`, with data integrity checked after each upgrade. Runs in
CI on every push as part of `flutter test`.

## Files

- `migration_drill_test.dart` — the drill entry point. For each version
  1..8 it builds a seeded database file, snapshots expectations, reopens
  the file (the reopen triggers the real `onUpgrade` chain), and verifies.
  Also pins `kDrillTargetSchemaVersion` against a fresh install, so a
  future schema bump fails loudly until the drill is extended.
- `drill_data.dart` — the rich drill ledger seeder (accounts, categories,
  transactions incl. transfers/fees/cross-currency/soft-deletes/splits,
  budgets, recurring rules + posted occurrences + skips, goals + debts with
  linked transactions, settings, app-meta, category learning), the
  `DrillExpectations` snapshot, and `drillBalanceMinor` — an independent
  balance recomputation that duplicates the `AccountBalance.of` leg rules so
  the drill cross-checks the domain implementation.
- `drill_verify.dart` — post-upgrade verification: version stamp, row
  counts, settings/app-meta intact, balances (independent + domain agree),
  goal/debt sums incl. the DAOs' SQL aggregates, recurring links, FK-ish
  link consistency, schema objects the skipped steps had to create, and DAO
  smoke tests on the migrated schema.
- `../core/database/migration_shapes.dart` (shared with
  `migration_test.dart`) — `downgradeToVersion`, which strips a
  freshly-created database down to a genuine historical shape.

## How a drill run works

1. Open a temp file with `AppDatabase` — `onCreate` builds the v9 schema.
2. Seed the full drill ledger through the DAOs (current DDL).
3. `downgradeToVersion(setup, N)` removes every table/column/index newer
   than N (e.g. for N=5: the v9 learning table, the v8 goals/debts tables,
   the v7 `is_subscription` column, the v6 `due_date` column + unique index
   + skipped-occurrences table, and the whole v5 `recurring_rules` table),
   leaving a genuine vN-shaped database.
4. Stamp `PRAGMA user_version = N` and snapshot expectations (row counts,
   balances, settings, sums, links) from the vN-shaped database.
5. Close and reopen — the first query runs the real `onUpgrade` chain
   (N -> N+1 -> ... -> 9), exactly like a user's upgrade.
6. Verify everything in `drill_verify.dart`.

## Extending for schema v10

1. Bump `kDrillTargetSchemaVersion` in `drill_data.dart`.
2. Add the v10 strip step to `downgradeToVersion` in
   `../core/database/migration_shapes.dart` (newest-first, like the rest).
3. Seed representative v10 data in `seedDrillLedger`, snapshot it in
   `snapshotExpectations`, and verify it in `verifyDrillMigration`.
4. The `for (version 1..8)` loop becomes `1..9` automatically covering the
   new step.
