import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:flutter_test/flutter_test.dart';

import '../database/test_database.dart';

void main() {
  late AppDatabase db;
  late FeatureTips tips;

  setUp(() {
    db = openTestDatabase();
    tips = FeatureTips(db.settingsDao);
  });

  tearDown(() async {
    await db.close();
  });

  group('FeatureTips', () {
    test('fresh database reports every tip as unseen', () async {
      expect(await tips.isSeen(FeatureTipId.budgets), isFalse);
      expect(await tips.isSeen(FeatureTipId.reports), isFalse);
      expect(await tips.isSeen(FeatureTipId.bills), isFalse);
      expect(await tips.isSeen(FeatureTipId.thresholdAlert), isFalse);
    });

    test('markSeen persists per tip id', () async {
      await tips.markSeen(FeatureTipId.budgets);
      expect(await tips.isSeen(FeatureTipId.budgets), isTrue);
      // Other tips are unaffected.
      expect(await tips.isSeen(FeatureTipId.reports), isFalse);
    });

    test('markSeen is idempotent', () async {
      await tips.markSeen(FeatureTipId.reports);
      await tips.markSeen(FeatureTipId.reports);
      expect(await tips.isSeen(FeatureTipId.reports), isTrue);
    });

    test('corrupt flag falls back to unseen', () async {
      await db.settingsDao.setValue(FeatureTipId.bills, 'not json');
      expect(await tips.isSeen(FeatureTipId.bills), isFalse);
      await db.settingsDao.setValue(FeatureTipId.bills, '"yes"');
      expect(await tips.isSeen(FeatureTipId.bills), isFalse);
    });

    test('watchSeen emits unseen then seen', () async {
      final emissions = <bool>[];
      final sub = tips
          .watchSeen(FeatureTipId.thresholdAlert)
          .listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tips.markSeen(FeatureTipId.thresholdAlert);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(emissions, contains(false));
      expect(emissions.last, isTrue);
    });
  });
}
