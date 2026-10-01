import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Default goal color (the app seed) when the row stores none.
const Color defaultGoalColor = Color(0xFF0B6E4F);

/// Default goal icon when the row stores none or an unknown codepoint.
const IconData defaultGoalIcon = Icons.savings_outlined;

/// Preset goal colors (stored as `#RRGGBB`).
const List<String> goalPresetColors = [
  '#0B6E4F',
  '#2563EB',
  '#7C3AED',
  '#DB2777',
  '#EA580C',
  '#A16207',
  '#0891B2',
  '#475569',
];

/// Icon for a goal, looked up from [categorySeedIcons] by the stored
/// decimal codepoint (the category-pack convention).
IconData goalIconData(Goal goal) {
  final codePoint = int.tryParse(goal.icon ?? '');
  if (codePoint != null) {
    for (final icon in categorySeedIcons) {
      if (icon.codePoint == codePoint) {
        return icon;
      }
    }
  }
  return defaultGoalIcon;
}

/// Color for a goal, parsed from the stored `"#RRGGBB"` (the
/// category-pack convention), falling back to [defaultGoalColor].
Color goalColor(Goal goal) {
  final hex = goal.color;
  if (hex != null && _colorHex.hasMatch(hex)) {
    return Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
  }
  return defaultGoalColor;
}

/// `"#RRGGBB"` opaque colors (mirrors the service-side validation).
final RegExp _colorHex = RegExp(r'^#[0-9A-Fa-f]{6}$');

/// Target-date label: "Target: Sep 1, 2027", or the no-date fallback.
String goalTargetDateLabel(
  DateTime? targetDate,
  AppLocalizations l10n,
  String localeTag,
) {
  if (targetDate == null) {
    return l10n.goalNoTargetDate;
  }
  final formatted = DateFormat.yMMMd(localeTag).format(targetDate);
  return l10n.goalTargetDateLabel(formatted);
}
