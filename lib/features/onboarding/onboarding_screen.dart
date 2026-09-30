import 'package:budgetwise/core/widgets/placeholder_screen.dart';
import 'package:flutter/material.dart';

/// Placeholder for the onboarding flow (Phase 0, Task 5).
///
/// Real onboarding lands in Phase 7.
class OnboardingScreen extends StatelessWidget {
  /// Creates the onboarding placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(
      title: 'Onboarding',
      icon: Icons.rocket_launch_outlined,
    );
  }
}
