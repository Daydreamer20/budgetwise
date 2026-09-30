import 'package:budgetwise/core/database/app_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's [AppDatabase], opened once per [ProviderScope].
///
/// Widget and unit tests override this with an in-memory instance
/// (see `test/core/database/test_database.dart`).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});
