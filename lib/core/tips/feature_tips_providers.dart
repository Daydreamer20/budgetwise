import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Typed access to the once-only feature-discovery tips.
final Provider<FeatureTips> featureTipsProvider = Provider<FeatureTips>(
  (ref) => FeatureTips(ref.watch(settingsDaoProvider)),
);

/// Whether a tip should currently be shown
/// (true while its seen-flag is missing or false).
final StreamProviderFamily<bool, String> tipVisibleProvider =
    StreamProvider.family<bool, String>((ref, tipId) {
      return ref.watch(featureTipsProvider).watchSeen(tipId).map((seen) {
        return !seen;
      });
    });
