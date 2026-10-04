import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/l10n/app_localizations.dart';

/// Localized, user-meaningful message for a database-encryption failure.
///
/// Maps each [DatabaseEncryptionError] code to its own string. Raw
/// SQLite errors and file paths never reach the user; the underlying
/// error stays on the exception's `cause` for logs/diagnostics only.
String databaseEncryptionErrorText(
  AppLocalizations l10n,
  DatabaseEncryptionError error,
) {
  return switch (error) {
    DatabaseEncryptionError.cannotOpen =>
      l10n.securityEncryptionErrorCannotOpen,
    DatabaseEncryptionError.keyMismatch =>
      l10n.securityEncryptionErrorKeyMismatch,
    DatabaseEncryptionError.exportFailed => l10n.securityEncryptionErrorExport,
    DatabaseEncryptionError.verificationFailed =>
      l10n.securityEncryptionErrorVerification,
    DatabaseEncryptionError.swapFailed => l10n.securityEncryptionErrorSwap,
    DatabaseEncryptionError.operationFailed =>
      l10n.securityEncryptionErrorGeneric,
  };
}
