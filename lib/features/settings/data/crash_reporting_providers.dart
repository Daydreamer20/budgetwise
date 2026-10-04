import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/settings/data/app_version.dart';
import 'package:budgetwise/features/settings/data/crash_reporting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Typed access to the crash-reporting opt-in flag.
final Provider<CrashReportingSettings> crashReportingSettingsProvider =
    Provider<CrashReportingSettings>(
      (ref) =>
          CrashReportingSettings(ref.watch(appDatabaseProvider).settingsDao),
    );

/// Whether crash reporting is on. False while the setting row is missing
/// (fresh installs, corrupt values), so reporting can never be enabled
/// by accident — the opt-in defaults OFF.
final StreamProvider<bool> crashReportingEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(crashReportingSettingsProvider).watchEnabled(),
);

/// Where crash reports are stored. The file store resolves the documents
/// directory lazily, so the platform channel is never touched before the
/// first report — and never at all while the opt-in is off.
///
/// Override with [InMemoryCrashReportStore] in tests.
final Provider<CrashReportStore> crashReportStoreProvider =
    Provider<CrashReportStore>(
      (ref) => FileCrashReportStore(getApplicationDocumentsDirectory),
    );

/// The app-scoped crash-reporting service.
///
/// Inert until [CrashReportingService.start] runs: `main()` starts it
/// only when the opt-in flag is on, and the settings toggle starts/stops
/// it on change. Override in tests with an injected fake.
final Provider<CrashReportingService> crashReportingServiceProvider =
    Provider<CrashReportingService>(
      (ref) => CrashReportingService(
        store: ref.watch(crashReportStoreProvider),
        loadAppVersion: () => ref.read(appVersionProvider.future),
      ),
    );

/// Saved crash reports, newest first. Used by the crash-reports screen.
final FutureProvider<List<CrashReport>> crashReportsProvider =
    FutureProvider<List<CrashReport>>((ref) async {
      final reports = await ref.watch(crashReportStoreProvider).readAll();
      return reports.reversed.toList();
    });
