import 'package:budgetwise/core/database/daos/category_learning_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/ai/data/ai_settings.dart';
import 'package:budgetwise/features/ai/data/fake_receipt_scanner.dart';
import 'package:budgetwise/features/ai/data/mlkit_receipt_scanner.dart';
import 'package:budgetwise/features/ai/data/remote_chat_settings.dart';
import 'package:budgetwise/features/ai/domain/receipt_scanner.dart';
import 'package:budgetwise/features/ai/domain/remote_chat.dart';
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

/// Typed access to the remote-chat settings.
final Provider<RemoteChatSettings> remoteChatSettingsProvider =
    Provider<RemoteChatSettings>(
      (ref) => RemoteChatSettings(ref.watch(settingsDaoProvider)),
    );

/// Whether remote chat is enabled (default false — explicit opt-in).
final StreamProvider<bool> remoteChatEnabledProvider = StreamProvider<bool>((
  ref,
) {
  return ref.watch(remoteChatSettingsProvider).watchRemoteChatEnabled();
});

/// The validated HTTPS endpoint, or null when unset/invalid.
final StreamProvider<Uri?> remoteChatEndpointProvider = StreamProvider<Uri?>((
  ref,
) {
  return ref.watch(remoteChatSettingsProvider).watchEndpoint();
});

/// The effective remote-chat configuration, or null when remote chat
/// is not fully configured (flag off, no endpoint, or no API key).
///
/// The key-store read is not reactive, so the setup sheet invalidates
/// this provider after saving or disabling.
final FutureProvider<RemoteChatConfig?> remoteChatConfigProvider =
    FutureProvider<RemoteChatConfig?>((ref) async {
      // `.future` async-waits for each stream's latest emission, so this
      // converges whether the streams already emitted (widgets) or not
      // yet (raw containers); every new emission rebuilds this provider.
      final enabled = await ref.watch(remoteChatEnabledProvider.future);
      if (!enabled) return null;
      final endpoint = await ref.watch(remoteChatEndpointProvider.future);
      if (endpoint == null) return null;
      final apiKey = await ref.watch(remoteChatKeyStoreProvider).readApiKey();
      if (apiKey == null || apiKey.isEmpty) return null;
      return RemoteChatConfig(endpoint: endpoint, apiKey: apiKey);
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
