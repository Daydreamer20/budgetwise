import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/import_export/data/import_service.dart';
import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:budgetwise/features/import_export/domain/csv_detect.dart';
import 'package:budgetwise/features/import_export/domain/import_amounts.dart';
import 'package:budgetwise/features/import_export/domain/import_config.dart';
import 'package:budgetwise/features/import_export/domain/import_dates.dart';
import 'package:budgetwise/features/import_export/domain/import_row.dart';
import 'package:budgetwise/features/import_export/presentation/widgets/import_error_texts.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Common date patterns offered as presets.
const List<String> importDatePresets = [
  ImportDateFormats.iso,
  'dd.MM.yyyy',
  'MM/dd/yyyy',
  'dd-MM-yyyy',
  'yyyy/MM/dd',
];

/// Step 2: format options, column mapping, and a live sample preview.
class ImportMappingStep extends ConsumerStatefulWidget {
  /// Creates the step.
  const new({super.key});

  @override
  ConsumerState<ImportMappingStep> createState() => _ImportMappingStepState();
}

class _ImportMappingStepState extends ConsumerState<ImportMappingStep> {
  late final TextEditingController _patternController;

  @override
  void initState() {
    super.initState();
    _patternController = TextEditingController(
      text: ref.read(importWizardProvider).config.dateFormatPattern,
    );
  }

