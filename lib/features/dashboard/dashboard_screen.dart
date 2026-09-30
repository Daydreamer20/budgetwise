import 'package:budgetwise/core/widgets/placeholder_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Placeholder for the dashboard tab (Phase 0, Task 5).
///
/// Real month-overview content lands in Phase 3.
class DashboardScreen extends StatelessWidget {
  /// Creates the dashboard placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: AppLocalizations.of(context)!.navDashboard,
      icon: Icons.dashboard_outlined,
    );
  }
}
