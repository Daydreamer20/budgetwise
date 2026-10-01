import 'dart:async';
import 'dart:typed_data';

import 'package:budgetwise/features/backup/data/backup_providers.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:budgetwise/features/backup/presentation/backup_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Backup & restore settings screen (`/settings/backup`).
///
/// Manual backup (save/share, optional password) and restore from a
/// backup file, plus the automatic-backup entry point whose scheduler
/// lands in Phase 6, Task 4.
class BackupScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _working = false;
  String? _password;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupTitle)),
      body: ListView(
        children: [
          ListTile(
            key: const Key('backupNowButton'),
            leading: const Icon(Icons.backup_outlined),
            title: Text(l10n.backupNow),
            subtitle: Text(l10n.backupNowSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: _working ? null : _openBackupSheet,
          ),
          const Divider(),
          ListTile(
            key: const Key('restoreButton'),
            leading: const Icon(Icons.restore_outlined),
            title: Text(l10n.restoreSectionTitle),
            subtitle: Text(l10n.restoreSubtitle),
            trailing: _working
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right),
            onTap: _working ? null : _startRestore,
          ),
          const Divider(),
          ListTile(
            key: const Key('autoBackupButton'),
            leading: const Icon(Icons.schedule_outlined),
            title: Text(l10n.backupAutoTitle),
            subtitle: Text(l10n.backupAutoSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openAutoBackupInfo,
          ),
        ],
      ),
    );
  }

  Future<void> _openBackupSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => const BackupSheet(),
    );
  }

  void _openAutoBackupInfo() {
    final l10n = AppLocalizations.of(context)!;
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.backupAutoTitle,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(l10n.backupAutoBody),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('autoBackupCloseButton'),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: Text(l10n.backupCancel),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Full restore flow: pick → validate (+password when encrypted) →
  /// confirm → apply → reset navigation.
  Future<void> _startRestore() async {
    final actions = ref.read(backupActionsProvider);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context)!;
    final picked = await actions.pickBackupFile();
    if (picked == null || !mounted) return;

    setState(() => _working = true);
    try {
      final manifest = await _inspectWithPassword(actions, picked.bytes);
      if (!mounted) return;
      if (manifest == null) return; // User cancelled the password prompt.
      final confirmed = await _confirmRestore(manifest);
      if (!confirmed || !mounted) return;
      await actions.restoreBackup(bytes: picked.bytes, password: _password);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.restoreSuccess)));
      context.go('/');
    } on BackupException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          key: const Key('restoreErrorSnackBar'),
          content: Text(l10n.restoreFailedDetail(_messageFor(l10n, e))),
        ),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  /// Validates the backup, prompting for a password when encrypted.
  ///
  /// Returns the manifest, or null when the user cancels the prompt.
  Future<BackupManifest?> _inspectWithPassword(
    BackupActions actions,
    Uint8List bytes,
  ) async {
    _password = null;
    try {
      return await actions.inspectBackup(bytes, null);
    } on BackupException catch (e) {
      if (e.error != BackupError.needsPassword) rethrow;
    }
    if (!mounted) return null;
    final password = await _promptPassword();
    if (password == null) return null;
    _password = password;
    return await actions.inspectBackup(bytes, password);
  }

  Future<String?> _promptPassword() {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    var obscure = true;
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 24,
              bottom: 24 + MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.restorePasswordTitle,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(l10n.restorePasswordSubtitle),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('restorePasswordField'),
                  controller: controller,
                  obscureText: obscure,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.backupPassword,
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => setSheetState(() => obscure = !obscure),
                    ),
                  ),
                  onSubmitted: (_) =>
                      Navigator.of(sheetContext).pop(controller.text),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: Text(l10n.backupCancel),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('restoreUnlockButton'),
                      onPressed: () =>
                          Navigator.of(sheetContext).pop(controller.text),
                      child: Text(l10n.restoreUnlock),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmRestore(BackupManifest manifest) async {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final created = DateFormat.yMMMd(locale)
        .format(manifest.createdAt.toLocal());
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('restoreConfirmDialog'),
        title: Text(l10n.restoreConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.restoreConfirmCreated(created)),
            const SizedBox(height: 4),
            Text(l10n.restoreConfirmSchema(manifest.schemaVersion)),
            const SizedBox(height: 4),
            Text(
              manifest.encrypted
                  ? l10n.restoreConfirmEncrypted
                  : l10n.restoreConfirmUnencrypted,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.restoreSafetyNote,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.backupCancel),
          ),
          FilledButton(
            key: const Key('restoreConfirmButton'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.restoreConfirm),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  String _messageFor(AppLocalizations l10n, BackupException e) {
    return switch (e.error) {
      BackupError.notABackup => l10n.backupErrorNotABackup,
      BackupError.needsPassword => l10n.backupErrorNeedsPassword,
      BackupError.wrongPasswordOrCorrupt =>
        l10n.backupErrorWrongPasswordOrCorrupt,
      BackupError.corrupt => l10n.backupErrorCorrupt,
      BackupError.newerSchema => l10n.backupErrorNewerSchema,
      BackupError.ioError => l10n.backupErrorIo,
    };
  }
}
