import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/import_export/data/import_file_source.dart';
import 'package:budgetwise/features/import_export/data/import_service.dart';
import 'package:budgetwise/features/import_export/domain/csv_decode.dart';
import 'package:budgetwise/features/import_export/domain/csv_detect.dart';
import 'package:budgetwise/features/import_export/domain/csv_parse.dart';
import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

/// Files larger than this are rejected with a clear error.
const int maxImportBytes = 10 * 1024 * 1024;

/// [ImportService] on the app database.
final importServiceProvider = Provider<ImportService>(
  (ref) => ImportService(ref.watch(appDatabaseProvider)),
);

/// Non-archived accounts for the target-account picker.
final importTargetAccountsProvider = StreamProvider<List<Account>>(
  (ref) => ref.watch(appDatabaseProvider).accountsDao.watchAccounts(),
);

/// File-level failures surfaced on the pick step (UI-localized).
enum ImportFileError {
  /// The file exceeds [maxImportBytes].
  tooLarge,

  /// The file could not be parsed as CSV.
  unreadable,
}

/// Wizard steps.
enum ImportWizardStep {
  /// Pick the file.
  file,

  /// Format, column mapping, target account.
  mapping,

  /// Row-level preview with the error report.
  preview,

  /// Review duplicates (include/exclude each).
  duplicates,

  /// Review summary and import.
  review,
}

/// Immutable state of the CSV import wizard.
@immutable
class ImportWizardState {
  /// Creates the state.
  const new({
    this.step = ImportWizardStep.file,
    this.fileName,
    this.fileText,
    this.allRows = const [],
    this.detectedDelimiter,
    this.config = const ImportConfig(),
    this.targetAccountId,
    this.preview,
    this.includedDuplicates = const <int>{},
    this.importing = false,
    this.importResult,
    this.fileError,
  });

  /// Current step.
  final ImportWizardStep step;

  /// Picked file name.
  final String? fileName;

  /// Decoded, line-ending-normalized file text.
  final String? fileText;

  /// All parsed rows (header included when [ImportConfig.hasHeader]).
  final List<List<String>> allRows;

  /// Delimiter found by auto-detection at pick time.
  final CsvDelimiter? detectedDelimiter;

  /// Column mapping + format configuration.
  final ImportConfig config;

  /// Chosen target account id.
  final String? targetAccountId;

  /// The prepared preview (loading/error while building).
  final AsyncValue<ImportPreview>? preview;

  /// `sourceIndex` values of duplicate rows the user chose to import.
  final Set<int> includedDuplicates;

  /// True while the commit is writing.
  final bool importing;

  /// Set after a successful import.
  final ImportResult? importResult;

  /// File-level failure from the pick step.
  final ImportFileError? fileError;

  /// Header row, or null when the file has no header.
  List<String>? get headers =>
      config.hasHeader && allRows.isNotEmpty ? allRows.first : null;

  /// Data rows (header excluded when [ImportConfig.hasHeader]).
  List<List<String>> get dataRows =>
      config.hasHeader && allRows.isNotEmpty ? allRows.sublist(1) : allRows;

  /// Whether a file is loaded.
  bool get hasFile => fileText != null;

  /// Copies with the given fields replaced. Nullable fields use
  /// functional parameters so null can be assigned explicitly.
  ImportWizardState copyWith({
    ImportWizardStep? step,
    String? Function()? fileName,
    String? Function()? fileText,
    List<List<String>>? allRows,
    CsvDelimiter? Function()? detectedDelimiter,
    ImportConfig? config,
    String? Function()? targetAccountId,
    AsyncValue<ImportPreview>? Function()? preview,
    Set<int>? includedDuplicates,
    bool? importing,
    ImportResult? Function()? importResult,
    ImportFileError? Function()? fileError,
  }) {
    return ImportWizardState(
      step: step ?? this.step,
      fileName: fileName != null ? fileName() : this.fileName,
      fileText: fileText != null ? fileText() : this.fileText,
      allRows: allRows ?? this.allRows,
      detectedDelimiter: detectedDelimiter != null
          ? detectedDelimiter()
          : this.detectedDelimiter,
      config: config ?? this.config,
      targetAccountId: targetAccountId != null
          ? targetAccountId()
          : this.targetAccountId,
      preview: preview != null ? preview() : this.preview,
      includedDuplicates: includedDuplicates ?? this.includedDuplicates,
      importing: importing ?? this.importing,
      importResult: importResult != null ? importResult() : this.importResult,
      fileError: fileError != null ? fileError() : this.fileError,
    );
  }
}

/// Drives the CSV import wizard: file picking, mapping, preview,
/// duplicate review, and the final commit.
///
/// One notifier per screen, per the architecture rules.
class ImportWizardController extends Notifier<ImportWizardState> {
  @override
  ImportWizardState build() => const ImportWizardState();

  ImportService get _service => ref.read(importServiceProvider);

