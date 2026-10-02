import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Custom numeric keypad for amount entry.
///
/// Digits 1–9 and 0 append to the amount; the backspace key removes the
/// last digit and the clear key resets the entry. The keypad reports raw
/// key presses — digit accumulation and minor-unit conversion live in the
/// domain keypad state owned by the parent.
class AmountKeypadWidget extends StatelessWidget {
  /// Creates the keypad.
  const new({
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
    super.key,
  });

  /// Called with the tapped digit (0–9).
  final ValueChanged<int> onDigit;

  /// Called when the backspace key is tapped.
  final VoidCallback onBackspace;

  /// Called when the clear key is tapped.
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final keys = <Widget>[
      for (var digit = 1; digit <= 9; digit++)
        _Key(
          key: Key('keypad-digit-$digit'),
          // Digits are numeric symbols, not localizable prose.
          label: digit.toString(),
          onTap: () => onDigit(digit),
        ),
      _Key(
        key: const Key('keypad-clear'),
        icon: Icons.backspace_outlined,
        semanticLabel: l10n.keypadClear,
        onTap: onClear,
      ),
      _Key(
        key: const Key('keypad-digit-0'),
        label: 0.toString(),
        onTap: () => onDigit(0),
      ),
      _Key(
        key: const Key('keypad-backspace'),
        icon: Icons.keyboard_backspace,
        semanticLabel: l10n.keypadBackspace,
        onTap: onBackspace,
      ),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 2.2,
      mainAxisSpacing: AppSpacing.xs,
      crossAxisSpacing: AppSpacing.xs,
      children: keys,
    );
  }
}

/// One keypad key: a large tappable label or icon.
class _Key extends StatelessWidget {
  const new({
    required this.onTap,
    this.label,
    this.icon,
    this.semanticLabel,
    super.key,
  }) : assert(
         label != null || icon != null,
         'a keypad key needs a label or an icon',
       );

  final String? label;
  final IconData? icon;

  /// Screen-reader label for icon keys (digit keys announce their own
  /// text). Also shown as the long-press tooltip.
  final String? semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final key = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.sm),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.sm),
          color: theme.colorScheme.surfaceContainerHighest,
        ),
        alignment: Alignment.center,
        child: label != null
            ? Text(label!, style: theme.textTheme.headlineSmall)
            : Icon(icon, size: 26, semanticLabel: semanticLabel),
      ),
    );
    final tooltip = semanticLabel;
    if (tooltip == null) return key;
    // The icon keys have no text child, so the tooltip doubles as the
    // screen-reader label for the tap target.
    return Tooltip(message: tooltip, child: key);
  }
}
