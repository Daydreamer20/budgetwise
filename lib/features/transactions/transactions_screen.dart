import 'package:budgetwise/core/widgets/placeholder_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Placeholder for the transactions tab (Phase 0, Task 5).
///
/// Real list + filters land in Phase 1.
class TransactionsScreen extends StatelessWidget {
  /// Creates the transactions placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: AppLocalizations.of(context)!.navTransactions,
      icon: Icons.receipt_long_outlined,
    );
  }
}
