import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/storage/app_directories.dart';
import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/data/database_key_store.dart';
import 'package:budgetwise/features/settings/data/crash_reporting_providers.dart';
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
  // Crash-reporting opt-in (default OFF). With the toggle off, the
  // service is never started: no error handlers are installed, no journal
  // file is created, and no crash-reporting code path executes. The
  // settings toggle starts/stops the same provider instance live.
  if (await container.read(crashReportingSettingsProvider).isEnabled()) {
    await container.read(crashReportingServiceProvider).start();
  }
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const BudgetWiseApp(),
    ),
  );
}
