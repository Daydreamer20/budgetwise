import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/storage/app_directories.dart';
import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// App entry point.
///
/// The database file path and the SQLCipher key (if any) are resolved
/// before the widget tree builds so the database opener can stay
/// synchronous: [databaseFileProvider] is overridden with the resolved
/// file, and [databaseKeyProvider] is seeded from secure storage after
/// [probeDatabaseEncryptionKey] self-heals a stale key left by an
/// interrupted encryption-toggle migration.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer(
    overrides: [databaseFileProvider.overrideWithValue(await databaseFile())],
  );
  final keyStore = SecureDatabaseKeyStore();
  final effectiveKey = await probeDatabaseEncryptionKey(
    dbFile: container.read(databaseFileProvider),
    keyStore: keyStore,
  );
  container.read(databaseKeyProvider.notifier).state = effectiveKey;
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const BudgetWiseApp(),
    ),
  );
}
