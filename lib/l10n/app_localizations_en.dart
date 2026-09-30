// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'BudgetWise';

  @override
  String get navAdd => 'Add';

  @override
  String get navBudgets => 'Budgets';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navReports => 'Reports';

  @override
  String get navTransactions => 'Transactions';

  @override
  String get placeholderComingSoon => 'Coming in a later phase.';

  @override
  String get quickAddBody => 'The quick-add form lands in Phase 2.';

  @override
  String get quickAddClose => 'Close';

  @override
  String get quickAddTitle => 'Quick add';

  @override
  String get screenLocked => 'Locked';

  @override
  String get screenOnboarding => 'Onboarding';
}