  @override
  void dispose() {
    _patternController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(importWizardProvider);
    final controller = ref.read(importWizardProvider.notifier);
    final config = state.config;
    final columnCount = state.allRows.fold<int>(
      0,
      (max, row) => row.length > max ? row.length : max,
    );
    final accountsAsync = ref.watch(importTargetAccountsProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _configErrorBanner(context, ref, l10n, state),
        _SectionTitle(text: l10n.importSectionFormat),
        _enumPicker<ImportDelimiterOption>(
          label: l10n.importDelimiter,
          value: config.delimiterOption,
          options: ImportDelimiterOption.values,
          labelFor: (o) => _delimiterLabel(l10n, o, state.detectedDelimiter),
          onChanged: (o) => o == null
              ? null
              : controller.updateConfig(config.copyWith(delimiterOption: o)),
        ),
        SwitchListTile(
          title: Text(l10n.importHasHeader),
          value: config.hasHeader,
          onChanged: (v) =>
              controller.updateConfig(config.copyWith(hasHeader: v)),
          contentPadding: EdgeInsets.zero,
        ),
        accountsAsync.when(
          data: (accounts) => _enumPicker<String?>(
            label: l10n.importTargetAccount,
            value: state.targetAccountId,
            options: [null, ...accounts.map((a) => a.id)],
            labelFor: (id) => id == null
                ? l10n.importSelectAccount
                : _accountLabel(accounts, id),
            onChanged: controller.setTargetAccount,
          ),
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => const SizedBox.shrink(),
        ),
        Text(
          l10n.importTargetAccountHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        _dateFormatPicker(context, l10n, controller, config),
        _enumPicker<AmountColumnMode>(
          label: l10n.importAmountMode,
          value: config.amountMode,
          options: AmountColumnMode.values,
          labelFor: (m) => m == AmountColumnMode.decimal
              ? l10n.importAmountModeDecimal
              : l10n.importAmountModeMinor,
          onChanged: (m) => m == null
              ? null
              : controller.updateConfig(config.copyWith(amountMode: m)),
        ),
        if (config.amountMode == AmountColumnMode.decimal) ...[
          _enumPicker<DecimalSeparator>(
            label: l10n.importDecimalSeparator,
            value: config.decimalSeparator,
            options: DecimalSeparator.values,
            labelFor: (s) => s == DecimalSeparator.dot ? '.' : ',',
            onChanged: (s) => s == null
                ? null
                : controller.updateConfig(config.copyWith(decimalSeparator: s)),
          ),
          _enumPicker<ThousandsSeparator>(
            label: l10n.importThousandsSeparator,
            value: config.thousandsSeparator,
            options: ThousandsSeparator.values,
            labelFor: (s) => _thousandsLabel(l10n, s),
            onChanged: (s) => s == null
                ? null
                : controller.updateConfig(
                    config.copyWith(thousandsSeparator: s),
                  ),
          ),
        ],
        _enumPicker<SignConvention>(
          label: l10n.importSignConvention,
          value: config.signConvention,
          options: SignConvention.values,
          labelFor: (s) => _signLabel(l10n, s),
          onChanged: (s) => s == null
              ? null
              : controller.updateConfig(config.copyWith(signConvention: s)),
        ),
        const SizedBox(height: 8),
        _SectionTitle(text: l10n.importSectionColumns),
        _columnPicker(
          l10n: l10n,
          label: l10n.importColumnDate,
          value: config.dateColumn,
          columnCount: columnCount,
          headers: state.headers,
          allowNone: false,
          onChanged: (v) =>
              controller.updateConfig(config.copyWith(dateColumn: () => v)),
        ),
        if (config.signConvention == SignConvention.debitCredit) ...[
          _columnPicker(
            l10n: l10n,
            label: l10n.importColumnDebit,
            value: config.debitColumn,
            columnCount: columnCount,
            headers: state.headers,
            allowNone: true,
            onChanged: (v) =>
                controller.updateConfig(config.copyWith(debitColumn: () => v)),
          ),
          _columnPicker(
            l10n: l10n,
            label: l10n.importColumnCredit,
            value: config.creditColumn,
            columnCount: columnCount,
            headers: state.headers,
            allowNone: true,
            onChanged: (v) =>
                controller.updateConfig(config.copyWith(creditColumn: () => v)),
          ),
        ] else
          _columnPicker(
            l10n: l10n,
            label: l10n.importColumnAmount,
            value: config.amountColumn,
            columnCount: columnCount,
            headers: state.headers,
            allowNone: false,
            onChanged: (v) =>
                controller.updateConfig(config.copyWith(amountColumn: () => v)),
          ),
        if (config.signConvention == SignConvention.positive) ...[
          _enumPicker<ImportTypeSource>(
            label: l10n.importTypeSource,
            value: config.typeSource,
            options: ImportTypeSource.values,
            labelFor: (s) => s == ImportTypeSource.fixed
                ? l10n.importTypeFixed
                : l10n.importTypeColumn,
            onChanged: (s) => s == null
                ? null
                : controller.updateConfig(config.copyWith(typeSource: s)),
          ),
          if (config.typeSource == ImportTypeSource.fixed)
            _enumPicker<TransactionType>(
              label: l10n.importTypeSource,
              value: config.fixedType,
              options: TransactionType.values,
              labelFor: (t) => _typeLabel(l10n, t),
              onChanged: (t) => t == null
                  ? null
                  : controller.updateConfig(config.copyWith(fixedType: t)),
            )
          else ...[
            _columnPicker(
              l10n: l10n,
              label: l10n.importColumnType,
              value: config.typeColumn,
              columnCount: columnCount,
              headers: state.headers,
              allowNone: false,
              onChanged: (v) =>
                  controller.updateConfig(config.copyWith(typeColumn: () => v)),
            ),
            _typeValueMapping(context, l10n, controller, state),
          ],
        ],
        _columnPicker(
          l10n: l10n,
          label: l10n.importColumnPayee,
          value: config.payeeColumn,
          columnCount: columnCount,
          headers: state.headers,
          allowNone: true,
          onChanged: (v) =>
              controller.updateConfig(config.copyWith(payeeColumn: () => v)),
        ),
        _columnPicker(
          l10n: l10n,
          label: l10n.importColumnNote,
          value: config.noteColumn,
          columnCount: columnCount,
          headers: state.headers,
          allowNone: true,
          onChanged: (v) =>
              controller.updateConfig(config.copyWith(noteColumn: () => v)),
        ),
        _columnPicker(
          l10n: l10n,
          label: l10n.importColumnCategory,
          value: config.categoryColumn,
          columnCount: columnCount,
          headers: state.headers,
          allowNone: true,
          onChanged: (v) =>
              controller.updateConfig(config.copyWith(categoryColumn: () => v)),
        ),
        _columnPicker(
          l10n: l10n,
          label: l10n.importColumnAccount,
          value: config.accountColumn,
          columnCount: columnCount,
          headers: state.headers,
          allowNone: true,
          onChanged: (v) =>
              controller.updateConfig(config.copyWith(accountColumn: () => v)),
        ),
        const SizedBox(height: 8),
        _SectionTitle(text: l10n.importSampleRows),
        _sampleRows(context, ref, l10n, state),
      ],
    );
  }

