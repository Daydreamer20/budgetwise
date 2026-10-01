import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "{saved} of {target}" with both amounts privacy-masked when privacy
/// mode is on (the [MoneyText] convention: masked via
/// [privacyMaskedAmount]). Used where a sentence needs two amounts
/// inline, which the single-amount [MoneyText] widget cannot express.
class GoalSavedOfTarget extends ConsumerWidget {
  /// Creates the widget.
  const new({
    required this.savedMinor,
    required this.targetMinor,
    required this.currencyCode,
    super.key,
    this.style,
  });

  /// The saved amount in integer minor units.
  final int savedMinor;

  /// The target amount in integer minor units.
  final int targetMinor;

  /// ISO 4217 currency code.
  final String currencyCode;

  /// Optional text style.
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    String amount(int minorUnits) => privacyMode
        ? privacyMaskedAmount
        : formatMoney(
            Money(minorUnits: minorUnits, currencyCode: currencyCode),
            locale: localeTag,
          );
    return Text(
      l10n.goalOf(amount(savedMinor), amount(targetMinor)),
      style: style,
    );
  }
}

/// "{amount} to go" / "{amount} over target" / "Goal reached" line for a
/// goal header, privacy-aware like [GoalSavedOfTarget].
class GoalRemainingText extends ConsumerWidget {
  /// Creates the widget.
  const new({
    required this.savedMinor,
    required this.targetMinor,
    required this.currencyCode,
    super.key,
    this.style,
  });

  /// The saved amount in integer minor units.
  final int savedMinor;

  /// The target amount in integer minor units.
  final int targetMinor;

  /// ISO 4217 currency code.
  final String currencyCode;

  /// Optional text style.
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    String amount(int minorUnits) => privacyMode
        ? privacyMaskedAmount
        : formatMoney(
            Money(minorUnits: minorUnits, currencyCode: currencyCode),
            locale: localeTag,
          );
    final remaining = targetMinor - savedMinor;
    final text = remaining > 0
        ? l10n.goalRemainingToGo(amount(remaining))
        : remaining < 0
        ? l10n.goalOverTarget(amount(-remaining))
        : l10n.goalComplete;
    return Text(text, style: style);
  }
}
