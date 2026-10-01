import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:budgetwise/features/import_export/domain/csv_detect.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Step 1: pick the CSV file and show what was detected.
class ImportFileStep extends ConsumerWidget {
  /// Creates the step.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(importWizardProvider);
    final controller = ref.read(importWizardProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          onPressed: controller.pickFile,
          icon: const Icon(Icons.upload_file_outlined),
          label: Text(l10n.importPickFile),
        ),
        const SizedBox(height: 16),
        if (state.fileError != null)
          _ErrorBanner(
            text: state.fileError == ImportFileError.tooLarge
                ? l10n.importFileTooLarge
                : l10n.importFileUnreadable,
          ),
        if (state.hasFile) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InfoRow(
                    icon: Icons.insert_drive_file_outlined,
                    text: l10n.importFileChosen(state.fileName ?? ''),
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.table_rows_outlined,
                    text: l10n.importFileRows(state.dataRows.length),
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.view_column_outlined,
                    text: l10n.importFileColumns(_columnCount(state.allRows)),
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.text_fields_outlined,
                    text: l10n.importDetectedDelimiter(
                      _delimiterLabel(l10n, state.detectedDelimiter),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.importSuggestedMapping,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ] else if (state.fileError == null)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 32),
              child: Text(
                l10n.importNoFile,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
      ],
    );
  }

  int _columnCount(List<List<String>> rows) =>
      rows.fold<int>(0, (max, row) => row.length > max ? row.length : max);

  String _delimiterLabel(AppLocalizations l10n, CsvDelimiter? delimiter) =>
      switch (delimiter) {
        CsvDelimiter.comma => l10n.importDelimiterComma,
        CsvDelimiter.semicolon => l10n.importDelimiterSemicolon,
        CsvDelimiter.tab => l10n.importDelimiterTab,
        null => l10n.importDelimiterAuto,
      };
}

class _InfoRow extends StatelessWidget {
  const new({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: colorScheme.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}