  /// Date preset dropdown + custom pattern field.
  Widget _dateFormatPicker(
    BuildContext context,
    AppLocalizations l10n,
    ImportWizardController controller,
    ImportConfig config,
  ) {
    final isCustom = !importDatePresets.contains(config.dateFormatPattern);
    if (_patternController.text != config.dateFormatPattern) {
      _patternController.text = config.dateFormatPattern;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String?>(
          decoration: InputDecoration(labelText: l10n.importDateFormat),
          initialValue: isCustom ? null : config.dateFormatPattern,
          items: [
            for (final preset in importDatePresets)
              DropdownMenuItem<String?>(value: preset, child: Text(preset)),
            DropdownMenuItem<String?>(child: Text(l10n.importDateFormatCustom)),
          ],
          onChanged: (value) {
            if (value == null) {
              controller.updateConfig(
                config.copyWith(dateFormatPattern: _patternController.text),
              );
            } else {
              controller.updateConfig(
                config.copyWith(dateFormatPattern: value),
              );
            }
          },
        ),
        if (isCustom)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextField(
              controller: _patternController,
              decoration: InputDecoration(
                labelText: l10n.importCustomPattern,
                hintText: l10n.importCustomPatternHint,
              ),
              onChanged: (value) => controller.updateConfig(
                config.copyWith(dateFormatPattern: value),
              ),
            ),
          ),
      ],
    );
  }

  /// Per-value expense/income mapping for a type column.
  Widget _typeValueMapping(
    BuildContext context,
    AppLocalizations l10n,
    ImportWizardController controller,
    ImportWizardState state,
  ) {
    final typeColumn = state.config.typeColumn;
    if (typeColumn == null) return const SizedBox.shrink();
    final values =
        state.dataRows
            .map((row) => typeColumn < row.length ? row[typeColumn].trim() : '')
            .where((v) => v.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    if (values.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final value in values)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<TransactionType?>(
                    decoration: const InputDecoration(isDense: true),
                    initialValue: state.config.typeValueMap[value],
                    items: [
                      DropdownMenuItem<TransactionType?>(
                        child: Text(l10n.importTypeValueUnmapped),
                      ),
                      DropdownMenuItem<TransactionType?>(
                        value: TransactionType.expense,
                        child: Text(l10n.importTypeExpense),
                      ),
                      DropdownMenuItem<TransactionType?>(
                        value: TransactionType.income,
                        child: Text(l10n.importTypeIncome),
                      ),
                    ],
                    onChanged: (type) => controller.setTypeValue(value, type),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// First five data rows mapped with the current config.
  Widget _sampleRows(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ImportWizardState state,
  ) {
    final accounts = ref.watch(importTargetAccountsProvider).value;
    final currency = accounts == null
        ? 'USD'
        : accounts
                  .where((a) => a.id == state.targetAccountId)
                  .map((a) => a.currencyCode)
                  .firstOrNull ??
              'USD';
    final rows = state.dataRows.take(5).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          _sampleRow(context, l10n, state, rows[i], i, currency),
      ],
    );
  }

  Widget _sampleRow(
    BuildContext context,
    AppLocalizations l10n,
    ImportWizardState state,
    List<String> cells,
    int index,
    String currency,
  ) {
    final row = mapImportRow(
      cells: cells,
      config: state.config,
      currencyCode: currency,
      sourceIndex: index,
    );
    final theme = Theme.of(context);
    final draft = row.draft;
    final title = draft != null
        ? (draft.payee ?? draft.note ?? l10n.importNoColumn)
        : l10n.importNoColumn;
    final subtitle = draft == null
        ? row.errors
              .map((e) => importRowErrorText(l10n, e, index + 1))
              .join(' ')
        : _isoDate(draft.date);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        draft == null
            ? Icons.error_outline
            : row.warnings.isNotEmpty
            ? Icons.warning_amber_outlined
            : draft.type == TransactionType.expense
            ? Icons.arrow_downward
            : Icons.arrow_upward,
        color: draft == null
            ? theme.colorScheme.error
            : row.warnings.isNotEmpty
            ? theme.colorScheme.tertiary
            : draft.type == TransactionType.expense
            ? theme.colorScheme.error
            : theme.colorScheme.primary,
      ),
      title: Text(title, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, overflow: TextOverflow.ellipsis, maxLines: 2),
      trailing: draft == null
          ? null
          : MoneyText(minorUnits: draft.amountMinor, currencyCode: currency),
    );
  }

  String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _accountLabel(List<Account> accounts, String id) =>
      accounts.firstWhere((a) => a.id == id).name;

  String _delimiterLabel(
    AppLocalizations l10n,
    ImportDelimiterOption option,
    CsvDelimiter? detected,
  ) => switch (option) {
    ImportDelimiterOption.auto =>
      detected == null
          ? l10n.importDelimiterAuto
          : '${l10n.importDelimiterAuto} (${_delimiterName(l10n, detected)})',
    ImportDelimiterOption.comma => l10n.importDelimiterComma,
    ImportDelimiterOption.semicolon => l10n.importDelimiterSemicolon,
    ImportDelimiterOption.tab => l10n.importDelimiterTab,
  };

  String _delimiterName(AppLocalizations l10n, CsvDelimiter delimiter) =>
      switch (delimiter) {
        CsvDelimiter.comma => l10n.importDelimiterComma,
        CsvDelimiter.semicolon => l10n.importDelimiterSemicolon,
        CsvDelimiter.tab => l10n.importDelimiterTab,
      };

  String _thousandsLabel(AppLocalizations l10n, ThousandsSeparator s) =>
      switch (s) {
        ThousandsSeparator.none => l10n.importThousandsNone,
        ThousandsSeparator.comma => ',',
        ThousandsSeparator.dot => '.',
        ThousandsSeparator.space => l10n.importThousandsSpace,
        ThousandsSeparator.apostrophe => l10n.importThousandsApostrophe,
      };

  String _signLabel(AppLocalizations l10n, SignConvention s) => switch (s) {
    SignConvention.signed => l10n.importSignSigned,
    SignConvention.debitCredit => l10n.importSignDebitCredit,
    SignConvention.positive => l10n.importSignPositive,
  };

  String _typeLabel(AppLocalizations l10n, TransactionType t) =>
      t == TransactionType.expense
      ? l10n.importTypeExpense
      : l10n.importTypeIncome;
}

