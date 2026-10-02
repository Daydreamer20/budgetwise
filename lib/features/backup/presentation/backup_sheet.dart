import 'dart:typed_data';

import 'package:budgetwise/features/backup/data/backup_providers.dart';
import 'package:budgetwise/features/backup/domain/backup_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bottom sheet for creating a manual backup.
///
/// Optional AES-256 password encryption, then either save via the system
/// file dialog or open the platform share sheet.
class BackupSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends ConsumerState<BackupSheet> {
  bool _encrypt = false;
  bool _working = false;
  bool _obscure = true;
  String? _error;
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.backupNow, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('backupEncryptSwitch'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.backupEncrypt),
              subtitle: Text(l10n.backupEncryptSubtitle),
              value: _encrypt,
              onChanged: _working
                  ? null
                  : (v) => setState(() {
                      _encrypt = v;
                      _error = null;
                    }),
            ),
            if (_encrypt) ...[
              TextField(
                key: const Key('backupPasswordField'),
                controller: _passwordController,
                obscureText: _obscure,
                enabled: !_working,
                decoration: InputDecoration(
                  labelText: l10n.backupPassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                    ),
                    tooltip: _obscure
                        ? l10n.backupShowPassword
                        : l10n.backupHidePassword,
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('backupPasswordConfirmField'),
                controller: _confirmController,
                obscureText: _obscure,
                enabled: !_working,
                decoration: InputDecoration(
                  labelText: l10n.backupPasswordConfirm,
                ),
                onSubmitted: (_) => _run(context, _save),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const Key('backupErrorText'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            if (_working)
              Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Text(l10n.backupWorking),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.backupCancel),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('backupSaveButton'),
                    onPressed: () => _run(context, _save),
                    child: Text(l10n.backupSave),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('backupShareButton'),
                    onPressed: () => _run(context, _share),
                    child: Text(l10n.backupShare),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String? _validate(AppLocalizations l10n) {
    if (!_encrypt) return null;
    if (_passwordController.text.isEmpty) {
      return l10n.backupPasswordRequired;
    }
    if (_passwordController.text != _confirmController.text) {
      return l10n.backupPasswordsMismatch;
    }
    return null;
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function(
      BuildContext context,
      BackupActions actions,
      String filename,
      Uint8List bytes,
    )
    action,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final validationError = _validate(l10n);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final actions = ref.read(backupActionsProvider);
      final password = _encrypt ? _passwordController.text : null;
      final result = await actions.createBackupWithName(password: password);
      if (!context.mounted) return;
      await action(context, actions, result.filename, result.bytes);
    } on BackupException catch (e) {
      if (!mounted) return;
      setState(() => _error = _messageFor(l10n, e));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _save(
    BuildContext context,
    BackupActions actions,
    String filename,
    Uint8List bytes,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final uri = await actions.saveBackup(bytes, filename);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    if (uri != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.backupSaved)));
    }
  }

  Future<void> _share(
    BuildContext context,
    BackupActions actions,
    String filename,
    Uint8List bytes,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    await actions.shareBackup(bytes, filename);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.backupShared)));
  }

  String _messageFor(AppLocalizations l10n, BackupException e) {
    final message = switch (e.error) {
      BackupError.notABackup => l10n.backupErrorNotABackup,
      BackupError.needsPassword => l10n.backupErrorNeedsPassword,
      BackupError.wrongPasswordOrCorrupt =>
        l10n.backupErrorWrongPasswordOrCorrupt,
      BackupError.corrupt => l10n.backupErrorCorrupt,
      BackupError.newerSchema => l10n.backupErrorNewerSchema,
      BackupError.ioError => l10n.backupErrorIo,
    };
    return l10n.backupFailedDetail(message);
  }
}
