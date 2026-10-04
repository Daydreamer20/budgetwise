import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:budgetwise/features/notifications/data/notification_providers.dart';
import 'package:budgetwise/features/notifications/data/notification_settings.dart';
import 'package:budgetwise/features/notifications/presentation/notifications_settings_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';
import 'fake_notifications_service.dart';

/// Pumps [NotificationsSettingsScreen] on an in-memory database with the
/// notifications plugin replaced by [fake].
Future<void> _pumpScreen(
  WidgetTester tester,
  AppDatabase db,
  FakeNotificationsService fake,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        notificationsServiceProvider.overrideWithValue(fake),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NotificationsSettingsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

String _l10n(WidgetTester tester, String Function(AppLocalizations) pick) {
  final context = tester.element(find.byType(NotificationsSettingsScreen));
  return pick(AppLocalizations.of(context)!);
}

void main() {
  group('NotificationsSettingsScreen', () {
    testWidgets('master switch starts on (the Settings default)', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await _pumpScreen(tester, db, FakeNotificationsService());
        final tile = tester.widget<SwitchListTile>(
          find.byKey(const Key('notifMasterSwitch')),
        );
        // The Settings-table default is enabled.
        expect(tile.value, isTrue);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('disabling the master switch persists the setting', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await _pumpScreen(tester, db, FakeNotificationsService());
        await tester.tap(find.byKey(const Key('notifMasterSwitch')));
        await tester.pumpAndSettle();
        expect(
          await db.settingsDao.getValue(NotificationSettingKeys.enabled),
          equals('false'),
        );
        final tile = tester.widget<SwitchListTile>(
          find.byKey(const Key('notifMasterSwitch')),
        );
        expect(tile.value, isFalse);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('enabling with granted permission creates the channels', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        final fake = FakeNotificationsService()..permissionGrantResult = true;
        await _pumpScreen(tester, db, fake);
        // Start from disabled so the enable path runs the permission flow.
        await tester.tap(find.byKey(const Key('notifMasterSwitch')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('notifMasterSwitch')));
        await tester.pumpAndSettle();
        expect(fake.lastChannelTexts, isNotNull);
        expect(
          fake.lastChannelTexts!.billRemindersName,
          _l10n(tester, (l) => l.notifChannelBillReminders),
        );
        final tile = tester.widget<SwitchListTile>(
          find.byKey(const Key('notifMasterSwitch')),
        );
        expect(tile.value, isTrue);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('denied permission shows a SnackBar and stays disabled', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        final fake = FakeNotificationsService()..permissionGrantResult = false;
        await _pumpScreen(tester, db, fake);
        await tester.tap(find.byKey(const Key('notifMasterSwitch')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('notifMasterSwitch')));
        await tester.pump();
        expect(
          find.text(_l10n(tester, (l) => l.notifPermissionDenied)),
          findsOneWidget,
        );
        expect(
          find.text(_l10n(tester, (l) => l.notifOpenSettings)),
          findsOneWidget,
        );
        final tile = tester.widget<SwitchListTile>(
          find.byKey(const Key('notifMasterSwitch')),
        );
        expect(tile.value, isFalse);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('per-type toggle persists through the settings service', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await _pumpScreen(tester, db, FakeNotificationsService());
        final key = Key(
          'notifTypeSwitch-${NotificationChannelId.billReminders.name}',
        );
        await tester.tap(find.byKey(key));
        await tester.pumpAndSettle();
        final container = ProviderScope.containerOf(
          tester.element(find.byType(NotificationsSettingsScreen)),
        );
        final settings = container.read(notificationSettingsProvider);
        expect(
          await settings.isTypeEnabled(NotificationChannelId.billReminders),
          isFalse,
        );
        final tile = tester.widget<SwitchListTile>(find.byKey(key));
        expect(tile.value, isFalse);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('quiet-hours switch enables the time rows', (tester) async {
      final db = openTestDatabase();
      // Tall viewport so the whole settings list lays out without scrolling.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      try {
        await _pumpScreen(tester, db, FakeNotificationsService());
        await tester.tap(find.byKey(const Key('notifQuietHoursSwitch')));
        await tester.pumpAndSettle();
        final container = ProviderScope.containerOf(
          tester.element(find.byType(NotificationsSettingsScreen)),
        );
        final settings = container.read(notificationSettingsProvider);
        expect(await settings.isQuietHoursEnabled(), isTrue);
        final startTile = tester.widget<ListTile>(
          find.byKey(const Key('notifQuietHoursStart')),
        );
        expect(startTile.onTap, isNotNull);
        final endTile = tester.widget<ListTile>(
          find.byKey(const Key('notifQuietHoursEnd')),
        );
        expect(endTile.onTap, isNotNull);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
