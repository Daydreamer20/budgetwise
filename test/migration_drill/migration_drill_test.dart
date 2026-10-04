import 'dart:io';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/database/migration_shapes.dart';
import 'drill_data.dart';
import 'drill_verify.dart';

/// Builds a genuinely [version]-shaped SQLite file carrying the rich drill
/// ledger, snapshots what the migration must preserve, reopens the file so
/// the real [MigrationStrategy] upgrade chain runs (v[version] -> ... ->
/// v9), and verifies data integrity.
Future<void> runMigrationDrill(int version) async {
  final dir = await Directory.systemTemp.createTemp(
    'budgetwise_drill_v$version',
  );
  final file = File('${dir.path}/drill.db');

  late final DrillExpectations expectations;
  final setup = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  try {
    // onCreate builds the current schema; the DAOs then seed the full
    // drill ledger through the current DDL.
    await setup.select(setup.appMeta).get();
    await seedDrillLedger(setup, version: version);
    // Downgrade to the genuine historical shape and stamp the old
    // version, then snapshot what the migration must preserve.
    await downgradeToVersion(setup, version);
    await setup.customStatement('PRAGMA user_version = $version');
    expectations = await snapshotExpectations(setup, version);
  } finally {
    await setup.close();
  }

  final db = AppDatabase(DatabaseConnection(NativeDatabase(file)));
  addTearDown(db.close);
  // The first query triggers the real onUpgrade chain.
  await db.select(db.appMeta).get();
  await verifyDrillMigration(
    db: db,
    fromVersion: version,
    expectations: expectations,
  );
}

void main() {
  test('drill target tracks the current schema version', () async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(db.close);

    await db.select(db.appMeta).get();

    final row = await db.customSelect('PRAGMA user_version').getSingle();
    expect(row.read<int>('user_version'), kDrillTargetSchemaVersion);
  });

  group('migration drill: seeded v1..v8 databases upgrade to v9', () {
    for (var version = 1; version <= 8; version++) {
      test(
        'v$version upgrades to v9 with data intact',
        () => runMigrationDrill(version),
      );
    }

    test('seeded drill ledger balances match hand-computed values', () async {
      final db = AppDatabase(DatabaseConnection(NativeDatabase.memory()));
      addTearDown(db.close);

      await db.select(db.appMeta).get();
      await seedDrillLedger(db, version: kDrillTargetSchemaVersion);

      final transactions = await readDrillTransactions(
        db,
        kDrillTargetSchemaVersion,
      );
      final balances = <String, int>{};
      for (final account in await db.select(db.accounts).get()) {
        balances[account.name] = drillBalanceMinor(
          accountId: account.id,
          currencyCode: account.currencyCode,
          openingBalanceMinor: account.openingBalanceMinor,
          transactions: transactions,
        );
      }
      // Hand-computed from the seed (see drill_data.dart):
      // Cash: 500000 - 15000 - 235000 - 200000 - (100000 + 1000 fee).
      // Checking: 2500000 - 50000 + 9000000 + 200000 - 120000 - 70000
      //   - 285000 (Meralco) - 54900 (Netflix).
      // Savings: 100000 + 200000 + 100000 * 0.017.
      expect(balances, {
        'Cash': -51000,
        'BDO Checking': 11120100,
        'BDO Savings': 301700,
        'BDO Credit Card': 0,
        'Old Wallet': 10000,
      });
    });
  });
}
