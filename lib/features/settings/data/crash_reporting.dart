/// Local, opt-in crash reporting (PLAN.md Phase 10, Task 3).
///
/// No backend, no SDK, no network: when the user opts in (default OFF),
/// uncaught Flutter framework errors and uncaught async errors are
/// appended as structured entries to a bounded JSON-lines file in the
/// app documents directory. Reports stay on the device; the user reviews
/// them in the crash-reports screen and shares them only by explicit
/// action. With the toggle off, [maybeStartCrashReporting] never starts
/// the service, so no handler is installed and no file is ever created.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Settings-table keys owned by crash reporting.
class CrashReportingSettingKeys {
  new _();

  /// Whether local crash reporting is enabled (JSON bool). Default false.
  static const String enabled = 'crashReportingEnabled';
}

/// Typed access to the crash-reporting opt-in flag.
///
/// Values are stored JSON-encoded in the key-value [SettingsDao]; reads
/// validate and fall back to `false` so a missing or corrupt row can
/// never enable reporting the user didn't ask for. Follows the
/// PrivacySettings pattern.
class CrashReportingSettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Whether crash reporting is currently on.
  Future<bool> isEnabled() async {
    final raw = await _dao.getValue(CrashReportingSettingKeys.enabled);
    return _decodeBool(raw) ?? false;
  }

  /// Watches [isEnabled]; emits false while the row is missing.
  Stream<bool> watchEnabled() {
    return _dao
        .watchValue(CrashReportingSettingKeys.enabled)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  /// Persists the opt-in flag.
  Future<void> setEnabled({required bool enabled}) {
    return _dao.setValue(
      CrashReportingSettingKeys.enabled,
      jsonEncode(enabled),
    );
  }

  bool? _decodeBool(String? raw) {
    if (raw == null) return null;
    try {
      final value = jsonDecode(raw);
      return value is bool ? value : null;
    } on FormatException {
      return null;
    }
  }
}

/// A single recorded crash.
class CrashReport {
  /// Creates a report.
  const new({
    required this.timestamp,
    required this.errorType,
    required this.message,
    required this.stackTrace,
    required this.appVersion,
    required this.platform,
  });

  /// When the error was recorded (UTC).
  final DateTime timestamp;

  /// The error's runtime type name (e.g. `StateError`).
  final String errorType;

  /// `error.toString()` (truncated).
  final String message;

  /// The stack trace text (truncated).
  final String stackTrace;

  /// The app version string at record time.
  final String appVersion;

  /// `Platform.operatingSystem` at record time.
  final String platform;

  /// Serializes to a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'errorType': errorType,
    'message': message,
    'stackTrace': stackTrace,
    'appVersion': appVersion,
    'platform': platform,
  };

  /// Parses a [toJson] map; returns null for malformed entries so one
  /// corrupt line can never break the whole journal.
  static CrashReport? fromJson(Map<String, Object?> json) {
    try {
      final timestamp = DateTime.tryParse(json['timestamp'] as String? ?? '');
      final errorType = json['errorType'] as String?;
      final message = json['message'] as String?;
      if (timestamp == null || errorType == null || message == null) {
        return null;
      }
      return CrashReport(
        timestamp: timestamp,
        errorType: errorType,
        message: message,
        stackTrace: json['stackTrace'] as String? ?? '',
        appVersion: json['appVersion'] as String? ?? '',
        platform: json['platform'] as String? ?? '',
      );
    } on Object {
      return null;
    }
  }
}

/// Persistence for crash reports.
abstract interface class CrashReportStore {
  /// Appends [report], keeping the journal bounded.
  Future<void> append(CrashReport report);

  /// All saved reports, oldest first. Never throws for corrupt data.
  Future<List<CrashReport>> readAll();

  /// Deletes every saved report.
  Future<void> clear();

  /// The journal as a shareable file, or null when this store has no
  /// file (or the file doesn't exist yet).
  Future<File?> shareableFile();
}

/// In-memory store for tests.
class InMemoryCrashReportStore implements CrashReportStore {
  /// Creates the store, optionally pre-seeded.
  new([List<CrashReport>? seed]) : _reports = [...?seed];

  final List<CrashReport> _reports;

  /// How many reports are currently stored.
  int get length => _reports.length;

  @override
  Future<void> append(CrashReport report) async {
    _reports.add(report);
    while (_reports.length > maxCrashReports) {
      _reports.removeAt(0);
    }
  }

  @override
  Future<List<CrashReport>> readAll() async =>
      List<CrashReport>.unmodifiable(_reports);

  @override
  Future<void> clear() async => _reports.clear();

  @override
  Future<File?> shareableFile() async => null;
}

/// File store: a bounded JSON-lines journal in the app documents
/// directory. The file is created lazily on the first append — with the
/// opt-in off, it never exists.
class FileCrashReportStore implements CrashReportStore {
  /// Creates the store; [_resolveDirectory] is called lazily so the
  /// platform channel is never touched before the first report.
  new(this._resolveDirectory);

  final Future<Directory> Function() _resolveDirectory;

  /// The journal file name.
  static const String fileName = 'crash_reports.jsonl';

  Future<File> _file() async {
    final dir = await _resolveDirectory();
    return File(p.join(dir.path, fileName));
  }

