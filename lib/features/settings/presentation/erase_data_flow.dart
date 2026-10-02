import 'dart:async';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/data/wipe_service.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The settings danger-zone erase flow (PLAN.md A9).
///
/// Two explicit confirmations, then [WipeService.wipeAll] erases the
/// database, attachments, and secure-storage contents. Unlike the
/// forgot-PIN escape hatch (which shares the wipe mechanics), this flow
/// is framed as a deliberate settings action: after the wipe the app
/// restarts into the setup wizard.
Future<void> showEraseAllDataFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final first = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.settingsEraseDialogTitle),
      content: Text(l10n.settingsEraseDialogBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.accountsCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.settingsEraseContinue),
        ),
      ],
    ),
  );
  if (first != true || !context.mounted) return;

  final second = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.settingsEraseDialogTitle2),
      content: Text(l10n.settingsEraseDialogBody2),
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
          child: Text(l10n.settingsEraseConfirm),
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
            Expanded(child: Text(l10n.settingsEraseWorking)),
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
