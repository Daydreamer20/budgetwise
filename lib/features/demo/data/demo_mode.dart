import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/demo/data/demo_mode_state.dart';
import 'package:budgetwise/features/demo/data/demo_seeder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Controls the demo sandbox.
///
/// Entering demo mode flips [demoModeActiveProvider], which rebuilds
/// [appDatabaseProvider] onto the separate demo database file, then seeds
/// it (once — [DemoSeeder.seedIfNeeded] no-ops afterwards). The real
/// database is never opened on this path, so entering demo mode works on
/// a fresh install with no real database yet.
///
/// Exiting flips the flag back; the provider rebuilds onto the real
/// database and closes the demo one.
class DemoModeController {
  /// Creates the controller.
  new(this._ref);

  final Ref _ref;

  Future<void>? _entering;

  /// Enters demo mode, seeding the demo database on first entry.
  ///
  /// Concurrent calls share one in-flight entry. When seeding fails the
  /// flag is reset and the error rethrown, leaving the real database
  /// untouched.
  Future<void> enterDemo() => _entering ??= _enterDemo();

  Future<void> _enterDemo() async {
    try {
      _ref.read(demoModeActiveProvider.notifier).state = true;
      // The provider below now resolves to the demo database (opened
      // lazily by [demoDatabaseOpenerProvider]); the real opener is not
      // consulted, so the real database file is never touched.
      final db = _ref.read(appDatabaseProvider);
      await DemoSeeder(db).seedIfNeeded();
    } catch (_) {
      _ref.read(demoModeActiveProvider.notifier).state = false;
      rethrow;
    } finally {
      _entering = null;
    }
  }

  /// Exits demo mode, returning the app to the real database.
  void exitDemo() {
    _ref.read(demoModeActiveProvider.notifier).state = false;
  }
}

/// The [DemoModeController], exposed via Riverpod.
final Provider<DemoModeController> demoModeControllerProvider =
    Provider<DemoModeController>(DemoModeController.new);