  /// Opens the file picker and loads the chosen file.
  ///
  /// Applies the header-name mapping suggestion so the user starts from
  /// a sensible mapping. No-op when the user cancels.
  Future<void> pickFile() async {
    final picked = await ref.read(importFileSourceProvider).pickCsv();
    if (picked == null) return;
    if (picked.bytes.length > maxImportBytes) {
      state = state.copyWith(
        fileError: () => ImportFileError.tooLarge,
        fileName: () => null,
        fileText: () => null,
        allRows: const [],
        detectedDelimiter: () => null,
        preview: () => null,
        importResult: () => null,
      );
      return;
    }
    final text = decodeImportBytes(picked.bytes);
    final detected = detectDelimiter(text);
    List<List<String>> rows;
    try {
      rows = parseCsvRows(text, fieldDelimiter: delimiterChar(detected));
    } on ImportParseException {
      state = state.copyWith(
        fileError: () => ImportFileError.unreadable,
        fileName: () => null,
        fileText: () => null,
        allRows: const [],
        detectedDelimiter: () => null,
        preview: () => null,
        importResult: () => null,
      );
      return;
    }
    final headers = rows.isNotEmpty ? rows.first : const <String>[];
    state = state.copyWith(
      fileName: () => picked.name,
      fileText: () => text,
      allRows: rows,
      detectedDelimiter: () => detected,
      config: ImportConfig.suggestForHeaders(headers),
      fileError: () => null,
      preview: () => null,
      includedDuplicates: const <int>{},
      importResult: () => null,
    );
  }

  /// Replaces the config; re-parses when the delimiter selection
  /// changed and clears the preview (rebuilt on entering the step).
  void updateConfig(ImportConfig config) {
    final delimiterChanged =
        config.delimiterOption != state.config.delimiterOption;
    var allRows = state.allRows;
    if (delimiterChanged &&
        state.fileText != null &&
        state.detectedDelimiter != null) {
      allRows = parseCsvRows(
        state.fileText!,
        fieldDelimiter: delimiterChar(
          _effectiveDelimiter(config.delimiterOption, state.detectedDelimiter!),
        ),
      );
    }
    state = state.copyWith(
      config: config,
      allRows: allRows,
      preview: () => null,
    );
  }

  /// Chooses the target account; clears the preview (amounts parse into
  /// the account's currency).
  void setTargetAccount(String? accountId) {
    state = state.copyWith(
      targetAccountId: () => accountId,
      preview: () => null,
    );
  }

  /// Maps one distinct type-column value to a transaction type
  /// (null removes the mapping).
  void setTypeValue(String value, TransactionType? type) {
    final map = Map<String, TransactionType>.of(state.config.typeValueMap);
    if (type == null) {
      map.remove(value);
    } else {
      map[value] = type;
    }
    updateConfig(state.config.copyWith(typeValueMap: map));
  }

  /// Moves to [step].
  void goToStep(ImportWizardStep step) {
    state = state.copyWith(step: step);
  }

  /// Advances one step, building the preview when entering it.
  ///
  /// Returns false when the preview failed to build (the step does not
  /// advance).
  Future<bool> next() async {
    final next = ImportWizardStep.values[state.step.index + 1];
    if (next == ImportWizardStep.preview) {
      final ok = await buildPreview();
      if (!ok) return false;
    }
    state = state.copyWith(step: next);
    return true;
  }

  /// Goes back one step.
  void previous() {
    final prev = ImportWizardStep.values[state.step.index - 1];
    state = state.copyWith(step: prev);
  }

  /// (Re)builds the import preview via the service.
  Future<bool> buildPreview() async {
    state = state.copyWith(preview: () => const AsyncLoading());
    final preview = await AsyncValue.guard(
      () => _service.prepareImport(
        dataRows: state.dataRows,
        config: state.config,
        targetAccountId: state.targetAccountId ?? '',
      ),
    );
    state = state.copyWith(preview: () => preview);
    return preview.hasValue;
  }

  /// Toggles a duplicate row's inclusion in the final import.
  void toggleDuplicate(int sourceIndex) {
    final included = Set<int>.of(state.includedDuplicates);
    if (!included.remove(sourceIndex)) {
      included.add(sourceIndex);
    }
    state = state.copyWith(includedDuplicates: included);
  }

  /// Commits the import: every valid, non-excluded row in one DB
  /// transaction. Returns the result; throws on a write failure.
  Future<ImportResult> commit() async {
    final preview = state.preview?.value;
    if (preview == null) {
      throw StateError('Cannot commit without a preview.');
    }
    state = state.copyWith(importing: true);
    try {
      final result = await _service.commitImport(
        preview: preview,
        includedDuplicateIndexes: state.includedDuplicates,
      );
      state = state.copyWith(importResult: () => result);
      return result;
    } finally {
      state = state.copyWith(importing: false);
    }
  }

  /// Resets the wizard to pick another file.
  void reset() {
    state = const ImportWizardState();
  }

  CsvDelimiter _effectiveDelimiter(
    ImportDelimiterOption option,
    CsvDelimiter detected,
  ) => switch (option) {
    ImportDelimiterOption.auto => detected,
    ImportDelimiterOption.comma => CsvDelimiter.comma,
    ImportDelimiterOption.semicolon => CsvDelimiter.semicolon,
    ImportDelimiterOption.tab => CsvDelimiter.tab,
  };
}

/// The wizard controller.
final importWizardProvider =
    NotifierProvider<ImportWizardController, ImportWizardState>(
      ImportWizardController.new,
    );
