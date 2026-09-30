import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:flutter/material.dart';

/// A single category in the default seed pack, before it is persisted.
///
/// Two-level nesting only: entries in [children] become sub-categories
/// whose `parentId` points at the persisted parent row.
@immutable
class CategorySeed {
  /// Creates a seed definition.
  const new({
    required this.name,
    required this.kind,
    required this.iconCodePoint,
    required this.colorValue,
    this.children = const <CategorySeed>[],
  });

  /// Canonical English display name, e.g. "Groceries".
  ///
  /// Seed names are data constants, not UI strings: they are never passed
  /// to `Text` widgets directly.
  final String name;

  /// Income or expense classification.
  final CategoryKind kind;

  /// Material icon codepoint, stored as its decimal string in
  /// [Categories.icon].
  ///
  /// Reconstruct in UI with
  /// `IconData(int.parse(key), fontFamily: 'MaterialIcons')`.
  final int iconCodePoint;

  /// Opaque ARGB color, stored as "#RRGGBB" in [Categories.color].
  final int colorValue;

  /// Level-2 sub-categories; empty for leaf entries.
  final List<CategorySeed> children;
}

/// The default category pack from PLAN.md Appendix A.
///
/// Expense parents first (sortOrder 0..15), then income (16..22);
/// children carry sortOrder 0..n within their parent.
///
/// Not `const`: [IconData.codePoint] is not a constant expression.
final List<CategorySeed> defaultCategoryPack = <CategorySeed>[
  CategorySeed(
    name: 'Food & Dining',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.restaurant.codePoint,
    colorValue: 0xFFE65100,
    children: <CategorySeed>[
      CategorySeed(
        name: 'Groceries',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.local_grocery_store.codePoint,
        colorValue: 0xFFE65100,
      ),
      CategorySeed(
        name: 'Restaurants',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.dinner_dining.codePoint,
        colorValue: 0xFFE65100,
      ),
      CategorySeed(
        name: 'Coffee',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.coffee.codePoint,
        colorValue: 0xFFE65100,
      ),
    ],
  ),
  CategorySeed(
    name: 'Transport',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.directions_car.codePoint,
    colorValue: 0xFF1565C0,
    children: <CategorySeed>[
      CategorySeed(
        name: 'Fuel',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.local_gas_station.codePoint,
        colorValue: 0xFF1565C0,
      ),
      CategorySeed(
        name: 'Public Transit',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.directions_bus.codePoint,
        colorValue: 0xFF1565C0,
      ),
      CategorySeed(
        name: 'Taxi',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.local_taxi.codePoint,
        colorValue: 0xFF1565C0,
      ),
      CategorySeed(
        name: 'Parking',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.local_parking.codePoint,
        colorValue: 0xFF1565C0,
      ),
    ],
  ),
  CategorySeed(
    name: 'Housing',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.home.codePoint,
    colorValue: 0xFF6A1B9A,
    children: <CategorySeed>[
      CategorySeed(
        name: 'Rent/Mortgage',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.house.codePoint,
        colorValue: 0xFF6A1B9A,
      ),
      CategorySeed(
        name: 'Utilities',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.bolt.codePoint,
        colorValue: 0xFF6A1B9A,
      ),
      CategorySeed(
        name: 'Maintenance',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.handyman.codePoint,
        colorValue: 0xFF6A1B9A,
      ),
    ],
  ),
  CategorySeed(
    name: 'Shopping',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.shopping_bag.codePoint,
    colorValue: 0xFFAD1457,
    children: <CategorySeed>[
      CategorySeed(
        name: 'Clothing',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.checkroom.codePoint,
        colorValue: 0xFFAD1457,
      ),
      CategorySeed(
        name: 'Electronics',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.devices.codePoint,
        colorValue: 0xFFAD1457,
      ),
      CategorySeed(
        name: 'Home',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.chair.codePoint,
        colorValue: 0xFFAD1457,
      ),
    ],
  ),
  CategorySeed(
    name: 'Health',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.health_and_safety.codePoint,
    colorValue: 0xFF2E7D32,
    children: <CategorySeed>[
      CategorySeed(
        name: 'Pharmacy',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.medication.codePoint,
        colorValue: 0xFF2E7D32,
      ),
      CategorySeed(
        name: 'Doctor',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.medical_services.codePoint,
        colorValue: 0xFF2E7D32,
      ),
      CategorySeed(
        name: 'Fitness',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.fitness_center.codePoint,
        colorValue: 0xFF2E7D32,
      ),
    ],
  ),
  CategorySeed(
    name: 'Entertainment',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.movie.codePoint,
    colorValue: 0xFF4527A0,
    children: <CategorySeed>[
      CategorySeed(
        name: 'Streaming',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.tv.codePoint,
        colorValue: 0xFF4527A0,
      ),
      CategorySeed(
        name: 'Games',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.sports_esports.codePoint,
        colorValue: 0xFF4527A0,
      ),
      CategorySeed(
        name: 'Events',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.celebration.codePoint,
        colorValue: 0xFF4527A0,
      ),
    ],
  ),
  CategorySeed(
    name: 'Education',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.school.codePoint,
    colorValue: 0xFF00695C,
  ),
  CategorySeed(
    name: 'Travel',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.flight.codePoint,
    colorValue: 0xFF0277BD,
    children: <CategorySeed>[
      CategorySeed(
        name: 'Flights',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.flight_takeoff.codePoint,
        colorValue: 0xFF0277BD,
      ),
      CategorySeed(
        name: 'Hotels',
        kind: CategoryKind.expense,
        iconCodePoint: Icons.hotel.codePoint,
        colorValue: 0xFF0277BD,
      ),
    ],
  ),
  CategorySeed(
    name: 'Personal Care',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.spa.codePoint,
    colorValue: 0xFF8E24AA,
  ),
  CategorySeed(
    name: 'Kids & Family',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.family_restroom.codePoint,
    colorValue: 0xFFD81B60,
  ),
  CategorySeed(
    name: 'Pets',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.pets.codePoint,
    colorValue: 0xFF6D4C41,
  ),
  CategorySeed(
    name: 'Gifts & Donations',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.card_giftcard.codePoint,
    colorValue: 0xFFC2185B,
  ),
  CategorySeed(
    name: 'Insurance',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.shield.codePoint,
    colorValue: 0xFF37474F,
  ),
  CategorySeed(
    name: 'Taxes & Fees',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.receipt_long.codePoint,
    colorValue: 0xFF546E7A,
  ),
  CategorySeed(
    name: 'Subscriptions',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.subscriptions.codePoint,
    colorValue: 0xFF00838F,
  ),
  CategorySeed(
    name: 'Other',
    kind: CategoryKind.expense,
    iconCodePoint: Icons.more_horiz.codePoint,
    colorValue: 0xFF757575,
  ),
  CategorySeed(
    name: 'Salary',
    kind: CategoryKind.income,
    iconCodePoint: Icons.payments.codePoint,
    colorValue: 0xFF2E7D32,
  ),
  CategorySeed(
    name: 'Freelance',
    kind: CategoryKind.income,
    iconCodePoint: Icons.laptop.codePoint,
    colorValue: 0xFF00838F,
  ),
  CategorySeed(
    name: 'Business',
    kind: CategoryKind.income,
    iconCodePoint: Icons.business.codePoint,
    colorValue: 0xFF1565C0,
  ),
  CategorySeed(
    name: 'Investments',
    kind: CategoryKind.income,
    iconCodePoint: Icons.trending_up.codePoint,
    colorValue: 0xFF6A1B9A,
  ),
  CategorySeed(
    name: 'Gifts',
    kind: CategoryKind.income,
    iconCodePoint: Icons.redeem.codePoint,
    colorValue: 0xFFAD1457,
  ),
  CategorySeed(
    name: 'Refunds',
    kind: CategoryKind.income,
    iconCodePoint: Icons.undo.codePoint,
    colorValue: 0xFF5D4037,
  ),
  CategorySeed(
    name: 'Other',
    kind: CategoryKind.income,
    iconCodePoint: Icons.category.codePoint,
    colorValue: 0xFF757575,
  ),
];
