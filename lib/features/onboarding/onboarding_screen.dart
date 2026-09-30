import 'package:budgetwise/core/widgets/placeholder_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Placeholder for the onboarding flow (Phase 0, Task 5).
///
/// Real onboarding lands in Phase 7.
class OnboardingScreen extends StatelessWidget {
  /// Creates the onboarding placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: AppLocalizations.of(context)!.screenOnboarding,
      icon: Icons.rocket_launch_outlined,
    );
  }
}
