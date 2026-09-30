import 'package:budgetwise/core/widgets/placeholder_screen.dart';
import 'package:flutter/material.dart';

/// Placeholder for the reports tab (Phase 0, Task 5).
///
/// Real chart hub lands in Phase 6.
class ReportsScreen extends StatelessWidget {
  /// Creates the reports placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(
      title: 'Reports',
      icon: Icons.bar_chart_outlined,
    );
  }
}
