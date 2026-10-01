import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/import_export/domain/import_amounts.dart';
import 'package:budgetwise/features/import_export/domain/import_dates.dart';
import 'package:meta/meta.dart';

/// Column-mapping and format configuration for one CSV import.
///
/// Immutable value object; the wizard edits it via [copyWith].
/// Validation ([validate]) returns machine-readable [ImportConfigError]s
/// that the UI maps to localized strings.
///
/// Pure Dart — no Flutter imports.
@immutable
class ImportConfig {
  /// Creates the configuration.
  const new({
    this.delimiterOption = ImportDelimiterOption.auto,
    this.hasHeader = true,
    this.dateColumn,
    this.dateFormatPattern = ImportDateFormats.iso,
    this.amountMode = AmountColumnMode.decimal,
    this.amountColumn,
    this.decimalSeparator = DecimalSeparator.dot,
    this.thousandsSeparator = ThousandsSeparator.none,
    this.signConvention = SignConvention.signed,
    this.debitColumn,
    this.creditColumn,
    this.typeSource = ImportTypeSource.fixed,
    this.typeColumn,
    this.typeValueMap = const {},
    this.fixedType = TransactionType.expense,
    this.payeeColumn,
    this.noteColumn,
    this.categoryColumn,
    this.accountColumn,
  });

  /// Guesses a mapping from header names (case-insensitive substring
  /// match, first match wins). Pure — the wizard applies it after
  /// picking a file so the user starts from a sensible mapping.
  new suggestForHeaders(List<String> headers)
    : delimiterOption = ImportDelimiterOption.auto,
      hasHeader = true,
      dateColumn = _findColumn(headers, _dateKeywords),
      dateFormatPattern = ImportDateFormats.iso,
      decimalSeparator = DecimalSeparator.dot,
      thousandsSeparator = ThousandsSeparator.none,
      debitColumn = _findColumn(headers, _debitKeywords),
      creditColumn = _findColumn(headers, _creditKeywords),
      amountMode = _findColumn(headers, _amountMinorKeywords) != null
          ? AmountColumnMode.minorUnits
          : AmountColumnMode.decimal,
      amountColumn = _findColumn(headers, _debitKeywords) == null
          ? (_findColumn(headers, _amountMinorKeywords) ??
                _findColumn(headers, _amountKeywords))
          : null,
      signConvention =
          _findColumn(headers, _debitKeywords) != null ||
              _findColumn(headers, _creditKeywords) != null
          ? SignConvention.debitCredit
          : SignConvention.signed,
      payeeColumn = _findColumn(headers, _payeeKeywords),
      noteColumn = _findColumn(headers, _noteKeywords),
      categoryColumn = _findColumn(headers, _categoryKeywords),
      accountColumn = _findColumn(headers, _accountKeywords),
      typeColumn = _findColumn(headers, _typeKeywords),
      typeSource = ImportTypeSource.fixed,
      typeValueMap = const {},
      fixedType = TransactionType.expense;

  /// First header index containing any of [keywords] (case-insensitive).
  static int? _findColumn(List<String> headers, List<String> keywords) {
    for (var i = 0; i < headers.length; i++) {
      final h = headers[i].toLowerCase();
      if (keywords.any(h.contains)) return i;
    }
    return null;
  }

  static const _dateKeywords = ['date', 'datum', 'fecha', 'buchung'];
  static const _debitKeywords = ['debit', 'withdrawal'];
  static const _creditKeywords = ['credit', 'deposit'];
  static const _amountMinorKeywords = ['amount_minor'];
  static const _amountKeywords = ['amount', 'betrag', 'importe'];
  static const _payeeKeywords = [
    'description',
    'payee',
    'merchant',
    'beschreibung',
    'concepto',
    'memo',
    'narrative',
    'details',
  ];
  static const _noteKeywords = ['note', 'notiz', 'reference', 'referenz'];
  static const _categoryKeywords = ['category', 'kategorie'];
  static const _accountKeywords = ['account', 'konto', 'cuenta'];
  static const _typeKeywords = ['type', 'typ', 'tipo'];

