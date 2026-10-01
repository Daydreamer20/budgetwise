import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:meta/meta.dart';

/// Net worth of one currency at the end of one calendar day.
@immutable
class NetWorthPoint {
  /// Creates the point.
  const new({required this.date, required this.netWorthMinor});

  /// The calendar day (local midnight).
  final DateTime date;

  /// Net worth in minor units of the series' currency; may be negative.
  final int netWorthMinor;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NetWorthPoint &&
          other.date == date &&
          other.netWorthMinor == netWorthMinor;

  @override
  int get hashCode => Object.hash(date, netWorthMinor);

  @override
  String toString() => 'NetWorthPoint($date, $netWorthMinor)';
}

/// The per-day net-worth series of one currency, oldest → newest.
@immutable
class CurrencyNetWorthSeries {
  /// Creates the series.
  const new({required this.currencyCode, required this.points});

  /// ISO 4217 currency code of every point.
  final String currencyCode;

  /// One point per day of the reconstructed period, ascending by date.
  final List<NetWorthPoint> points;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CurrencyNetWorthSeries &&
          other.currencyCode == currencyCode &&
          _pointsEqual(other.points, points);

  @override
  int get hashCode => Object.hash(currencyCode, Object.hashAll(points));

  static bool _pointsEqual(List<NetWorthPoint> a, List<NetWorthPoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Reconstructs per-day net worth from ledger rows (pure Dart, no I/O).
///
/// For every account, the balance at the end of day D is
/// `openingBalanceMinor + Σ signed transaction legs` with
/// `dateOnly(occurredAt) <= D` — the exact leg semantics of
/// [AccountBalance.of] (expenses subtract, income adds, transfer sources
/// lose `amount + fee`, transfer destinations gain the converted amount).
/// Days before an account's [Account.openingDate] contribute zero for that
/// account; soft-deleted rows ([Transaction.deletedAt]) are ignored.
///
/// Net worth is reported **per currency** (currencies are never mixed):
/// each account contributes to its own [Account.currencyCode] series.
/// Accounts with no transactions still contribute their opening balance on
/// every day on/after their opening date.
///
/// The last point of a series converges to [AccountBalance.of] over the
/// full transaction set whenever the period covers every transaction date.
abstract final class NetWorthSeries {
  /// Reconstructs the series for [period] (inclusive, one point per day).
  static List<CurrencyNetWorthSeries> reconstruct({
    required Iterable<Account> accounts,
    required Iterable<Transaction> transactions,
    required DatePeriod period,
  }) {
    final dayCount = period.dayCount;
    final days = <DateTime>[
      for (var i = 0; i < dayCount; i++)
        DateTime(period.start.year, period.start.month, period.start.day + i),
    ];
    // Currency → per-day running totals (index-aligned with [days]).
    final totals = <String, List<int>>{};
    for (final account in accounts) {
      final balances = _dailyBalances(account, transactions, period, days);
      final series = totals.putIfAbsent(
        account.currencyCode,
        () => List<int>.filled(dayCount, 0),
      );
      for (var i = 0; i < dayCount; i++) {
        series[i] += balances[i];
      }
    }
    final currencies = totals.keys.toList()..sort();
    return [
      for (final currency in currencies)
        CurrencyNetWorthSeries(
          currencyCode: currency,
          points: [
            for (var i = 0; i < dayCount; i++)
              NetWorthPoint(date: days[i], netWorthMinor: totals[currency]![i]),
          ],
        ),
    ];
  }

  /// End-of-day balances of [account] for each of [days].
  ///
  /// The delta of one transaction is derived through [AccountBalance.of]
  /// on the single row minus the opening balance, so the leg semantics
  /// (and their [ArgumentError] invariants) are identical to the live
  /// balance computation by construction.
  static List<int> _dailyBalances(
    Account account,
    Iterable<Transaction> transactions,
    DatePeriod period,
    List<DateTime> days,
  ) {
    // date → summed delta of every leg touching the account on that date.
    final deltas = <DateTime, int>{};
    for (final t in transactions) {
      if (t.deletedAt != null) continue;
      final isSource = t.accountId == account.id;
      final isDestination =
          t.type == TransactionType.transfer && t.toAccountId == account.id;
      if (!isSource && !isDestination) continue;
      final date = dateOnly(t.occurredAt);
      if (date.isAfter(period.end)) continue;
      // Reuses AccountBalance.of so transfer/fee/FX leg math cannot drift
      // from the live balance: delta = one-row balance − opening balance.
      final delta =
          AccountBalance.of(account, [t]).minorUnits -
          account.openingBalanceMinor;
      deltas.update(date, (d) => d + delta, ifAbsent: () => delta);
    }
    // Deltas before the period fold into the opening running balance.
    var running = account.openingBalanceMinor;
    for (final entry in deltas.entries) {
      if (entry.key.isBefore(period.start)) {
        running += entry.value;
      }
    }
    final openingDate = dateOnly(account.openingDate);
    final balances = List<int>.filled(days.length, 0);
    for (var i = 0; i < days.length; i++) {
      final day = days[i];
      running += deltas[day] ?? 0;
      // The account contributes nothing before it was opened.
      balances[i] = day.isBefore(openingDate) ? 0 : running;
    }
    return balances;
  }
}
