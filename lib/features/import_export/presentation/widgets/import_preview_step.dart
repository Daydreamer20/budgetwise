import 'package:budgetwise/features/import_export/data/import_service.dart';
import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:budgetwise/features/import_export/presentation/widgets/import_error_texts.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Step 3: preview stats plus the per-row error report.
class ImportPreviewStep extends ConsumerWidget {
  /// Creates the step.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(importWizardProvider).preview;

    return preview!.when(
      data: (data) => _PreviewBody(preview: data),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _PreviewError(error: error),
    );
  }
}

/// Step 3 body: preview stats plus the per-row error report.
///
/// The error report is capped at [_errorPageSize] cards with a "show more"
/// button: a large import file can carry thousands of error rows, and
/// building every card eagerly would jank the step.
class _PreviewBody extends StatefulWidget {
  const new({required this.preview});

  final ImportPreview preview;

  @override
  State<_PreviewBody> createState() => _PreviewBodyState();
}

/// Initial (and incremental) error-report page size.
const int _errorPageSize = 100;

class _PreviewBodyState extends State<_PreviewBody> {
  int _visibleErrors = _errorPageSize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final preview = widget.preview;
    final errorRows = preview.rows
        .where((r) => r.row.errors.isNotEmpty)
        .toList();
    final visibleErrors = errorRows.take(_visibleErrors).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _StatChip(
              icon: Icons.check_circle_outline,
              text: l10n.importPreviewValid(preview.validCount),
              color: theme.colorScheme.primary,
            ),
            _StatChip(
              icon: Icons.error_outline,
              text: l10n.importPreviewErrors(errorRows.length),
              color: errorRows.isEmpty
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.error,
            ),
            _StatChip(
              icon: Icons.copy_outlined,
              text: l10n.importPreviewDuplicates(preview.duplicateCount),
              color: theme.colorScheme.tertiary,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(l10n.importPreviewHint, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        if (errorRows.isEmpty)
          ListTile(
            leading: Icon(
              Icons.check_circle_outline,
              color: theme.colorScheme.primary,
            ),
            title: Text(l10n.importNoErrors),
            contentPadding: EdgeInsets.zero,
          )
        else ...[
          for (final row in visibleErrors)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.importRowNumber(row.row.sourceIndex + 1),
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    for (final error in row.row.errors)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          importRowErrorText(
                            l10n,
                            error,
                            row.row.sourceIndex + 1,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                    for (final warning in row.row.warnings)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          importRowWarningText(
                            l10n,
                            warning,
                            row.row.sourceIndex + 1,
                            row.row.unknownCategoryName,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.tertiary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (errorRows.length > _visibleErrors)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: OutlinedButton(
                key: const Key('importPreviewShowMore'),
                onPressed: () =>
                    setState(() => _visibleErrors += _errorPageSize),
                child: Text(l10n.importPreviewShowMore),
              ),
            ),
        ],
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const new({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 18, color: color),
      label: Text(text),
    );
  }
}

class _PreviewError extends StatelessWidget {
  const new({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final err = error;
    final text = err is ImportValidationException
        ? err.errors.map((e) => importConfigErrorText(l10n, e)).join('\n')
        : l10n.importPreviewFailed;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}
