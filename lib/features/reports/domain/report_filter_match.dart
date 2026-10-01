import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';

/// Applies a [ReportFilter] to one in-memory [Transaction] row.
///
/// The SQL aggregates in [ReportsDao] filter server-side; this pure
/// matcher covers the same semantics for row-level consumers (notably
/// the CSV export, which needs the actual rows, not aggregates). All set
/// filters are ANDed, mirroring [ReportFilter]:
///
/// - [ReportFilter.types]: the row's type must be in the set; an empty
///   set matches nothing.
/// - [ReportFilter.period]: the row's calendar date
///   (`dateOnly(occurredAt)`) must fall inside the inclusive range.
/// - [ReportFilter.accountIds]: empty means all accounts; a transfer
///   matches on its **source** account only (the same convention the
///   aggregates use — a transfer counts once under its source account).
/// - [ReportFilter.categoryIds]: empty means all categories; null
///   (uncategorized) never matches a non-empty set.
/// - [ReportFilter.payeeContains]: null/empty means no restriction;
///   otherwise a case-insensitive substring match on the payee
///   (a null payee never matches a non-empty query).
///
/// Soft-deleted rows ([Transaction.deletedAt]) never match.
bool matchesReportFilter(Transaction transaction, ReportFilter filter) {
  if (transaction.deletedAt != null) return false;
  if (!filter.types.contains(transaction.type)) return false;
  final period = filter.period;
  if (period != null && !period.contains(transaction.occurredAt)) {
    return false;
  }
  if (filter.accountIds.isNotEmpty &&
      !filter.accountIds.contains(transaction.accountId)) {
    return false;
  }
  final categoryId = transaction.categoryId;
  if (filter.categoryIds.isNotEmpty &&
      (categoryId == null || !filter.categoryIds.contains(categoryId))) {
    return false;
  }
  final query = filter.payeeContains;
  if (query != null && query.isNotEmpty) {
    final payee = transaction.payee;
    if (payee == null || !payee.toLowerCase().contains(query.toLowerCase())) {
      return false;
    }
  }
  return true;
}
