import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/debts_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/features/debts/data/debts_service.dart';
import 'package:budgetwise/features/debts/domain/debt_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:meta/meta.dart';

/// DebtsDao from the app database.
///
/// UI reads debts through the stream providers below, never this
/// directly (except the service, which writes through it).
final Provider<DebtsDao> debtsDaoProvider = Provider(
  (ref) => ref.watch(appDatabaseProvider).debtsDao,
);

/// DebtsService on the app database.
///
/// UI creates/updates/closes/reopens/deletes debts and payments through
/// the service (never raw DAO writes) so validation and the atomic write
/// stay in one place.
final Provider<DebtsService> debtsServiceProvider = Provider(
  (ref) => DebtsService(ref.watch(appDatabaseProvider)),
);

/// Open debts with their derived remaining balances, newest first.
///
/// [DebtStatus] is explicit — a debt stays open until the user closes it,
/// even when fully paid (see DECISIONS.md).
final StreamProvider<List<DebtWithRemaining>> openDebtsProvider =
    StreamProvider<List<DebtWithRemaining>>((ref) {
      return ref
          .watch(debtsDaoProvider)
          .watchDebtsWithRemaining(status: DebtStatus.open);
    });

/// Closed debts with their derived remaining balances, newest first.
final StreamProvider<List<DebtWithRemaining>> closedDebtsProvider =
    StreamProvider<List<DebtWithRemaining>>((ref) {
      return ref
          .watch(debtsDaoProvider)
          .watchDebtsWithRemaining(status: DebtStatus.closed);
    });

/// Per-currency outstanding lent/borrowed totals over open debts.
///
/// Feeds the dashboard summary card; closed debts are excluded and
/// overpaid remainders are clamped to 0 (see
/// [summarizeDebtsOutstanding]).
final Provider<Map<String, DebtOutstanding>> debtsSummaryProvider =
    Provider<Map<String, DebtOutstanding>>((ref) {
      final open = ref.watch(openDebtsProvider).value ?? const [];
      return summarizeDebtsOutstanding(open);
    });

/// Everything one debt's detail screen needs: the row plus its payment
/// history.
///
/// Null (as data) once the debt is gone — the detail screen pops on that
/// transition. The debt row and payment streams are combined manually
/// with a [StreamController] (combine-latest), not with `asyncExpand`:
/// drift's watch-query teardown races with rapid resubscription and can
/// stall the provider (see DECISIONS.md).
final StreamProviderFamily<DebtDetail?, String> debtDetailProvider =
    StreamProvider.family<DebtDetail?, String>((ref, debtId) {
      final dao = ref.watch(debtsDaoProvider);
      final controller = StreamController<DebtDetail?>();

      Debt? latestDebt;
      List<DebtPayment>? latestPayments;
      var debtSeen = false;

      void emitIfReady() {
        if (!debtSeen || latestPayments == null) return;
        final debt = latestDebt;
        if (debt == null) {
          controller.add(null);
          return;
        }
        var paid = 0;
        for (final payment in latestPayments!) {
          paid += payment.amountMinor;
        }
        controller.add(
          DebtDetail(debt: debt, paidMinor: paid, payments: latestPayments!),
        );
      }

      final debtSub = dao.watchDebtById(debtId).listen((debt) {
        latestDebt = debt;
        debtSeen = true;
        emitIfReady();
      });
      final paymentsSub = dao.watchPayments(debtId).listen((payments) {
        latestPayments = payments;
        emitIfReady();
      });

      ref.onDispose(() async {
        await debtSub.cancel();
        await paymentsSub.cancel();
        await controller.close();
      });

      return controller.stream;
    });

/// Everything one debt's detail screen needs, in one value.
@immutable
class DebtDetail {
  /// Creates the detail view.
  const new({
    required this.debt,
    required this.paidMinor,
    required this.payments,
  });

  /// The debt row.
  final Debt debt;

  /// Sum of payments in minor units of the debt's currency.
  final int paidMinor;

  /// The debt's remaining balance (principal − paid; can go negative).
  int get remainingMinor => debt.amountMinor - paidMinor;

  /// Payment history, newest date first.
  final List<DebtPayment> payments;
}