  /// Delimiter selection; [ImportDelimiterOption.auto] detects per file.
  final ImportDelimiterOption delimiterOption;

  /// Whether the first row is a header (not imported).
  final bool hasHeader;

  /// Date column index (required).
  final int? dateColumn;

  /// intl `DateFormat` pattern for the date column.
  final String dateFormatPattern;

  /// Whether the amount column holds decimals or integer minor units.
  final AmountColumnMode amountMode;

  /// Amount column index (decimal mode, non-debit/credit conventions).
  final int? amountColumn;

  /// Decimal separator inside amount cells.
  final DecimalSeparator decimalSeparator;

  /// Thousands separator inside amount cells.
  final ThousandsSeparator thousandsSeparator;

  /// How the amount column(s) determine expense vs income.
  final SignConvention signConvention;

  /// Debit (expense) amount column for [SignConvention.debitCredit].
  final int? debitColumn;

  /// Credit (income) amount column for [SignConvention.debitCredit].
  final int? creditColumn;

  /// Where the transaction type comes from under
  /// [SignConvention.positive].
  final ImportTypeSource typeSource;

  /// Type column index for [ImportTypeSource.column].
  final int? typeColumn;

  /// Maps distinct type-column values to expense/income.
  final Map<String, TransactionType> typeValueMap;

  /// Type used for every row under [SignConvention.positive] +
  /// [ImportTypeSource.fixed].
  final TransactionType fixedType;

  /// Optional payee/description column index.
  final int? payeeColumn;

  /// Optional note column index.
  final int? noteColumn;

  /// Optional category column index (matched by name).
  final int? categoryColumn;

  /// Optional account column index (matched by name, overrides the
  /// target account per row).
  final int? accountColumn;

  /// Copies with the given fields replaced.
  ImportConfig copyWith({
    ImportDelimiterOption? delimiterOption,
    bool? hasHeader,
    int? Function()? dateColumn,
    String? dateFormatPattern,
    AmountColumnMode? amountMode,
    int? Function()? amountColumn,
    DecimalSeparator? decimalSeparator,
    ThousandsSeparator? thousandsSeparator,
    SignConvention? signConvention,
    int? Function()? debitColumn,
    int? Function()? creditColumn,
    ImportTypeSource? typeSource,
    int? Function()? typeColumn,
    Map<String, TransactionType>? typeValueMap,
    TransactionType? fixedType,
    int? Function()? payeeColumn,
    int? Function()? noteColumn,
    int? Function()? categoryColumn,
    int? Function()? accountColumn,
  }) {
    return ImportConfig(
      delimiterOption: delimiterOption ?? this.delimiterOption,
      hasHeader: hasHeader ?? this.hasHeader,
      dateColumn: dateColumn != null ? dateColumn() : this.dateColumn,
      dateFormatPattern: dateFormatPattern ?? this.dateFormatPattern,
      amountMode: amountMode ?? this.amountMode,
      amountColumn: amountColumn != null ? amountColumn() : this.amountColumn,
      decimalSeparator: decimalSeparator ?? this.decimalSeparator,
      thousandsSeparator: thousandsSeparator ?? this.thousandsSeparator,
      signConvention: signConvention ?? this.signConvention,
      debitColumn: debitColumn != null ? debitColumn() : this.debitColumn,
      creditColumn: creditColumn != null ? creditColumn() : this.creditColumn,
      typeSource: typeSource ?? this.typeSource,
      typeColumn: typeColumn != null ? typeColumn() : this.typeColumn,
      typeValueMap: typeValueMap ?? this.typeValueMap,
      fixedType: fixedType ?? this.fixedType,
      payeeColumn: payeeColumn != null ? payeeColumn() : this.payeeColumn,
      noteColumn: noteColumn != null ? noteColumn() : this.noteColumn,
      categoryColumn: categoryColumn != null
          ? categoryColumn()
          : this.categoryColumn,
      accountColumn: accountColumn != null
          ? accountColumn()
          : this.accountColumn,
    );
  }

