import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

BudgetDraft _draft({
  String? name = 'Groceries',
  BudgetScope scope = BudgetScope.overall,
  int amountMinor = 50000,
  String currencyCode = 'PHP',
  BudgetPeriodType periodType = BudgetPeriodType.monthly,
  DateTime? anchorStartDate,
  DateTime? customEndDate,
  int? monthStartDay,
  bool rolloverEnabled = false,
  List<String>? alertThresholds,
  List<BudgetAllocationDraft> allocations = const <BudgetAllocationDraft>[],
}) {
  return BudgetDraft(
    name: name,
    scope: scope,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    periodType: periodType,
    anchorStartDate: anchorStartDate ?? DateTime(2026, 10, 15),
    customEndDate: customEndDate,
    monthStartDay: monthStartDay,
    rolloverEnabled: rolloverEnabled,
    alertThresholds: alertThresholds,
    allocations: allocations,
  );
}

Future<String> _category(AppDatabase db, String name) {
  return db.categoriesDao.createCategory(
    name: name,
    kind: CategoryKind.expense,
  );
}

/// Expects [action] to throw [BudgetValidationException] and leave the
/// budgets table empty.
Future<void> _expectRejected(
  AppDatabase db,
  Future<void> Function() action,
) async {
  await expectLater(action(), throwsA(isA<BudgetValidationException>()));
  expect(await db.budgetsDao.watchBudgets().first, isEmpty);
}

