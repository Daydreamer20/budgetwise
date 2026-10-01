import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/import_export/data/import_service.dart';
import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Step 4: review duplicates, choosing which to import anyway.
class ImportDuplicatesStep extends ConsumerWidget {
  /// Creates the step.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(importWizardProvider);
    final controller = ref.read(importWizardProvider.notifier);
    final preview = state.preview?.value;
    if (preview == null) {
      return Center(child: Text(l10n.importPreviewFailed));
    }
    final duplicates = preview.rows
        .where((r) => r.isDuplicate && r.row.draft != null && !r.row.hasErrors)
        .toList();
    if (duplicates.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.importDuplicatesEmpty, textAlign: TextAlign.center),
        ),
      );
    }
    final currencyCode = preview.currencyCode;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          l10n.importDuplicatesHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        for (final row in duplicates)
          _DuplicateTile(
            row: row,
            currencyCode: currencyCode,
            included: state.includedDuplicates.contains(row.row.sourceIndex),
            onChanged: (_) => controller.toggleDuplicate(row.row.sourceIndex),
          ),
      ],
    );
  }
}

class _DuplicateTile extends StatelessWidget {
  const new({
    required this.row,
    required this.currencyCode,
    required this.included,
    required this.onChanged,
  });

  final PreviewRow row;
  final String currencyCode;
  final bool included;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final draft = row.row.draft!;
    final title = draft.payee ?? draft.note ?? l10n.importNoColumn;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: CheckboxListTile(
        value: included,
        onChanged: onChanged,
        title: Text(title, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          l10n.importDuplicateSubtitle(
            _isoDate(draft.date),
            _duplicateReason(l10n),
            _typeLabel(l10n, draft.type),
          ),
          overflow: TextOverflow.ellipsis,
        ),
        secondary: MoneyText(
          minorUnits: draft.amountMinor,
          currencyCode: currencyCode,
        ),
      ),
    );
  }

  String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _duplicateReason(AppLocalizations l10n) => row.duplicateOfExisting
      ? l10n.importDuplicateExisting
      : l10n.importDuplicateWithinFile;

  String _typeLabel(AppLocalizations l10n, TransactionType type) =>
      type == TransactionType.expense
      ? l10n.importTypeExpense
      : l10n.importTypeIncome;
}