/// Config problems from a failed preview, shown above the form.
Widget _configErrorBanner(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
  ImportWizardState state,
) {
  final error = state.preview?.error;
  final List<ImportConfigError> errors;
  if (error is ImportValidationException) {
    errors = error.errors;
  } else if (error != null) {
    return _Banner(
      icon: Icons.error_outline,
      text: l10n.importPreviewFailed,
      isError: true,
    );
  } else {
    return const SizedBox.shrink();
  }
  if (errors.isEmpty) return const SizedBox.shrink();
  return _Banner(
    icon: Icons.error_outline,
    text: errors.map((e) => importConfigErrorText(l10n, e)).join('\n'),
    isError: true,
  );
}

class _Banner extends StatelessWidget {
  const new({required this.icon, required this.text, required this.isError});

  final IconData icon;
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final background = isError
        ? colorScheme.errorContainer
        : colorScheme.surfaceContainerHigh;
    final foreground = isError
        ? colorScheme.onErrorContainer
        : colorScheme.onSurface;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: TextStyle(color: foreground)),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }
}

Widget _enumPicker<T>({
  required String label,
  required T value,
  required List<T> options,
  required String Function(T) labelFor,
  required ValueChanged<T?> onChanged,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: DropdownButtonFormField<T>(
      decoration: InputDecoration(labelText: label),
      initialValue: value,
      items: [
        for (final option in options)
          DropdownMenuItem<T>(
            value: option,
            child: Text(labelFor(option), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    ),
  );
}

Widget _columnPicker({
  required AppLocalizations l10n,
  required String label,
  required int? value,
  required int columnCount,
  required List<String>? headers,
  required bool allowNone,
  required ValueChanged<int?> onChanged,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: DropdownButtonFormField<int?>(
      decoration: InputDecoration(labelText: label),
      initialValue: value,
      items: [
        if (allowNone) DropdownMenuItem<int?>(child: Text(l10n.importNoColumn)),
        for (var i = 0; i < columnCount; i++)
          DropdownMenuItem<int?>(
            value: i,
            child: Text(
              headers != null && i < headers.length && headers[i].isNotEmpty
                  ? headers[i]
                  : l10n.importColumnNumbered(i + 1),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    ),
  );
}
