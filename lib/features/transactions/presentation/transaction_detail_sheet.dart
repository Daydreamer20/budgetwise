import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail.dart';
import 'package:flutter/material.dart';

/// Detail sheet for a single transaction.
///
/// A thin modal wrapper around [TransactionDetail]: the sheet chrome
/// (safe area + padding + dismissal) lives here so the same detail body
/// can be reused in the two-pane layout's right pane.
class TransactionDetailSheet extends StatelessWidget {
  /// Creates the sheet for the transaction with [transactionId].
  const new({required this.transactionId, super.key});

  /// Id of the transaction to show.
  final String transactionId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: TransactionDetail(
          transactionId: transactionId,
          onDeleted: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}
