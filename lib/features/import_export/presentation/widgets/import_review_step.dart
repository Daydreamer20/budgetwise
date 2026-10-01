import 'package:budgetwise/features/import_export/data/import_service.dart';
import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Step 5: final summary, then the result of the import.
class ImportReviewStep extends ConsumerWidget {
  /// Creates the step.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(importWizardProvider);
    final result = state.importResult;
    if (result != null) {
      return _ResultBody(result: result);
    }
    final preview = state.preview?.value;
    if (preview == null) {
      return Center(child: Text(l10n.importPreviewFailed));
    }
    return _SummaryBody(preview: preview);
  }
}

class _SummaryBody extends ConsumerWidget {
  const new({required this.preview});

  final ImportPreview preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final toImport = _importableCount(preview, ref);
    final skipped = preview.rows.length - toImport;
    final accountName = _accountName(ref, preview.targetAccountId);
    final importing = ref.watch(
      importWizardProvider.select((s) => s.importing),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.fact_check_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.importReviewSummary(accountName, toImport),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _SummaryLine(
                  icon: Icons.check_circle_outline,
                  text: l10n.importPreviewValid(preview.validCount),
                ),
                const SizedBox(height: 4),
                _SummaryLine(
                  icon: Icons.copy_outlined,
                  text: l10n.importPreviewDuplicates(preview.duplicateCount),
                ),
                const SizedBox(height: 4),
                _SummaryLine(
                  icon: Icons.error_outline,
                  text: l10n.importPreviewErrors(preview.errorCount),
                ),
                if (skipped > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.importReviewSkipped(skipped),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (importing)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: LinearProgressIndicator(),
          ),
      ],
    );
  }

  int _importableCount(ImportPreview preview, WidgetRef ref) {
    final included = ref.read(importWizardProvider).includedDuplicates;
    var count = 0;
    for (final row in preview.rows) {
      if (row.row.draft == null || row.row.hasErrors) continue;
      if (row.isDuplicate && !included.contains(row.row.sourceIndex)) {
        continue;
      }
      count++;
    }
    return count;
  }

  String _accountName(WidgetRef ref, String accountId) {
    final accounts = ref.watch(importTargetAccountsProvider).value;
    if (accounts == null) return '';
    return accounts
            .where((a) => a.id == accountId)
            .map((a) => a.name)
            .firstOrNull ??
        '';
  }
}

class _SummaryLine extends StatelessWidget {
  const new({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [Icon(icon, size: 18), const SizedBox(width: 8), Text(text)],
    );
  }
}

class _ResultBody extends ConsumerWidget {
  const new({required this.result});

  final ImportResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final controller = ref.read(importWizardProvider.notifier);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 32),
        Icon(
          Icons.check_circle_outline,
          size: 72,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          l10n.importResult(result.insertedCount),
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        if (result.skippedCount > 0) ...[
          const SizedBox(height: 8),
          Text(
            l10n.importResultSkipped(result.skippedCount),
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 32),
        FilledButton(
          onPressed: controller.reset,
          child: Text(l10n.importStartOver),
        ),
      ],
    );
  }
}
