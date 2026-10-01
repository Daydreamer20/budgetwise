import 'package:budgetwise/core/database/app_database.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// File name of the demo sandbox database.
///
/// The production database is opened as `budgetwise` (see
/// `AppDatabase.open`); the demo sandbox opens a *separate* file under
/// this name, so demo writes can never touch the real database file.
const String demoDatabaseName = 'demo';

/// Whether the app is currently running in the demo sandbox.
///
/// In-memory only — never persisted. The app always starts on the real
/// database; demo mode is entered explicitly and left explicitly.
final StateProvider<bool> demoModeActiveProvider = StateProvider<bool>(
  (ref) => false,
);

/// Opens the real database.
///
/// Overridden in tests with an in-memory database.
final Provider<AppDatabase Function()> realDatabaseOpenerProvider =
    Provider<AppDatabase Function()>((ref) => AppDatabase.open);

/// Opens the demo sandbox database.
///
/// Overridden in tests with an in-memory database.
final Provider<AppDatabase Function()> demoDatabaseOpenerProvider =
    Provider<AppDatabase Function()>(
      (ref) =>
          () => AppDatabase(driftDatabase(name: demoDatabaseName)),
    );
