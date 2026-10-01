import 'dart:async';

import 'package:budgetwise/features/demo/data/demo_mode.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Enters demo mode behind a modal progress indicator.
///
/// Seeding a few hundred rows takes a moment; the dialog keeps the UI
/// honest while [DemoModeController.enterDemo] runs. On failure a
/// localized SnackBar is shown and the app stays on the real database.
Future<void> enterDemoMode(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text(l10n.demoPreparing)),
          ],
        ),
      ),
    ),
  );
  try {
    await ref.read(demoModeControllerProvider).enterDemo();
  } on Object catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.demoSeedFailed)));
    }
  } finally {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }
}