void main() {
  group('BudgetService validation', () {
    test('rejects non-positive amounts', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      await _expectRejected(
        db,
        () => service.createBudget(_draft(amountMinor: 0)),
      );
      await _expectRejected(
        db,
        () => service.createBudget(_draft(amountMinor: -100)),
      );
    });

    test('rejects unsupported currency and blank names', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      await _expectRejected(
        db,
        () => service.createBudget(_draft(currencyCode: 'XX')),
      );
      await _expectRejected(
        db,
        () => service.createBudget(_draft(name: '   ')),
      );
    });

    test('rejects inconsistent period fields', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      // Custom range without an end date.
      await _expectRejected(
        db,
        () => service.createBudget(_draft(periodType: BudgetPeriodType.custom)),
      );
      // End before start.
      await _expectRejected(
        db,
        () => service.createBudget(
          _draft(
            periodType: BudgetPeriodType.custom,
            anchorStartDate: DateTime(2026, 10, 10),
            customEndDate: DateTime(2026, 10),
          ),
        ),
      );
      // Monthly with a custom end date.
      await _expectRejected(
        db,
        () =>
            service.createBudget(_draft(customEndDate: DateTime(2026, 10, 31))),
      );
      // Month-start day outside 1..31.
      await _expectRejected(
        db,
        () => service.createBudget(_draft(monthStartDay: 0)),
      );
      await _expectRejected(
        db,
        () => service.createBudget(_draft(monthStartDay: 32)),
      );
    });

    test('rejects malformed alert thresholds', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      for (final bad in ['0', '0.0', '1.5', 'abc', '-0.5', '']) {
        await _expectRejected(
          db,
          () => service.createBudget(_draft(alertThresholds: [bad])),
        );
      }
    });

    test('accepts valid alert thresholds', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      final id = await service.createBudget(
        _draft(alertThresholds: const ['0.5', '0.8', '1.0']),
      );
      final budget = await db.budgetsDao.getBudget(id);
      expect(budget!.alertThresholdsJson, '["0.5","0.8","1.0"]');
    });

    test('rejects scope/allocation mismatches', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);
      final foodId = await _category(db, 'Food');
      final transportId = await _category(db, 'Transport');
      BudgetAllocationDraft alloc(String id) =>
          BudgetAllocationDraft(categoryId: id, allocatedMinor: 10000);

      // Overall must have no allocations.
      await _expectRejected(
        db,
        () => service.createBudget(_draft(allocations: [alloc(foodId)])),
      );
      // Category scope needs exactly one.
      await _expectRejected(
        db,
        () => service.createBudget(_draft(scope: BudgetScope.category)),
      );
      await _expectRejected(
        db,
        () => service.createBudget(
          _draft(
            scope: BudgetScope.category,
            allocations: [alloc(foodId), alloc(transportId)],
          ),
        ),
      );
      // Group scope needs at least one.
      await _expectRejected(
        db,
        () => service.createBudget(_draft(scope: BudgetScope.group)),
      );
      // Duplicate category in one draft.
      await _expectRejected(
        db,
        () => service.createBudget(
          _draft(
            scope: BudgetScope.group,
            allocations: [alloc(foodId), alloc(foodId)],
          ),
        ),
      );
      // Non-positive allocation.
      await _expectRejected(
        db,
        () => service.createBudget(
          _draft(
            scope: BudgetScope.category,
            allocations: [
              BudgetAllocationDraft(categoryId: foodId, allocatedMinor: 0),
            ],
          ),
        ),
      );
    });
  });

  group('BudgetService CRUD', () {
    test('create writes the budget and its allocations', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);
      final foodId = await _category(db, 'Food');
      final transportId = await _category(db, 'Transport');

      final id = await service.createBudget(
        _draft(
          scope: BudgetScope.group,
          allocations: [
            BudgetAllocationDraft(categoryId: foodId, allocatedMinor: 30000),
            BudgetAllocationDraft(
              categoryId: transportId,
              allocatedMinor: 20000,
            ),
          ],
        ),
      );

      final budget = await db.budgetsDao.getBudget(id);
      expect(budget, isNotNull);
      expect(budget!.name, 'Groceries');
      expect(budget.amountMinor, 50000);
      expect(budget.currencyCode, 'PHP');
      expect(budget.isActive, isTrue);

      final allocations = await db.budgetsDao.getAllocations(id);
      expect(allocations, hasLength(2));
    });

    test('update replaces allocations wholesale', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);
      final foodId = await _category(db, 'Food');
      final transportId = await _category(db, 'Transport');

      final id = await service.createBudget(
        _draft(
          scope: BudgetScope.group,
          allocations: [
            BudgetAllocationDraft(categoryId: foodId, allocatedMinor: 30000),
          ],
        ),
      );

      await service.updateBudget(
        id,
        _draft(
          name: 'Food & transport',
          scope: BudgetScope.group,
          allocations: [
            BudgetAllocationDraft(
              categoryId: transportId,
              allocatedMinor: 20000,
            ),
          ],
        ),
      );

      final budget = await db.budgetsDao.getBudget(id);
      expect(budget!.name, 'Food & transport');
      final allocations = await db.budgetsDao.getAllocations(id);
      expect(allocations, hasLength(1));
      expect(allocations.single.categoryId, transportId);
    });

    test('update of an unknown budget throws and writes nothing', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      await expectLater(
        service.updateBudget('nope', _draft()),
        throwsA(isA<BudgetValidationException>()),
      );
      expect(await db.budgetsDao.watchBudgets().first, isEmpty);
    });

    test('a mid-write failure rolls back to zero rows', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);
      final foodId = await _category(db, 'Food');

      await expectLater(
        db.transaction(() async {
          await service.createBudget(
            _draft(
              scope: BudgetScope.category,
              allocations: [
                BudgetAllocationDraft(
                  categoryId: foodId,
                  allocatedMinor: 30000,
                ),
              ],
            ),
          );
          throw StateError('boom');
        }),
        throwsStateError,
      );

      // The service's inner transaction nested as a savepoint: the outer
      // throw rolled everything back.
      expect(await db.budgetsDao.watchBudgets().first, isEmpty);
      expect(await db.select(db.budgetCategories).get(), isEmpty);
    });
  });

  group('BudgetService.copyLastPeriod', () {
    test('monthly: copies fields and advances the anchor', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);
      final foodId = await _category(db, 'Food');

      final sourceId = await service.createBudget(
        _draft(
          name: 'Food budget',
          scope: BudgetScope.category,
          amountMinor: 40000,
          anchorStartDate: DateTime(2026, 10, 15),
          monthStartDay: 1,
          rolloverEnabled: true,
          alertThresholds: const ['0.8'],
          allocations: [
            BudgetAllocationDraft(categoryId: foodId, allocatedMinor: 40000),
          ],
        ),
      );

      final copyId = await service.copyLastPeriod(sourceId);

      expect(copyId, isNot(sourceId));
      final copy = await db.budgetsDao.getBudget(copyId);
      expect(copy, isNotNull);
      expect(copy!.name, 'Food budget');
      expect(copy.scope, BudgetScope.category);
      expect(copy.amountMinor, 40000);
      expect(copy.anchorStartDate, DateTime(2026, 11));
      expect(copy.customEndDate, isNull);
      expect(copy.monthStartDay, 1);
      expect(copy.rolloverEnabled, isTrue);
      expect(copy.alertThresholdsJson, '["0.8"]');
      expect(copy.isActive, isTrue);

      final allocations = await db.budgetsDao.getAllocations(copyId);
      expect(allocations, hasLength(1));
      expect(allocations.single.categoryId, foodId);
      expect(allocations.single.allocatedMinor, 40000);

      // The source is untouched: still active, still October.
      final source = await db.budgetsDao.getBudget(sourceId);
      expect(source!.isActive, isTrue);
      expect(source.anchorStartDate, DateTime(2026, 10, 15));
    });

    test('weekly: advances the anchor by 7 days', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      final sourceId = await service.createBudget(
        _draft(
          periodType: BudgetPeriodType.weekly,
          anchorStartDate: DateTime(2026, 10),
        ),
      );

      final copyId = await service.copyLastPeriod(sourceId);
      final copy = await db.budgetsDao.getBudget(copyId);
      expect(copy!.anchorStartDate, DateTime(2026, 10, 8));
      expect(copy.periodType, BudgetPeriodType.weekly);
    });

    test('custom (one-time): shifts the explicit range', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      final sourceId = await service.createBudget(
        _draft(
          name: 'Japan trip',
          periodType: BudgetPeriodType.custom,
          anchorStartDate: DateTime(2026, 10),
          customEndDate: DateTime(2026, 10, 10),
        ),
      );

      final copyId = await service.copyLastPeriod(sourceId);
      final copy = await db.budgetsDao.getBudget(copyId);
      expect(copy!.name, 'Japan trip');
      expect(copy.anchorStartDate, DateTime(2026, 10, 11));
      expect(copy.customEndDate, DateTime(2026, 10, 20));
    });

    test('copying an unknown budget throws and writes nothing', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      await expectLater(
        service.copyLastPeriod('nope'),
        throwsA(isA<BudgetValidationException>()),
      );
      expect(await db.budgetsDao.watchBudgets().first, isEmpty);
    });
  });

  group('explicit one-time ranges', () {
    test('rejects a custom range whose end is not after the start', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      // Single-day range: end equals start.
      await _expectRejected(
        db,
        () => service.createBudget(
          _draft(
            periodType: BudgetPeriodType.custom,
            anchorStartDate: DateTime(2026, 10, 5),
            customEndDate: DateTime(2026, 10, 5),
          ),
        ),
      );
      // End before start.
      await _expectRejected(
        db,
        () => service.createBudget(
          _draft(
            periodType: BudgetPeriodType.custom,
            anchorStartDate: DateTime(2026, 10, 10),
            customEndDate: DateTime(2026, 10, 9),
          ),
        ),
      );
    });

    test('accepts a custom range whose end is after the start', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      final id = await service.createBudget(
        _draft(
          periodType: BudgetPeriodType.custom,
          anchorStartDate: DateTime(2026, 10),
          customEndDate: DateTime(2026, 10, 2),
        ),
      );
      final budget = await db.budgetsDao.getBudget(id);
      expect(budget, isNotNull);
      expect(budget!.anchorStartDate, DateTime(2026, 10));
      expect(budget.customEndDate, DateTime(2026, 10, 2));
    });
  });

  group('BudgetDraft.fromBudget', () {
    test('prefills every field from the stored budget', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);
      final foodId = await _category(db, 'Food');

      final sourceId = await service.createBudget(
        _draft(
          name: 'Japan trip',
          scope: BudgetScope.category,
          amountMinor: 120000,
          currencyCode: 'USD',
          periodType: BudgetPeriodType.custom,
          anchorStartDate: DateTime(2026, 9),
          customEndDate: DateTime(2026, 9, 10),
          rolloverEnabled: true,
          alertThresholds: const ['0.8'],
          allocations: [
            BudgetAllocationDraft(categoryId: foodId, allocatedMinor: 120000),
          ],
        ),
      );
      final budget = await db.budgetsDao.getBudget(sourceId);
      final allocations = await db.budgetsDao.getAllocations(sourceId);

      final draft = BudgetDraft.fromBudget(budget!, allocations);

      expect(draft.name, 'Japan trip');
      expect(draft.scope, BudgetScope.category);
      expect(draft.amountMinor, 120000);
      expect(draft.currencyCode, 'USD');
      expect(draft.periodType, BudgetPeriodType.custom);
      expect(draft.anchorStartDate, DateTime(2026, 9));
      expect(draft.customEndDate, DateTime(2026, 9, 10));
      expect(draft.monthStartDay, isNull);
      expect(draft.rolloverEnabled, isTrue);
      expect(draft.alertThresholds, ['0.8']);
      expect(draft.allocations, hasLength(1));
      expect(draft.allocations.single.categoryId, foodId);
      expect(draft.allocations.single.allocatedMinor, 120000);
    });
  });

  group('nextPeriodCopyExists', () {
    test('false for unknown budgets and before any copy', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      expect(await service.nextPeriodCopyExists('nope'), isFalse);

      final id = await service.createBudget(_draft());
      expect(await service.nextPeriodCopyExists(id), isFalse);
    });

    test('true after copying, even when the copy is archived', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      final id = await service.createBudget(
        _draft(anchorStartDate: DateTime(2026, 10, 15)),
      );
      final copyId = await service.copyLastPeriod(id);
      expect(await service.nextPeriodCopyExists(id), isTrue);

      await service.setBudgetArchived(copyId, archived: true);
      expect(await service.nextPeriodCopyExists(id), isTrue);
    });

    test('false again after the copy is deleted', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      final id = await service.createBudget(
        _draft(anchorStartDate: DateTime(2026, 10, 15)),
      );
      final copyId = await service.copyLastPeriod(id);
      await service.deleteBudget(copyId);
      expect(await service.nextPeriodCopyExists(id), isFalse);
    });

    test('ignores same-window budgets with a different name', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = BudgetService(db);

      final id = await service.createBudget(
        _draft(anchorStartDate: DateTime(2026, 10, 15)),
      );
      // Same next window (November) but a different budget, not a copy.
      await service.createBudget(
        _draft(name: 'Dining', anchorStartDate: DateTime(2026, 11)),
      );
      expect(await service.nextPeriodCopyExists(id), isFalse);
    });
  });
}
