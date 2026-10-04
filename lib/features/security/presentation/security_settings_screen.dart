import 'dart:async';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/data/database_encryption.dart';
import 'package:budgetwise/features/security/data/lock_settings.dart';
import 'package:budgetwise/features/security/presentation/encryption_error_texts.dart';
import 'package:budgetwise/features/security/presentation/forgot_pin_wipe.dart';
import 'package:budgetwise/features/security/presentation/pin_setup_sheet.dart';
import 'package:budgetwise/features/security/presentation/pin_verify_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Security settings at `/settings/security`.
///
/// The app-lock master switch (enabling opens the PIN setup sheet,
/// disabling verifies the current PIN first), the auto-lock delay
/// (immediate / 1 / 5 / 15 min), the biometric-unlock toggle (hidden
/// when the device has no enrolled biometrics), change-PIN, and the
/// forgot-PIN wipe escape hatch.
class SecuritySettingsScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  String _autoLockLabel(AppLocalizations l10n, int minutes) {
    return minutes == 0
        ? l10n.securityAutoLockImmediate
        : l10n.securityAutoLockMinutes(minutes);
  }

  /// Enabling the lock: set a PIN first, then the switch flips.
  void _enableLock(BuildContext context, WidgetRef ref) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => PinSetupSheet(
          onPinSet: (pin) async {
            await ref.read(appLockProvider.notifier).setPin(pin);
            if (sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
            }
          },
        ),
      ),
    );
  }

  /// Disabling the lock: verify the current PIN first.
  void _disableLock(BuildContext context, WidgetRef ref) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => PinVerifySheet(
          onVerified: (pin) async {
            await ref.read(appLockProvider.notifier).disableLock(pin);
            if (sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
            }
          },
        ),
      ),
    );
  }

  /// Change PIN: verify the current one, then set the new one.
  void _changePin(BuildContext context, WidgetRef ref) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => PinVerifySheet(
          onVerified: (currentPin) {
            Navigator.of(sheetContext).pop();
            unawaited(
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (setupContext) => PinSetupSheet(
                  onPinSet: (newPin) async {
                    await ref
                        .read(appLockProvider.notifier)
                        .changePin(currentPin: currentPin, newPin: newPin);
                    if (setupContext.mounted) {
                      Navigator.of(setupContext).pop();
                    }
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Toggling database encryption: confirm first, then migrate with a
  /// modal progress dialog. Failures surface as a SnackBar; the original
  /// database is left untouched (see [DatabaseEncryptionService]).
  Future<void> _confirmEncryptionToggle(
    BuildContext context,
    WidgetRef ref,
    bool enable,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          enable
              ? l10n.securityEncryptConfirmTitle
              : l10n.securityDecryptConfirmTitle,
        ),
        content: Text(
          enable
              ? l10n.securityEncryptConfirmBody
              : l10n.securityDecryptConfirmBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.accountsCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              enable
                  ? l10n.securityEncryptConfirmButton
                  : l10n.securityDecryptConfirmButton,
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (progressContext) => AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Expanded(child: Text(l10n.securityEncryptionWorking)),
            ],
          ),
        ),
      ),
    );
    try {
      await ref
          .read(databaseEncryptionServiceProvider)
          .setEncryptionEnabled(enable: enable);
    } on DatabaseEncryptionException catch (error) {
      if (!context.mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(databaseEncryptionErrorText(l10n, error.error))),
      );
      return;
    }
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          enable
              ? l10n.securityEncryptionEnabled
              : l10n.securityEncryptionDisabled,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final lockEnabled = ref.watch(lockEnabledProvider).value ?? false;
    final autoLockMinutes =
        ref.watch(autoLockMinutesProvider).value ?? defaultAutoLockMinutes;
    final biometricsOn =
        ref.watch(biometricUnlockEnabledProvider).value ?? false;
    final biometricsAvailable =
        ref.watch(biometricAvailableProvider).value ?? false;
    final isEncrypted = ref.watch(isDatabaseEncryptedProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsSecurityTitle)),
      body: ListView(
        children: [
          SwitchListTile(
            key: const Key('securityLockSwitch'),
            title: Text(l10n.securityLockEnabled),
            subtitle: Text(l10n.securityLockEnabledSubtitle),
            value: lockEnabled,
            onChanged: (value) =>
                value ? _enableLock(context, ref) : _disableLock(context, ref),
          ),
          if (lockEnabled) ...[
            ListTile(
              title: Text(l10n.securityAutoLock),
              subtitle: Text(_autoLockLabel(l10n, autoLockMinutes)),
            ),
            RadioGroup<int>(
              groupValue: autoLockMinutes,
              onChanged: (value) {
                if (value != null) {
                  unawaited(
                    ref.read(lockSettingsProvider).setAutoLockMinutes(value),
                  );
                }
              },
              child: Column(
                children: [
                  for (final minutes in autoLockMinuteOptions)
                    RadioListTile<int>(
                      key: Key('securityAutoLock-$minutes'),
                      value: minutes,
                      title: Text(_autoLockLabel(l10n, minutes)),
                    ),
                ],
              ),
            ),
            if (biometricsAvailable)
              SwitchListTile(
                key: const Key('securityBiometricsSwitch'),
                title: Text(l10n.securityBiometrics),
                subtitle: Text(l10n.securityBiometricsSubtitle),
                value: biometricsOn,
                onChanged: (value) => unawaited(
                  ref
                      .read(lockSettingsProvider)
                      .setBiometricUnlockEnabled(enabled: value),
                ),
              )
            else
              ListTile(
                title: Text(l10n.securityBiometrics),
                subtitle: Text(l10n.securityBiometricsUnavailable),
              ),
            ListTile(
              key: const Key('securityChangePinRow'),
              title: Text(l10n.securityChangePin),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _changePin(context, ref),
            ),
          ],
          SwitchListTile(
            key: const Key('securityDatabaseEncryptionSwitch'),
            title: Text(l10n.securityDatabaseEncryption),
            subtitle: Text(
              isEncrypted
                  ? l10n.securityDatabaseEncryptionOn
                  : l10n.securityDatabaseEncryptionOff,
            ),
            value: isEncrypted,
            onChanged: (value) => _confirmEncryptionToggle(context, ref, value),
          ),
          ListTile(
            key: const Key('securityForgotPinRow'),
            title: Text(
              l10n.securityForgotPin,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            subtitle: Text(l10n.securityForgotPinSubtitle),
            onTap: () => showForgotPinWipeFlow(context, ref),
          ),
        ],
      ),
    );
  }
}
