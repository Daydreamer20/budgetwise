import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/categories_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/transactions/data/transfer_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// CategoriesDao from the app database.
///
/// UI reads categories through [categoriesStreamProvider], never this
/// directly.
final Provider<CategoriesDao> categoriesDaoProvider = Provider(
  (ref) => ref.watch(appDatabaseProvider).categoriesDao,
);

/// All live transactions, newest first.
final StreamProvider<List<Transaction>> transactionsStreamProvider =
    StreamProvider<List<Transaction>>((ref) {
      return ref.watch(transactionsDaoProvider).watchTransactions();
    });

/// One live transaction by `id`; emits null when it is gone.
final StreamProviderFamily<Transaction?, String> transactionStreamProvider =
    StreamProvider.family<Transaction?, String>((ref, id) {
      return ref.watch(transactionsDaoProvider).watchTransactionById(id);
    });

/// Live categories of `kind`, ordered by sortOrder then name.
final StreamProviderFamily<List<Category>, CategoryKind>
categoriesStreamProvider = StreamProvider.family<List<Category>, CategoryKind>((
  ref,
  kind,
) {
  return ref.watch(categoriesDaoProvider).watchCategories(kind: kind);
});

/// One live category by `id`; emits null when it is gone.
final StreamProviderFamily<Category?, String> categoryStreamProvider =
    StreamProvider.family<Category?, String>((ref, id) {
      return ref.watch(categoriesDaoProvider).watchCategoryById(id);
    });

/// TransferService on the app database.
///
/// UI records transfers through [TransferService.createTransfer] (never raw
/// DAO inserts) so validation and the atomic write stay in one place.
final Provider<TransferService> transferServiceProvider = Provider(
  (ref) => TransferService(ref.watch(appDatabaseProvider)),
);