  /// All column indexes referenced by this config.
  List<int> get _referencedColumns => [
    for (final c in [
      dateColumn,
      amountColumn,
      debitColumn,
      creditColumn,
      typeColumn,
      payeeColumn,
      noteColumn,
      categoryColumn,
      accountColumn,
    ])
      ?c,
  ];

  /// Validates the config against a file with [columnCount] columns.
  ///
  /// Returns the list of problems (empty = valid). The UI maps each
  /// [ImportConfigError] to a localized message.
  List<ImportConfigError> validate(int columnCount) {
    final errors = <ImportConfigError>[];
    if (dateColumn == null) {
      errors.add(ImportConfigError.dateColumnRequired);
    }
    if (signConvention == SignConvention.debitCredit) {
      if (debitColumn == null && creditColumn == null) {
        errors.add(ImportConfigError.debitCreditColumnsRequired);
      }
    } else if (amountColumn == null) {
      errors.add(ImportConfigError.amountColumnRequired);
    }
    if (signConvention == SignConvention.positive &&
        typeSource == ImportTypeSource.column &&
        typeColumn == null) {
      errors.add(ImportConfigError.typeColumnRequired);
    }
    final decimalChar = decimalSeparator == DecimalSeparator.dot ? '.' : ',';
    final thousandsChar = switch (thousandsSeparator) {
      ThousandsSeparator.none => null,
      ThousandsSeparator.comma => ',',
      ThousandsSeparator.dot => '.',
      ThousandsSeparator.space => ' ',
      ThousandsSeparator.apostrophe => "'",
    };
    if (thousandsChar == decimalChar) {
      errors.add(ImportConfigError.separatorConflict);
    }
    if (dateFormatPattern.trim().isEmpty) {
      errors.add(ImportConfigError.dateFormatRequired);
    }
    for (final c in _referencedColumns) {
      if (c < 0 || c >= columnCount) {
        errors.add(ImportConfigError.columnOutOfRange);
        break;
      }
    }
    return errors;
  }
}

/// Delimiter selection for the import wizard.
enum ImportDelimiterOption {
  /// Auto-detect per file.
  auto,

  /// `,`
  comma,

  /// `;`
  semicolon,

  /// tab
  tab,
}

/// Whether an amount column holds decimals or integer minor units.
enum AmountColumnMode {
  /// Human-formatted decimals (`12.50`), parsed exactly via
  /// [parseImportAmount].
  decimal,

  /// Integer minor units (`1250`), the format the CSV export writes —
  /// re-importing an export is lossless.
  minorUnits,
}

/// How amount columns determine expense vs income.
enum SignConvention {
  /// One amount column carries the sign: negative = expense,
  /// positive = income.
  signed,

  /// Separate debit (expense) and credit (income) amount columns.
  debitCredit,

  /// Amounts are always positive; the type comes from [ImportTypeSource].
  positive,
}

/// Where the transaction type comes from under [SignConvention.positive].
enum ImportTypeSource {
  /// Every row uses [ImportConfig.fixedType].
  fixed,

  /// [ImportConfig.typeColumn] values map via [ImportConfig.typeValueMap].
  column,
}

/// Machine-readable config validation problems (UI-localized).
enum ImportConfigError {
  /// No date column selected.
  dateColumnRequired,

  /// No amount column selected.
  amountColumnRequired,

  /// Neither debit nor credit column selected.
  debitCreditColumnsRequired,

  /// Type-from-column selected but no type column.
  typeColumnRequired,

  /// Decimal and thousands separators are the same character.
  separatorConflict,

  /// Date format pattern is blank.
  dateFormatRequired,

  /// A referenced column index is outside the file's column count.
  columnOutOfRange,

  /// No target account selected (or it no longer exists).
  targetAccountRequired,

  /// The file contains no data rows.
  noDataRows,
}
