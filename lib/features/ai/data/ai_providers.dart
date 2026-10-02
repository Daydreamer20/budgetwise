import 'package:budgetwise/features/ai/data/ai_settings.dart';
import 'package:budgetwise/features/ai/data/fake_receipt_scanner.dart';
import 'package:budgetwise/features/ai/data/mlkit_receipt_scanner.dart';
import 'package:budgetwise/features/ai/domain/receipt_scanner.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// The receipt scanner: ML Kit on-device OCR on real devices, overridden
/// with a [FakeReceiptScanner] in tests (ML Kit needs the native plugin).
final Provider<ReceiptScanner> receiptScannerProvider =
    Provider<ReceiptScanner>((ref) => const MlKitReceiptScanner());
