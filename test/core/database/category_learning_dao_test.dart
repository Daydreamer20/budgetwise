import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/features/ai/domain/auto_categorizer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

void main() {
  group('CategoryLearningDao', () {
    late AppDatabase db;

    setUp(() {
      db = openTestDatabase();
    });

    tearDown(() async {
      await db.close();
    });

    test('recordCorrection starts at 1 and bumps on repeat', () async {
      final dao = db.categoryLearningDao;
      await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c1');
      expect(await dao.getCorrectionsForKeyword('starbucks'), <String, int>{
        'c1': 1,
      });
      await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c1');
      await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c1');
      expect(await dao.getCorrectionsForKeyword('starbucks'), <String, int>{
        'c1': 3,
      });
    });

    test('different categories get separate rows', () async {
      final dao = db.categoryLearningDao;
      await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c1');
      await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c2');
      expect(await dao.getCorrectionsForKeyword('starbucks'), <String, int>{
        'c1': 1,
        'c2': 1,
      });
    });

    test('different keywords are independent', () async {
      final dao = db.categoryLearningDao;
      await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c1');
      expect(await dao.getCorrectionsForKeyword('jollibee'), isEmpty);
    });

    test('counts saturate at the cap', () async {
      final dao = db.categoryLearningDao;
      for (var i = 0; i < autoCategorizationCorrectionCap + 5; i++) {
        await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c1');
      }
      expect(await dao.getCorrectionsForKeyword('starbucks'), <String, int>{
        'c1': autoCategorizationCorrectionCap,
      });
    });

    test('watchCorrectionsForKeyword emits on every bump', () async {
      final dao = db.categoryLearningDao;
      final emissions = <Map<String, int>>[];
      final sub = dao
          .watchCorrectionsForKeyword('starbucks')
          .listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await dao.recordCorrection(keyword: 'starbucks', categoryId: 'c1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, isNotEmpty);
      expect(emissions.last, <String, int>{'c1': 2});
    });
  });
}
