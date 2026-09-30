import 'package:budgetwise/core/database/tables/app_meta.dart';
import 'package:budgetwise/core/database/tables/settings.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// The Drift database for BudgetWise (SQLite, offline-first).
///
/// v1 schema: [AppMeta] + [Settings]. Every schema change bumps
/// [schemaVersion] and gets a tested [migration] step.
@DriftDatabase(tables: [AppMeta, Settings])
class AppDatabase extends _$AppDatabase {
  /// Creates the database on the given query executor.
  ///
  /// The parameter is named `e` to match the generated `_$AppDatabase`
  /// constructor. In tests, pass a [DatabaseConnection] backed by
  /// `NativeDatabase.memory()`.
  new(super.e);

  /// Opens the production database file on the device.
  factory open() {
    return AppDatabase(driftDatabase(name: 'budgetwise'));
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) => m.createAll(),
      onUpgrade: (m, from, to) async {
        // v1 is the first schema — no upgrades yet.
      },
    );
  }
}
