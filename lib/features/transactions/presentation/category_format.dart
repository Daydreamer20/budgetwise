import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Localized label for a [TransactionType].
String transactionTypeLabel(TransactionType type, AppLocalizations l10n) {
  switch (type) {
    case TransactionType.expense:
      return l10n.txExpense;
    case TransactionType.income:
      return l10n.txIncome;
    case TransactionType.transfer:
      return l10n.txTransfer;
  }
}

/// All icons used by the default category seed pack.
///
/// [IconData]'s constructor parameters are `@mustBeConst`, so an icon
/// cannot be rebuilt from a runtime codepoint and must be looked up from
/// this static table (same approach as `accountPresetIcons`).
const List<IconData> categorySeedIcons = <IconData>[
  Icons.bolt,
  Icons.business,
  Icons.card_giftcard,
  Icons.category,
  Icons.celebration,
  Icons.chair,
  Icons.checkroom,
  Icons.coffee,
  Icons.devices,
  Icons.dinner_dining,
  Icons.directions_bus,
  Icons.directions_car,
  Icons.family_restroom,
  Icons.fitness_center,
  Icons.flight,
  Icons.flight_takeoff,
  Icons.handyman,
  Icons.health_and_safety,
  Icons.home,
  Icons.hotel,
  Icons.house,
  Icons.laptop,
  Icons.local_gas_station,
  Icons.local_grocery_store,
  Icons.local_parking,
  Icons.local_taxi,
  Icons.medical_services,
  Icons.medication,
  Icons.more_horiz,
  Icons.movie,
  Icons.payments,
  Icons.pets,
  Icons.receipt_long,
  Icons.redeem,
  Icons.restaurant,
  Icons.school,
  Icons.shield,
  Icons.shopping_bag,
  Icons.spa,
  Icons.sports_esports,
  Icons.subscriptions,
  Icons.trending_up,
  Icons.tv,
  Icons.undo,
];

/// Icon for a category, looked up from [categorySeedIcons] by codepoint.
///
/// Categories store `icon` as a decimal Material icon codepoint (see the
/// seed pack); falls back to a tag icon when missing, malformed, or outside
/// the seed set.
IconData categoryIconData(Category category) {
  final codePoint = int.tryParse(category.icon ?? '');
  if (codePoint != null) {
    for (final icon in categorySeedIcons) {
      if (icon.codePoint == codePoint) return icon;
    }
  }
  return Icons.label_outline;
}

/// Background color for a category avatar, from its stored `#RRGGBB` string.
///
/// Returns null when [Category.color] is missing or malformed so callers
/// can fall back to a theme color.
Color? categoryAvatarColor(Category category) {
  final hex = category.color;
  if (hex == null) return null;
  final rgb = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  if (rgb == null) return null;
  return Color(0xFF000000 | rgb);
}

/// Leading icon representing a [TransactionType].
IconData transactionTypeIcon(TransactionType type) {
  switch (type) {
    case TransactionType.expense:
      return Icons.arrow_upward;
    case TransactionType.income:
      return Icons.arrow_downward;
    case TransactionType.transfer:
      return Icons.swap_horiz;
  }
}
