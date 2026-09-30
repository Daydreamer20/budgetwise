import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/seed/account_seeds.dart';
import 'package:budgetwise/core/database/seed/category_seeds.dart';
import 'package:budgetwise/core/database/tables/app_meta.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Seeds install-level default data on first launch.
///
/// Safe to call on every launch: [seedDefaultsIfNeeded] no-ops once
/// the `seededDefaults` flag is set.
class SeedService {
  /// Creates the service on the given database.
  new(this._db);

  final AppDatabase _db;

  /// Inserts the default category pack unless already seeded.
  ///
  /// Creates the [AppMeta] singleton row when missing, inserts parents
  /// before children so parent ids resolve, then flips
  /// [AppMeta.seededDefaults] — all in one transaction.
  Future<void> seedDefaultsIfNeeded() async {
    final meta = await (_db.select(
      _db.appMeta,
    )..where((m) => m.id.equals(1))).getSingleOrNull();
    if (meta != null && meta.seededDefaults) {
      return;
    }

    await _db.transaction(() async {
      if (meta == null) {
        await _db
            .into(_db.appMeta)
            .insert(
              AppMetaCompanion(
                id: const Value(1),
                schemaVersion: Value(_db.schemaVersion),
                installId: Value(const Uuid().v4()),
              ),
            );
      }
      for (var i = 0; i < defaultCategoryPack.length; i++) {
        final seed = defaultCategoryPack[i];
        final parentId = await _insertSeed(seed, parentId: null, sortOrder: i);
        for (var j = 0; j < seed.children.length; j++) {
          await _insertSeed(seed.children[j], parentId: parentId, sortOrder: j);
        }
      }
      await (_db.update(_db.appMeta)..where((m) => m.id.equals(1))).write(
        const AppMetaCompanion(seededDefaults: Value(true)),
      );
    });
  }

  /// Inserts the default "Cash" account; returns its id.
  ///
  /// Consumed by the Phase 1, Task 8 setup wizard; [currencyCode] comes
  /// from the wizard's currency choice.
  Future<String> createCashAccount({required String currencyCode}) {
    final seed = defaultCashAccount(currencyCode: currencyCode);
    return _db.accountsDao.createAccount(
      name: seed.name,
      type: seed.type,
      currencyCode: seed.currencyCode,
      openingBalanceMinor: seed.openingBalanceMinor,
      sortOrder: seed.sortOrder,
    );
  }

  Future<String> _insertSeed(
    CategorySeed seed, {
    required String? parentId,
    required int sortOrder,
  }) {
    return _db.categoriesDao.createCategory(
      name: seed.name,
      kind: seed.kind,
      parentId: parentId,
      icon: seed.iconCodePoint.toString(),
      color: _toHex(seed.colorValue),
      sortOrder: sortOrder,
    );
  }

  /// Converts an opaque ARGB int to "#RRGGBB".
  String _toHex(int argb) {
    final rgb = argb & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}
