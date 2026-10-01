import 'package:budgetwise/features/security/domain/pin_crypto.dart';
import 'package:budgetwise/features/security/presentation/pin_pad.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Bottom sheet for setting a new PIN: enter, then confirm.
///
/// Calls [onPinSet] with the confirmed PIN; the caller persists it
/// (via the app-lock notifier) and dismisses the sheet.
class PinSetupSheet extends StatefulWidget {
  /// Creates the sheet.
  const new({required this.onPinSet, super.key});

  /// Called with the confirmed PIN.
  final ValueChanged<String> onPinSet;

  @override
  State<PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends State<PinSetupSheet> {
  /// 0 = enter a new PIN, 1 = confirm it.
  var _phase = 0;
  String _pin = '';
  String _first = '';
  bool _mismatch = false;

  void _onDigit(String digit) {
    if (_pin.length >= pinLength) return;
    setState(() {
      _pin += digit;
      _mismatch = false;
    });
    if (_pin.length == pinLength) {
      _submitPhase();
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _mismatch = false;
    });
  }

  void _submitPhase() {
    if (_phase == 0) {
      setState(() {
        _first = _pin;
        _pin = '';
        _phase = 1;
      });
    } else if (_pin == _first) {
      widget.onPinSet(_pin);
    } else {
      setState(() {
        _mismatch = true;
        _pin = '';
        _first = '';
        _phase = 0;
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
              _phase == 0 ? l10n.lockSetPinTitle : l10n.lockConfirmPinTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              _phase == 0
                  ? l10n.lockSetPinSubtitle
                  : l10n.lockConfirmPinSubtitle,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            PinDots(entered: _pin.length),
            SizedBox(
              height: 28,
              child: _mismatch
                  ? Text(
                      l10n.lockPinsMismatch,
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
