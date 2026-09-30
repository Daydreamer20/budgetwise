import 'package:budgetwise/core/widgets/placeholder_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Placeholder for the lock screen (Phase 0, Task 5).
///
/// Real PIN/biometric lock lands in Phase 8.
class LockScreen extends StatelessWidget {
  /// Creates the lock-screen placeholder.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: AppLocalizations.of(context)!.screenLocked,
      icon: Icons.lock_outline,
    );
  }
}
