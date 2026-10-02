import 'dart:convert';
import 'dart:typed_data';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/backup/data/backup_providers.dart';
import 'package:budgetwise/features/backup/presentation/backup_screen.dart';
import 'package:budgetwise/features/settings/presentation/settings_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/test_database.dart';

class _FakePicker implements BackupFilePicker {
  new(this.bytes);

  final Uint8List bytes;

  @override
  Future<PickedBackupFile?> pickBackup() async =>
      PickedBackupFile(name: 'backup.bwbackup', bytes: bytes);
}

Future<AppDatabase> _pumpBackupApp(
  WidgetTester tester, {
  required BackupFilePicker picker,
}) async {
  final db = openTestDatabase();
  final router = GoRouter(
    initialLocation: '/settings',
    routes: [
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/settings/backup',
        builder: (context, state) => const BackupScreen(),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        backupFilePickerProvider.overrideWithValue(picker),
      ],
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Opens the backup screen by tapping the settings row.
///
/// The settings home is long enough that the row starts offstage; scroll
/// it into view first (off-screen taps are silent no-ops).
Future<void> _openBackupScreen(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('Backup & restore'), 300);
  // Let Scrollable.ensureVisible's settling animation finish: the row can
  // otherwise sit just below the fold and the tap misses it.
  await tester.pumpAndSettle();
  await tester.tap(find.text('Backup & restore'));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('backupNowButton')), findsOneWidget);
}

void main() {
  group('BackupScreen UI seam', () {
    testWidgets('settings row navigates to the backup screen', (tester) async {
      final db = await _pumpBackupApp(
        tester,
        picker: _FakePicker(Uint8List(0)),
      );
      try {
        await tester.scrollUntilVisible(find.text('Backup & restore'), 300);
        expect(find.text('Backup & restore'), findsOneWidget);
        await _openBackupScreen(tester);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('automatic backups opens the settings sheet', (tester) async {
      final db = await _pumpBackupApp(
        tester,
        picker: _FakePicker(Uint8List(0)),
      );
      try {
        await _openBackupScreen(tester);
        await tester.tap(find.byKey(const Key('autoBackupButton')));
        await tester.pumpAndSettle();
        // The Task 4 settings sheet replaced the coming-soon placeholder.
        expect(find.text('Automatic backups'), findsWidgets);
        expect(find.textContaining('arrive in the next update'), findsNothing);
        expect(find.byKey(const Key('autoBackupToggle')), findsOneWidget);
        await tester.tap(find.byKey(const Key('autoBackupCloseButton')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('autoBackupToggle')), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('backup sheet validates the encryption password', (
      tester,
    ) async {
      final db = await _pumpBackupApp(
        tester,
        picker: _FakePicker(Uint8List(0)),
      );
      try {
        await _openBackupScreen(tester);
        await tester.tap(find.byKey(const Key('backupNowButton')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('backupEncryptSwitch')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('backupPasswordField')), findsOneWidget);

        // Empty password is rejected before any provider work happens.
        await tester.tap(find.byKey(const Key('backupSaveButton')));
        await tester.pumpAndSettle();
        expect(find.text('Enter a password'), findsOneWidget);

        // Mismatched confirmation is rejected the same way.
        await tester.enterText(
          find.byKey(const Key('backupPasswordField')),
          'secret-1',
        );
        await tester.enterText(
          find.byKey(const Key('backupPasswordConfirmField')),
          'secret-2',
        );
        await tester.tap(find.byKey(const Key('backupSaveButton')));
        await tester.pumpAndSettle();
        expect(find.text('Passwords do not match'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('restore with an invalid file shows a clear error', (
      tester,
    ) async {
      final db = await _pumpBackupApp(
        tester,
        picker: _FakePicker(
          Uint8List.fromList(utf8.encode('definitely not a backup')),
        ),
      );
      try {
        await _openBackupScreen(tester);
        await tester.tap(find.byKey(const Key('restoreButton')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('restoreErrorSnackBar')), findsOneWidget);
        expect(find.textContaining('not a BudgetWise backup'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
