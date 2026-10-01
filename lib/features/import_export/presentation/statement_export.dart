import 'dart:async';

import 'package:budgetwise/features/import_export/data/export_providers.dart';
import 'package:budgetwise/features/import_export/data/exporter.dart';
import 'package:budgetwise/features/import_export/data/statement_pdf.dart';
import 'package:budgetwise/features/reports/data/report_pdf.dart';
import 'package:budgetwise/features/reports/presentation/report_period_picker.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Exports one account's statement PDF over the current transaction
/// filter's period and opens the platform share sheet.
///
/// Called from the account editor sheet's statement button. Every figure
/// comes from [accountStatementProvider], so the PDF's numbers match the
/// view model by construction. Runs behind a modal progress indicator;
/// failures surface as a localized SnackBar.
Future<void> exportAccountStatement({
  required BuildContext context,
  required WidgetRef ref,
  required String accountId,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final locale = Localizations.localeOf(context).toLanguageTag();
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
    final data = await ref.read(accountStatementProvider(accountId).future);
    // The PDF body respects the same privacy mode as the screen.
    final privacyEnabled = ref.read(privacyModeProvider).value ?? false;
    final period = ref.read(currentTransactionFilterProvider).period;
    final bytes = await exporter.generateStatementPdf(
      data: data,
      strings: _statementStrings(l10n),
      periodLabel: reportRangeLabel(period, locale, l10n),
      locale: locale,
      typeLabel: (type) => transactionTypeLabel(type, l10n),
      fonts: await _loadPdfFonts(),
      privacyEnabled: privacyEnabled,
    );
    await exporter.sharePdf(
      bytes,
      statementPdfFilename(DateTime.now(), data.accountName),
      subject: l10n.stmtTitle,
    );
  } on Object {
    messenger.showSnackBar(SnackBar(content: Text(l10n.exportFailed)));
  } finally {
    navigator.pop();
  }
}

/// Loads the subset TTFs embedded in the exported PDF.
///
/// A missing or unreadable asset must never break the export: on any
/// failure the PDF falls back to the pdf package's built-in fonts.
/// (Same assets the report PDF embeds.)
Future<ReportPdfFonts?> _loadPdfFonts() async {
  try {
    Future<Uint8List> load(String name) async {
      final data = await rootBundle.load('assets/fonts/$name');
      return data.buffer.asUint8List();
    }

    return ReportPdfFonts(
      regular: await load('NotoSansReport-Regular.ttf'),
      bold: await load('NotoSansReport-Bold.ttf'),
      fallback: await load('NotoSansReport-Arabic.ttf'),
    );
  } on Object {
    return null;
  }
}

/// Fills [StatementPdfStrings] from [AppLocalizations].
StatementPdfStrings _statementStrings(AppLocalizations l10n) =>
    StatementPdfStrings(
      title: l10n.stmtTitle,
      account: l10n.stmtAccount,
      currency: l10n.stmtCurrency,
      date: l10n.stmtDate,
      description: l10n.stmtDescription,
      type: l10n.stmtType,
      amount: l10n.stmtAmount,
      balance: l10n.stmtBalance,
      openingBalance: l10n.stmtOpeningBalance,
      closingBalance: l10n.stmtClosingBalance,
      noTransactions: l10n.stmtNoTransactions,
    );

/// Modal progress indicator shown while the statement generates.
class _ExportProgress extends StatelessWidget {
  const new({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('statementExportProgress'),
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
