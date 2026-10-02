import 'package:budgetwise/core/database/daos/category_learning_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/ai/data/ai_settings.dart';
import 'package:budgetwise/features/ai/data/fake_receipt_scanner.dart';
import 'package:budgetwise/features/ai/data/mlkit_receipt_scanner.dart';
import 'package:budgetwise/features/ai/domain/receipt_scanner.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Typed access to the AI feature flags.
final Provider<AiSettings> aiSettingsProvider = Provider<AiSettings>(
  (ref) => AiSettings(ref.watch(settingsDaoProvider)),
);

/// Whether receipt scanning is offered in the quick-add sheet
/// (default true).
final StreamProvider<bool> receiptScanEnabledProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(aiSettingsProvider).watchReceiptScanEnabled();
});

/// Whether natural-language quick-add is offered in the quick-add sheet
/// (default true).
final StreamProvider<bool> nlQuickAddEnabledProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(aiSettingsProvider).watchNlQuickAddEnabled();
});

/// The receipt scanner: ML Kit on-device OCR on real devices, overridden
/// with a [FakeReceiptScanner] in tests (ML Kit needs the native plugin).
final Provider<ReceiptScanner> receiptScannerProvider =
    Provider<ReceiptScanner>((ref) => const MlKitReceiptScanner());

/// Whether auto-categorization suggests categories in the quick-add sheet
/// and learns from corrections (default true).
final StreamProvider<bool> autoCategorizationEnabledProvider =
    StreamProvider<bool>((ref) {
      return ref.watch(aiSettingsProvider).watchAutoCategorizationEnabled();
    });

/// Whether smart insights (anomaly detection + monthly summary) are
/// shown on the reports screen (default true).
final StreamProvider<bool> insightsV2EnabledProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(aiSettingsProvider).watchInsightsV2Enabled();
});

/// CategoryLearningDao from the app database: the on-device frequency
/// model behind auto-categorization.
final Provider<CategoryLearningDao> categoryLearningDaoProvider =
    Provider<CategoryLearningDao>(
      (ref) => ref.watch(appDatabaseProvider).categoryLearningDao,
    );

/// Learned correction counts (categoryId → corrections) for one normalized
/// payee keyword. Empty when the keyword is blank or nothing was learned.
///
/// Auto-disposing: the quick-add sheet watches a new instance per keystroke
/// while typing the payee, and stale instances must not linger.
final StreamProviderFamily<Map<String, int>, String>
correctionsForKeywordProvider = StreamProvider.autoDispose
    .family<Map<String, int>, String>((ref, keyword) {
      if (keyword.isEmpty) return Stream.value(<String, int>{});
      return ref
          .watch(categoryLearningDaoProvider)
          .watchCorrectionsForKeyword(keyword);
    });
