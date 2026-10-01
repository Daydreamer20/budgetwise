import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:budgetwise/features/import_export/domain/import_row.dart';
import 'package:budgetwise/l10n/app_localizations.dart';

/// Localizes [ImportConfigError] values (config problems that block the
/// preview).
String importConfigErrorText(AppLocalizations l10n, ImportConfigError error) =>
    switch (error) {
      ImportConfigError.dateColumnRequired =>
        l10n.importConfigErrorDateColumnRequired,
      ImportConfigError.amountColumnRequired =>
        l10n.importConfigErrorAmountColumnRequired,
      ImportConfigError.debitCreditColumnsRequired =>
        l10n.importConfigErrorDebitCreditColumnsRequired,
      ImportConfigError.typeColumnRequired =>
        l10n.importConfigErrorTypeColumnRequired,
      ImportConfigError.separatorConflict =>
        l10n.importConfigErrorSeparatorConflict,
      ImportConfigError.dateFormatRequired =>
        l10n.importConfigErrorDateFormatRequired,
      ImportConfigError.columnOutOfRange =>
        l10n.importConfigErrorColumnOutOfRange,
      ImportConfigError.targetAccountRequired =>
        l10n.importConfigErrorTargetAccountRequired,
      ImportConfigError.noDataRows => l10n.importConfigErrorNoDataRows,
    };

/// Localizes an [ImportRowError] for data row number [row] (1-based).
String importRowErrorText(
  AppLocalizations l10n,
  ImportRowError error,
  int row,
) => switch (error) {
  ImportRowError.emptyDate => l10n.importRowErrorEmptyDate(row),
  ImportRowError.invalidDate => l10n.importRowErrorInvalidDate(row),
  ImportRowError.emptyAmount => l10n.importRowErrorEmptyAmount(row),
  ImportRowError.invalidAmount => l10n.importRowErrorInvalidAmount(row),
  ImportRowError.zeroAmount => l10n.importRowErrorZeroAmount(row),
  ImportRowError.negativeAmount => l10n.importRowErrorNegativeAmount(row),
  ImportRowError.ambiguousAmount => l10n.importRowErrorAmbiguousAmount(row),
  ImportRowError.emptyType => l10n.importRowErrorEmptyType(row),
  ImportRowError.unmappedType => l10n.importRowErrorUnmappedType(row),
  ImportRowError.transferNotSupported =>
    l10n.importRowErrorTransferNotSupported(row),
  ImportRowError.unknownAccount => l10n.importRowErrorUnknownAccount(row),
};

/// Localizes an [ImportRowWarning] for data row number [row] (1-based).
String importRowWarningText(
  AppLocalizations l10n,
  ImportRowWarning warning,
  int row,
  String? unknownCategoryName,
) => switch (warning) {
  ImportRowWarning.unknownCategory => l10n.importRowWarningUnknownCategory(
    unknownCategoryName ?? '',
    row,
  ),
};
