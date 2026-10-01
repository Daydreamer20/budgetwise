import 'package:budgetwise/core/database/daos/recurring_rules_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/recurring/domain/subscriptions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The [RecurringRulesDao] behind the subscriptions screen's flag toggle.
///
/// UI writes (flag/unflag) go through this provider — never direct SQL.
/// Reads go through [subscriptionsViewProvider] below.
final Provider<RecurringRulesDao> recurringRulesDaoProvider =
    Provider<RecurringRulesDao>((ref) {
      return ref.watch(appDatabaseProvider).recurringRulesDao;
    });

/// The assembled subscriptions view, watched reactively.
///
/// Built from [RecurringRulesDao.watchRules] (active rules) through the
/// pure [buildSubscriptionsView], so flagging or unflagging a rule moves
/// its row between sections live.
final subscriptionsViewProvider = StreamProvider<SubscriptionsView>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.recurringRulesDao.watchRules().map(buildSubscriptionsView);
});
