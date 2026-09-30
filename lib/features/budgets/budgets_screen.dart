import 'package:budgetwise/core/widgets/placeholder_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Placeholder for the budgets tab (Phase 0, Task 5).
///
/// Real budget list lands in Phase 4.
class BudgetsScreen extends StatelessWidget {
  /// Creates the budgets placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: AppLocalizations.of(context)!.navBudgets,
      icon: Icons.pie_chart_outline,
    );
  }
}
