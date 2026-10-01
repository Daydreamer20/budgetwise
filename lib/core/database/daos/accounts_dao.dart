import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

part 'accounts_dao.g.dart';

/// Data access for [Accounts]: reactive streams plus CRUD.
///
/// Balances are derived by callers (`openingBalanceMinor` + signed
/// transaction sums); this DAO only persists account rows.
@DriftAccessor(tables: [Accounts])
class AccountsDao extends DatabaseAccessor<AppDatabase>
    with _$AccountsDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Watches accounts ordered by [Accounts.sortOrder], then name.
  ///
  /// Archived accounts are excluded unless [includeArchived] is true.
  Stream<List<Account>> watchAccounts({bool includeArchived = false}) {
    final query = select(accounts)
      ..orderBy([
        (a) => OrderingTerm.asc(a.sortOrder),
        (a) => OrderingTerm.asc(a.name),
      ])
      ..where((a) {
        Expression<bool> filter = const Constant(true);
        if (!includeArchived) {
          filter = filter & a.isArchived.equals(false);
        }
        return filter;
      });
    return query.watch();
  }

  /// Watches a single account by [id]; emits null when it does not exist.
  Stream<Account?> watchAccountById(String id) {
    return (select(
      accounts,
    )..where((a) => a.id.equals(id))).watchSingleOrNull();
  }

  /// Inserts an account and returns its generated UUID.
  Future<String> createAccount({
    required String name,
    required AccountType type,
    required String currencyCode,
    int openingBalanceMinor = 0,
    DateTime? openingDate,
    int? creditLimitMinor,
    int? billingDay,
    int? dueDay,
    String? color,
    String? icon,
    int sortOrder = 0,
  }) async {
    final id = const Uuid().v4();
    await into(accounts).insert(
      AccountsCompanion.insert(
        id: id,
        name: name,
        type: type,
        currencyCode: currencyCode,
        openingBalanceMinor: openingBalanceMinor,
        openingDate: openingDate ?? DateTime.now(),
        creditLimitMinor: Value(creditLimitMinor),
        billingDay: Value(billingDay),
        dueDay: Value(dueDay),
        color: Value(color),
        icon: Value(icon),
        sortOrder: Value(sortOrder),
      ),
    );
    return id;
  }

  /// One-shot fetch of the account with [id]; null when it does not exist.
  Future<Account?> getAccount(String id) {
    return (select(accounts)..where((a) => a.id.equals(id))).getSingleOrNull();
  }

  /// One-shot fetch of all accounts ordered by [Accounts.sortOrder],
  /// then name.
  ///
  /// Archived accounts are excluded unless [includeArchived] is true.
  Future<List<Account>> getAccounts({bool includeArchived = false}) {
    final query =
        select(accounts)
          ..orderBy([
            (a) => OrderingTerm.asc(a.sortOrder),
            (a) => OrderingTerm.asc(a.name),
          ])
          ..where((a) {
            Expression<bool> filter = const Constant(true);
            if (!includeArchived) {
              filter = filter & a.isArchived.equals(false);
            }
            return filter;
          });
    return query.get();
  }

  /// Updates the account with [id]; [companion] holds the changed fields.
  ///
  /// [Accounts.updatedAt] is always refreshed to now.
  Future<void> updateAccount(String id, AccountsCompanion companion) async {
    await (update(accounts)..where((a) => a.id.equals(id))).write(
      companion.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  /// Archives or unarchives the account with [id].
  Future<void> setAccountArchived(String id, {required bool archived}) async {
    await (update(accounts)..where((a) => a.id.equals(id))).write(
      AccountsCompanion(
        isArchived: Value(archived),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Rewrites [Accounts.sortOrder] to match [orderedIds] atomically.
  Future<void> reorderAccounts(List<String> orderedIds) async {
    await transaction(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        await (update(
          accounts,
        )..where((a) => a.id.equals(orderedIds[i]))).write(
          AccountsCompanion(
            sortOrder: Value(i),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
    });
  }

  /// Hard-deletes the account with [id].
  Future<void> deleteAccount(String id) async {
    await (delete(accounts)..where((a) => a.id.equals(id))).go();
  }
}
