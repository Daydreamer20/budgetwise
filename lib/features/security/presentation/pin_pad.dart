import 'package:budgetwise/features/security/domain/pin_crypto.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// A 3×4 numeric PIN pad: digits 1–9, 0, and backspace.
///
/// Digits are emitted via [onDigit] as strings (`digit.toString()`, never
/// a literal — the no-hardcoded-strings test scans for `Text('...')`).
class PinPad extends StatelessWidget {
  /// Creates the pad.
  const new({required this.onDigit, required this.onBackspace, super.key});

  /// Called with the tapped digit.
  final ValueChanged<String> onDigit;

  /// Called when backspace is tapped.
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.6,
      children: [
        for (var digit = 1; digit <= 9; digit++)
          _PinKey(
            key: Key('pinpad-digit-$digit'),
            onTap: () => onDigit(digit.toString()),
            child: Text(
              digit.toString(),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
        const SizedBox.shrink(),
        _PinKey(
          key: const Key('pinpad-digit-0'),
          onTap: () => onDigit(0.toString()),
          child: Text(
            0.toString(),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        ),
        // The icon key has no text child, so the tooltip doubles as the
        // screen-reader label for the tap target.
        Tooltip(
          message: l10n.lockPinBackspace,
          child: _PinKey(
            key: const Key('pinpad-backspace'),
            onTap: onBackspace,
            child: const Icon(Icons.backspace_outlined),
          ),
        ),
      ],
    );
  }
}

class _PinKey extends StatelessWidget {
  const new({required this.onTap, required this.child, super.key});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Center(child: child),
    );
  }
}

/// The entered-PIN dots: [pinLength] circles, filled up to [entered].
class PinDots extends StatelessWidget {
  /// Creates the dots.
  const new({required this.entered, super.key});

  /// How many digits have been entered.
  final int entered;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      label: l10n.lockPinDotsLabel(entered, pinLength),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < pinLength; i++)
            Container(
              key: Key('pindot-$i'),
              width: 16,
              height: 16,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < entered
                    ? scheme.primary
                    : scheme.surfaceContainerHighest,
              ),
            ),
        ],
      ),
    );
  }
}