  @override
  Future<void> append(CrashReport report) async {
    final file = await _file();
    final existing = _readLines(file);
    final kept = existing.length >= maxCrashReports
        ? existing.sublist(existing.length - maxCrashReports + 1)
        : existing;
    // Synchronous IO so reporting also completes inside widget-test
    // FakeAsync zones (awaited dart:io never completes there).
    file.writeAsStringSync(
      '${[...kept, jsonEncode(report.toJson())].join('\n')}\n',
      flush: true,
    );
  }

  @override
  Future<List<CrashReport>> readAll() async {
    final file = await _file();
    final lines = _readLines(file);
    final reports = <CrashReport>[];
    for (final line in lines) {
      final report = _parseLine(line);
      if (report != null) reports.add(report);
    }
    return reports;
  }

  /// Parses one journal line; null when the line is corrupt. A corrupt
  /// line is skipped — it must never break the whole journal.
  CrashReport? _parseLine(String line) {
    try {
      final decoded = jsonDecode(line);
      if (decoded is Map<String, Object?>) {
        return CrashReport.fromJson(decoded);
      }
    } on FormatException {
      // Skip.
    }
    return null;
  }

  @override
  Future<void> clear() async {
    final file = await _file();
    if (file.existsSync()) {
      file.deleteSync();
    }
  }

  @override
  Future<File?> shareableFile() async {
    final file = await _file();
    return file.existsSync() ? file : null;
  }

  List<String> _readLines(File file) {
    if (!file.existsSync()) return const [];
    try {
      return file
          .readAsLinesSync()
          .where((line) => line.trim().isNotEmpty)
          .toList();
    } on Object {
      // A corrupt journal reads as empty rather than breaking the UI.
      return const [];
    }
  }
}

/// Maximum crash reports kept (oldest are dropped first).
const int maxCrashReports = 50;

/// Installs the framework/async error handlers; [onError] funnels every
/// captured error into the service. Injectable so tests never touch the
/// global handlers.
typedef CrashErrorHandlerInstaller = void Function({
  required void Function(Object error, StackTrace stack) onError,
});

/// The production installer: chains [FlutterError.onError] (previous
/// handler still runs first) and captures uncaught async errors via
/// [PlatformDispatcher.onError].
void defaultCrashErrorHandlerInstaller({
  required void Function(Object error, StackTrace stack) onError,
}) {
  final previousFlutter = FlutterError.onError;
  FlutterError.onError = (details) {
    previousFlutter?.call(details);
    onError(details.exception, details.stack ?? StackTrace.empty);
  };
  final previousPlatform = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    if (previousPlatform != null) {
      previousPlatform(error, stack);
    }
    onError(error, stack);
    return true;
  };
}

/// Records uncaught errors to the [CrashReportStore] while running.
///
/// Constructing the service is inert; only [start] installs the global
/// error handlers. [stop] uninstalls them; [disable] additionally wipes
/// the journal (revoking consent deletes what was recorded).
class CrashReportingService {
  /// Creates the service.
  new({
    required this._store,
    this._installErrorHandlers = defaultCrashErrorHandlerInstaller,
    Future<String> Function()? loadAppVersion,
    DateTime Function()? clock,
  }) : _loadAppVersion = loadAppVersion ?? _defaultLoadAppVersion,
       _clock = clock ?? DateTime.now;

  final CrashReportStore _store;
  final CrashErrorHandlerInstaller _installErrorHandlers;
  final Future<String> Function() _loadAppVersion;
  final DateTime Function() _clock;

  bool _running = false;
  String? _cachedAppVersion;

  /// Whether the service is currently recording.
  bool get isRunning => _running;

  /// Installs the error handlers. Idempotent.
  Future<void> start() async {
    if (_running) return;
    _running = true;
    _installErrorHandlers(
      onError: (error, stack) {
        unawaited(recordError(error, stack));
      },
    );
  }

  /// Stops recording. Installed handlers become no-ops via [isRunning].
  Future<void> stop() async {
    _running = false;
  }

  /// Stops recording and deletes every saved report.
  Future<void> disable() async {
    await stop();
    await _store.clear();
  }

  /// Records [error]. A no-op unless the service is running — with the
  /// opt-in off, this path never executes.
  Future<void> recordError(Object error, StackTrace stack) async {
    if (!_running) return;
    _cachedAppVersion ??= await _loadAppVersion();
    await _store.append(
      CrashReport(
        timestamp: _clock().toUtc(),
        errorType: error.runtimeType.toString(),
        message: _truncate(error.toString(), 2000),
        stackTrace: _truncate(stack.toString(), 20000),
        appVersion: _cachedAppVersion ?? '',
        platform: Platform.operatingSystem,
      ),
    );
  }

  static String _truncate(String value, int maxLength) {
    return value.length <= maxLength
        ? value
        : '${value.substring(0, maxLength)}…';
  }
}

Future<String> _defaultLoadAppVersion() async => 'unknown';

/// Starts [service] only when [enabled] is true.
///
/// This is the single gate for the opt-in: with the toggle off, no
/// crash-reporting code path executes — no handlers are installed, the
/// store is never touched, and no file is created.
Future<void> maybeStartCrashReporting({
  required bool enabled,
  required CrashReportingService service,
}) async {
  if (enabled) {
    await service.start();
  }
}
