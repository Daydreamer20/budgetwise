import 'dart:io';

import 'package:budgetwise/features/settings/data/crash_reporting.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// A [CrashReportStore] that counts appends.
class _CountingStore extends InMemoryCrashReportStore {
  int appends = 0;

  @override
  Future<void> append(CrashReport report) async {
    appends++;
    await super.append(report);
  }
}

/// Records installer invocations and captures the error funnel.
class _FakeInstaller {
  int installCount = 0;
  void Function(Object error, StackTrace stack)? onError;

  void install({
    required void Function(Object error, StackTrace stack) onError,
  }) {
    installCount++;
    this.onError = onError;
  }
}

CrashReportingService _service({
  CrashReportStore? store,
  _FakeInstaller? installer,
}) {
  final fake = installer ?? _FakeInstaller();
  return CrashReportingService(
    store: store ?? InMemoryCrashReportStore(),
    installErrorHandlers: fake.install,
    loadAppVersion: () async => '1.0.0 (1)',
    clock: () => DateTime.utc(2026, 10, 4, 12),
  );
}

void main() {
  group('CrashReportingSettings', () {
    test('defaults to OFF', () async {
      final db = openTestDatabase();
      try {
        final settings = CrashReportingSettings(db.settingsDao);
        expect(await settings.isEnabled(), isFalse);
      } finally {
        await db.close();
      }
    });

    test('round-trips the opt-in flag', () async {
      final db = openTestDatabase();
      try {
        final settings = CrashReportingSettings(db.settingsDao);
        await settings.setEnabled(enabled: true);
        expect(await settings.isEnabled(), isTrue);
        await settings.setEnabled(enabled: false);
        expect(await settings.isEnabled(), isFalse);
      } finally {
        await db.close();
      }
    });

    test('corrupt value falls back to OFF', () async {
      final db = openTestDatabase();
      try {
        await db.settingsDao.setValue(
          CrashReportingSettingKeys.enabled,
          'not-json',
        );
        final settings = CrashReportingSettings(db.settingsDao);
        expect(await settings.isEnabled(), isFalse);
      } finally {
        await db.close();
      }
    });

    test('watch emits changes', () async {
      final db = openTestDatabase();
      try {
        final settings = CrashReportingSettings(db.settingsDao);
        final emissions = <bool>[];
        final sub = settings.watchEnabled().listen(emissions.add);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await settings.setEnabled(enabled: true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await settings.setEnabled(enabled: false);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await sub.cancel();
        expect(emissions.first, isFalse);
        expect(emissions, contains(true));
        expect(emissions.last, isFalse);
      } finally {
        await db.close();
      }
    });
  });

  group('maybeStartCrashReporting (the opt-in gate)', () {
    test('when OFF: zero crash-reporting code paths execute', () async {
      final store = _CountingStore();
      final installer = _FakeInstaller();
      final service = _service(store: store, installer: installer);

      await maybeStartCrashReporting(enabled: false, service: service);

      expect(installer.installCount, equals(0));
      expect(service.isRunning, isFalse);
      expect(store.appends, equals(0));
      expect(store.length, equals(0));
      // Recording directly is also a no-op while not running.
      await service.recordError(StateError('boom'), StackTrace.empty);
      expect(store.appends, equals(0));
    });

    test('when OFF: a file store never creates its journal file', () async {
      final dir = await Directory.systemTemp.createTemp('bw-crash-off-');
      try {
        final store = FileCrashReportStore(() async => dir);
        final service = _service(store: store);
        await maybeStartCrashReporting(enabled: false, service: service);
        expect(
          File('${dir.path}/${FileCrashReportStore.fileName}').existsSync(),
          isFalse,
        );
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('when ON: the service starts and records', () async {
      final store = _CountingStore();
      final installer = _FakeInstaller();
      final service = _service(store: store, installer: installer);

      await maybeStartCrashReporting(enabled: true, service: service);

      expect(installer.installCount, equals(1));
      expect(service.isRunning, isTrue);
      installer.onError!(StateError('boom'), StackTrace.empty);
      // The funnel records asynchronously.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(store.appends, equals(1));
    });
  });

  group('CrashReportingService', () {
    test('start is idempotent', () async {
      final installer = _FakeInstaller();
      final service = _service(installer: installer);
      await service.start();
      await service.start();
      expect(installer.installCount, equals(1));
      expect(service.isRunning, isTrue);
    });

    test('records error type, message, stack, version, platform', () async {
      final store = InMemoryCrashReportStore();
      final installer = _FakeInstaller();
      final service = _service(store: store, installer: installer);
      await service.start();

      final stack = StackTrace.fromString('frame1\nframe2');
      installer.onError!(const FormatException('bad input'), stack);
      await Future<void>.delayed(Duration.zero);

      final reports = await store.readAll();
      expect(reports, hasLength(1));
      final report = reports.single;
      expect(report.errorType, equals('FormatException'));
      expect(report.message, contains('bad input'));
      expect(report.stackTrace, equals('frame1\nframe2'));
      expect(report.appVersion, equals('1.0.0 (1)'));
      expect(report.platform, equals(Platform.operatingSystem));
      expect(report.timestamp, equals(DateTime.utc(2026, 10, 4, 12)));
    });

    test('truncates very long messages and stack traces', () async {
      final store = InMemoryCrashReportStore();
      final service = _service(store: store);
      await service.start();
      await service.recordError(
        StateError('x' * 5000),
        StackTrace.fromString('y' * 50000),
      );
      final report = (await store.readAll()).single;
      expect(report.message.length, lessThanOrEqualTo(2001));
      expect(report.stackTrace.length, lessThanOrEqualTo(20001));
    });

    test('stop makes recording a no-op', () async {
      final store = _CountingStore();
      final installer = _FakeInstaller();
      final service = _service(store: store, installer: installer);
      await service.start();
      await service.stop();
      expect(service.isRunning, isFalse);
      installer.onError!(StateError('boom'), StackTrace.empty);
      await service.recordError(StateError('boom'), StackTrace.empty);
      await Future<void>.delayed(Duration.zero);
      expect(store.appends, equals(0));
    });

    test('disable stops and wipes the journal', () async {
      final store = InMemoryCrashReportStore();
      final service = _service(store: store);
      await service.start();
      await service.recordError(StateError('boom'), StackTrace.empty);
      expect(store.length, equals(1));
      await service.disable();
      expect(service.isRunning, isFalse);
      expect(store.length, equals(0));
    });
  });

  group('InMemoryCrashReportStore', () {
    test('is bounded: oldest reports are dropped first', () async {
      final store = InMemoryCrashReportStore();
      for (var i = 0; i < maxCrashReports + 5; i++) {
        await store.append(
          CrashReport(
            timestamp: DateTime.utc(2026, 10, 4),
            errorType: 'StateError',
            message: 'error $i',
            stackTrace: '',
            appVersion: '1.0.0 (1)',
            platform: 'linux',
          ),
        );
      }
      final reports = await store.readAll();
      expect(reports, hasLength(maxCrashReports));
      expect(reports.first.message, equals('error 5'));
      expect(reports.last.message, equals('error ${maxCrashReports + 4}'));
    });

    test('shareableFile is null (no file backing)', () async {
      expect(await InMemoryCrashReportStore().shareableFile(), isNull);
    });
  });

  group('FileCrashReportStore', () {
    Future<Directory> tempDir() =>
        Directory.systemTemp.createTemp('bw-crash-store-');

    CrashReport makeReport(String message) => CrashReport(
      timestamp: DateTime.utc(2026, 10, 4, 12),
      errorType: 'StateError',
      message: message,
      stackTrace: 'stack',
      appVersion: '1.0.0 (1)',
      platform: 'linux',
    );

    test('round-trips reports as JSON lines', () async {
      final dir = await tempDir();
      try {
        final store = FileCrashReportStore(() async => dir);
        await store.append(makeReport('first'));
        await store.append(makeReport('second'));
        final reports = await store.readAll();
        expect(reports.map((r) => r.message), equals(['first', 'second']));
        expect(reports.first.errorType, equals('StateError'));
        expect(reports.first.appVersion, equals('1.0.0 (1)'));
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('skips corrupt lines instead of failing', () async {
      final dir = await tempDir();
      try {
        final store = FileCrashReportStore(() async => dir);
        await store.append(makeReport('good'));
        final file = File('${dir.path}/${FileCrashReportStore.fileName}');
        await file.writeAsString(
          '${await file.readAsString()}not json\n{"timestamp": 42}\n',
        );
        final reports = await store.readAll();
        expect(reports.map((r) => r.message), equals(['good']));
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('is bounded like the in-memory store', () async {
      final dir = await tempDir();
      try {
        final store = FileCrashReportStore(() async => dir);
        for (var i = 0; i < maxCrashReports + 3; i++) {
          await store.append(makeReport('error $i'));
        }
        final reports = await store.readAll();
        expect(reports, hasLength(maxCrashReports));
        expect(reports.first.message, equals('error 3'));
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('clear deletes the journal; shareableFile tracks existence', () async {
      final dir = await tempDir();
      try {
        final store = FileCrashReportStore(() async => dir);
        expect(await store.shareableFile(), isNull);
        await store.append(makeReport('x'));
        expect(await store.shareableFile(), isNotNull);
        await store.clear();
        expect(await store.readAll(), isEmpty);
        expect(await store.shareableFile(), isNull);
      } finally {
        await dir.delete(recursive: true);
      }
    });
  });

  group('CrashReport.fromJson', () {
    test('returns null for malformed entries', () {
      expect(CrashReport.fromJson({}), isNull);
      expect(
        CrashReport.fromJson({
          'timestamp': 'not-a-date',
          'errorType': 'StateError',
          'message': 'x',
        }),
        isNull,
      );
      expect(
        CrashReport.fromJson({
          'timestamp': '2026-10-04T12:00:00.000Z',
          'errorType': 'StateError',
          'message': 'x',
        }),
        isNotNull,
      );
    });
  });

  group('defaultCrashErrorHandlerInstaller', () {
    test(
      'funnels framework and async errors without touching the store',
      () async {
        // Runs on the real globals but neutralizes and restores them.
        final previousFlutter = FlutterError.onError;
        final previousPlatform = PlatformDispatcher.instance.onError;
        FlutterError.onError = null;
        PlatformDispatcher.instance.onError = null;
        try {
          final seen = <Object>[];
          defaultCrashErrorHandlerInstaller(
            onError: (error, stack) => seen.add(error),
          );
          FlutterError.reportError(
            FlutterErrorDetails(exception: StateError('ui boom')),
          );
          PlatformDispatcher.instance.onError!(
            StateError('async boom'),
            StackTrace.empty,
          );
          expect(seen, hasLength(2));
          expect(seen.every((e) => e is StateError), isTrue);
        } finally {
          FlutterError.onError = previousFlutter;
          PlatformDispatcher.instance.onError = previousPlatform;
        }
      },
    );
  });
}
