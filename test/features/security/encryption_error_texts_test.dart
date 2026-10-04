import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/presentation/encryption_error_texts.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('databaseEncryptionErrorText (error UX audit)', () {
    test('every code maps to a distinct, non-empty localized message', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final messages = <String>{};
      for (final code in DatabaseEncryptionError.values) {
        final message = databaseEncryptionErrorText(l10n, code);
        expect(message, isNotEmpty, reason: 'message for $code');
        // No raw technical details: messages must not contain file paths,
        // SQLite jargon, or exception class names.
        expect(message, isNot(contains('/')));
        expect(message, isNot(contains('SqliteException')));
        expect(message, isNot(contains('PRAGMA')));
        messages.add(message);
      }
      expect(
        messages,
        hasLength(DatabaseEncryptionError.values.length),
        reason: 'each code deserves its own message',
      );
    });

    test('messages advise recovery where it matters', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        databaseEncryptionErrorText(l10n, DatabaseEncryptionError.cannotOpen),
        contains('backup'),
      );
      expect(
        databaseEncryptionErrorText(l10n, DatabaseEncryptionError.keyMismatch),
        contains('backup'),
      );
    });
  });
}
