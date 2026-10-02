import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Renders a money amount through the global privacy-mode provider.
///
/// Normally the amount is formatted with the core/money formatters
/// ([formatMoney], or [formatCompactMoney] when [compact] is set); while
/// privacy mode is on, every instance renders [privacyMaskedAmount]
/// instead — one toggle masks the whole app.
///
/// [signed] mirrors the existing call-site convention: `true` (the
/// default) keeps the sign of [minorUnits], `false` renders the absolute
/// value. The default reproduces `formatMoney` on the raw value exactly.
class MoneyText extends ConsumerWidget {
  /// Creates the widget.
  const new({
    required this.minorUnits,
    required this.currencyCode,
    super.key,
    this.signed = true,
    this.compact = false,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  /// The amount in integer minor units (never double).
  final int minorUnits;

  /// ISO 4217 currency code.
  final String currencyCode;

  /// Whether to keep the value's sign (`false` renders the absolute).
  final bool signed;

  /// Compact axis style (`1.2K`), without a currency symbol.
  final bool compact;

  /// Optional text style override.
  final TextStyle? style;

  /// Optional text alignment.
  final TextAlign? textAlign;

  /// Optional max lines.
  final int? maxLines;

  /// Optional overflow behavior.
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final privacyMode = ref.watch(privacyModeProvider).value ?? false;
    final locale = Localizations.localeOf(context).toLanguageTag();
    // The settings number-format override pins explicit separators;
    // follow-locale (the default) resolves to null and keeps the app
    // locale's separators.
    final separators =
        ref.watch(numberFormatOptionProvider).value ??
        NumberFormatOption.followLocale;
    final money = Money(
      minorUnits: signed ? minorUnits : minorUnits.abs(),
      currencyCode: currencyCode,
    );
    final text = privacyMode
        ? privacyMaskedAmount
        : compact
        ? formatCompactMoney(money, locale: locale)
        : formatMoney(money, locale: locale, separators: separators.separators);
    return Text(
      text,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
