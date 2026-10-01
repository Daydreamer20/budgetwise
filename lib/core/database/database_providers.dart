import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/demo/data/demo_mode_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's [AppDatabase], opened once per [ProviderScope].
///
/// Demo-aware: while [demoModeActiveProvider] is true this resolves to
/// the separate demo database file (see [demoDatabaseName]), so the whole
/// UI transparently reads demo data; exiting demo mode rebuilds it back
/// onto the real database.
///
/// Widget and unit tests override the opener providers with in-memory
/// instances (see `test/core/database/test_database.dart`).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final open = ref.watch(demoModeActiveProvider)
      ? ref.watch(demoDatabaseOpenerProvider)
      : ref.watch(realDatabaseOpenerProvider);
  final db = open();
  ref.onDispose(db.close);
  return db;
});
