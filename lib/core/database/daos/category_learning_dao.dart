import 'dart:math';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/category_learning.dart';
import 'package:budgetwise/features/ai/domain/auto_categorizer.dart';
import 'package:drift/drift.dart';

part 'category_learning_dao.g.dart';

/// Data access for [CategoryLearning]: the on-device frequency model behind
/// auto-categorization (Phase 8, Task 2).
///
/// Corrections are recorded through [recordCorrection], which upserts the
/// (keyword, category) row and saturates at 100 corrections (see
/// `autoCategorizationCorrectionCap` in the AI domain layer). Reads are
/// reactive so the quick-add sheet re-evaluates its suggestion as the user
/// types the payee.
@DriftAccessor(tables: [CategoryLearning])
class CategoryLearningDao extends DatabaseAccessor<AppDatabase>
    with _$CategoryLearningDaoMixin {
  /// Creates the DAO on the given database.
  new(super.attachedDatabase);

  /// Watches the correction counts for [keyword]: categoryId → corrections.
  Stream<Map<String, int>> watchCorrectionsForKeyword(String keyword) {
    final query = select(categoryLearning)
      ..where((r) => r.keyword.equals(keyword));
    return query.watch().map((rows) {
      return <String, int>{
        for (final row in rows) row.categoryId: row.corrections,
      };
    });
  }

  /// One-shot read of the correction counts for [keyword].
  Future<Map<String, int>> getCorrectionsForKeyword(String keyword) async {
    final rows = await (select(
      categoryLearning,
    )..where((r) => r.keyword.equals(keyword))).get();
    return <String, int>{
      for (final row in rows) row.categoryId: row.corrections,
    };
  }

  /// Records one user correction for ([keyword], [categoryId]): inserts the
  /// row on first sight, otherwise bumps [CategoryLearning.corrections] by
  /// one, saturating at [autoCategorizationCorrectionCap].
  Future<void> recordCorrection({
    required String keyword,
    required String categoryId,
  }) async {
    await transaction(() async {
      final existing =
          await (select(categoryLearning)..where(
                (r) =>
                    r.keyword.equals(keyword) & r.categoryId.equals(categoryId),
              ))
              .getSingleOrNull();
      final next = existing == null
          ? 1
          : min(existing.corrections + 1, autoCategorizationCorrectionCap);
      await into(categoryLearning).insertOnConflictUpdate(
        CategoryLearningCompanion(
          keyword: Value(keyword),
          categoryId: Value(categoryId),
          corrections: Value(next),
        ),
      );
    });
  }
}
