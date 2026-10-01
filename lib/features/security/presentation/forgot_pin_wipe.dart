import 'dart:async';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/data/wipe_service.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The "forgot PIN" escape hatch.
///
/// There is no PIN recovery by design (only a salted hash is stored —
/// nothing to recover the PIN from), so forgetting the PIN means
/// starting over. The flow requires two explicit confirmations, then
/// wipes all app data ([WipeService.wipeAll]), resets the in-memory lock
/// state, and restarts into the setup wizard.
Future<void> showForgotPinWipeFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final first = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.lockForgotTitle),
      content: Text(l10n.lockForgotBody1),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.accountsCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.lockForgotContinue),
        ),
      ],
    ),
  );
  if (first != true || !context.mounted) return;

  final second = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.lockForgotTitle2),
      content: Text(l10n.lockForgotBody2),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.accountsCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.lockForgotConfirm),
        ),
      ],
    ),
  );
  if (second != true || !context.mounted) return;

  // Wipe behind a modal progress indicator; the flow cannot be
  // dismissed midway.
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text(l10n.lockWiping)),
          ],
        ),
      ),
    ),
  );
  try {
    await ref.read(wipeServiceProvider).wipeAll();
  } finally {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  // The lock is gone with the data; drop the closed database so the
  // next read reopens a fresh one, then restart into the setup wizard.
  ref.read(appLockProvider.notifier).handleDataWipe();
  ref.invalidate(appDatabaseProvider);
  if (context.mounted) {
    context.go('/onboarding');
  }
}
