import 'package:budgetwise/features/backup/data/auto_backup_engine.dart';
import 'package:budgetwise/features/backup/presentation/auto_backup_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('autoBackupErrorMessage (error UX audit)', () {
    test('maps known codes to their own localized messages', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        autoBackupErrorMessage(l10n, AutoBackupErrorCodes.folderUnwritable),
        equals(l10n.autoBackupErrorFolderUnwritable),
      );
      expect(
        autoBackupErrorMessage(l10n, AutoBackupErrorCodes.backupFailed),
        equals(l10n.autoBackupErrorBackupFailed),
      );
    });

    test('unknown and null codes get the generic message, never the code', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      for (final code in <String?>['nope', '', null]) {
        final message = autoBackupErrorMessage(l10n, code);
        expect(message, equals(l10n.autoBackupErrorUnknown));
        // The raw code must never leak into the user-facing message.
        if (code != null && code.isNotEmpty) {
          expect(message, isNot(contains(code)));
        }
      }
    });
  });
}
