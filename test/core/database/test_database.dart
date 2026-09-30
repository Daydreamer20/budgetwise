import 'package:budgetwise/core/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// Opens an in-memory database for tests.
AppDatabase openTestDatabase() {
  return AppDatabase(DatabaseConnection(NativeDatabase.memory()));
}
