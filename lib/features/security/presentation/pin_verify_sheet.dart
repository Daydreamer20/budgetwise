import 'dart:async';

import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/domain/pin_crypto.dart';
import 'package:budgetwise/features/security/presentation/pin_pad.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bottom sheet verifying the current PIN.
///
/// Calls [onVerified] with the PIN on success; the caller performs the
/// privileged action (disable lock, change PIN) and dismisses the sheet.
class PinVerifySheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({required this.onVerified, super.key});

  /// Called with the verified PIN.
  final ValueChanged<String> onVerified;

  @override
  ConsumerState<PinVerifySheet> createState() => _PinVerifySheetState();
}

class _PinVerifySheetState extends ConsumerState<PinVerifySheet> {
  String _pin = '';
  bool _checking = false;
  bool _wrongPin = false;

  void _onDigit(String digit) {
    if (_checking || _pin.length >= pinLength) return;
    setState(() {
      _pin += digit;
      _wrongPin = false;
    });
    if (_pin.length == pinLength) {
      unawaited(_submit());
    }
  }

  void _onBackspace() {
    if (_checking || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _wrongPin = false;
    });
  }

  Future<void> _submit() async {
    setState(() => _checking = true);
    final ok = await ref.read(appLockProvider.notifier).verifyPin(_pin);
    if (!mounted) return;
    setState(() => _checking = false);
    if (ok) {
      widget.onVerified(_pin);
    } else {
      setState(() {
        _wrongPin = true;
        _pin = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.lockVerifyPinTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.lockVerifyPinSubtitle,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            PinDots(entered: _pin.length),
            SizedBox(
              height: 28,
              child: _wrongPin
                  ? Text(
                      l10n.lockWrongPin,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    )
                  : null,
            ),
            PinPad(onDigit: _onDigit, onBackspace: _onBackspace),
          ],
        ),
      ),
    );
  }
}
