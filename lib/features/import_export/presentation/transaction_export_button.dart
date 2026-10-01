import 'dart:async';

import 'package:budgetwise/features/import_export/data/export_providers.dart';
import 'package:budgetwise/features/import_export/data/exporter.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Export button on the transactions screen's app bar.
///
/// Exports the current transaction filter ([currentTransactionFilterProvider]
/// — the loaded month range, income + expense) as CSV and opens the
/// platform share sheet. Generation is pure Dart; the share goes through
/// [TransactionExporter], which widget tests override with a fake.
class TransactionExportButton extends ConsumerWidget {
  /// Creates the export button.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      key: const Key('transactionsExportCsv'),
      icon: const Icon(Icons.ios_share),
      tooltip: l10n.exportCsv,
      onPressed: () => unawaited(_exportCsv(context, ref)),
    );
  }
}

/// Runs the CSV export behind a modal progress indicator.
///
/// Failures surface as a localized SnackBar; the progress dialog is
/// always dismissed.
Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final navigator = Navigator.of(context, rootNavigator: true);
  final messenger = ScaffoldMessenger.of(context);
  final exporter = ref.read(transactionExporterProvider);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ExportProgress(message: l10n.exporting),
    ),
  );
  try {
    final data = await ref.read(transactionCsvExportDataProvider.future);
    final csv = exporter.buildCsv(data);
    await exporter.shareCsv(
      csv,
      transactionsCsvFilename(DateTime.now()),
      subject: l10n.exportCsv,
    );
  } on Object {
    messenger.showSnackBar(SnackBar(content: Text(l10n.exportFailed)));
  } finally {
    navigator.pop();
  }
}

/// Modal progress indicator shown while an export generates.
class _ExportProgress extends StatelessWidget {
  const new({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('transactionsExportProgress'),
      content: Row(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 16),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}
