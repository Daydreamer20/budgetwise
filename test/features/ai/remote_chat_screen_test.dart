import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/ai/data/remote_chat_client.dart';
import 'package:budgetwise/features/ai/data/remote_chat_settings.dart';
import 'package:budgetwise/features/ai/domain/remote_chat.dart';
import 'package:budgetwise/features/ai/presentation/remote_chat_screen.dart';
import 'package:budgetwise/features/settings/presentation/settings_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/test_database.dart';

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(RemoteChatScreen)))!;

Future<AppDatabase> _pumpChat(
  WidgetTester tester, {
  List<Override> extraOverrides = const [],
}) async {
  final db = openTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        // The real secure-storage plugin has no VM implementation;
        // every chat test uses the in-memory key store.
        remoteChatKeyStoreProvider.overrideWithValue(
          InMemoryRemoteChatKeyStore(),
        ),
        ...extraOverrides,
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RemoteChatScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

Future<void> _configureRemote(
  AppDatabase db,
  InMemoryRemoteChatKeyStore keyStore,
) async {
  final settings = RemoteChatSettings(db.settingsDao);
  await settings.setRemoteChatEnabled(enabled: true);
  await settings.setEndpoint('https://example.com/chat');
  await keyStore.writeApiKey('sk-test');
}

Future<void> _send(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('chatInput')), text);
  await tester.pump();
  await tester.tap(find.byKey(const Key('chatSendButton')));
  await tester.pump();
}

void main() {
  group('chat screen — local mode', () {
    testWidgets('shows the local banner and answers from the FAQ', (
      tester,
    ) async {
      final fake = FakeRemoteChatClient();
      final db = await _pumpChat(
        tester,
        extraOverrides: [remoteChatClientProvider.overrideWithValue(fake)],
      );
      try {
        final l10n = _l10n(tester);
        expect(find.text(l10n.chatLocalBanner), findsOneWidget);
        expect(find.text(l10n.chatRemoteBanner), findsNothing);

        await _send(tester, 'How do budgets work?');
        await tester.pumpAndSettle();

        // Both bubbles render; the assistant's is the localized FAQ text.
        expect(find.byKey(const Key('chatMessage-0')), findsOneWidget);
        expect(find.byKey(const Key('chatMessage-1')), findsOneWidget);
        expect(find.text(l10n.chatFaqBudgets), findsOneWidget);
        // No network call was made while remote chat is disabled.
        expect(fake.calls, isEmpty);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('unknown question gets the fallback answer', (tester) async {
      final fake = FakeRemoteChatClient();
      final db = await _pumpChat(
        tester,
        extraOverrides: [remoteChatClientProvider.overrideWithValue(fake)],
      );
      try {
        final l10n = _l10n(tester);
        await _send(tester, 'what is the airspeed velocity?');
        await tester.pumpAndSettle();
        expect(find.text(l10n.chatFaqUnknown), findsOneWidget);
        expect(fake.calls, isEmpty);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('empty input does not send', (tester) async {
      final db = await _pumpChat(tester);
      try {
        await tester.tap(find.byKey(const Key('chatSendButton')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('chatMessage-0')), findsNothing);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });

  group('chat screen — remote mode', () {
    testWidgets('shows the remote banner and relays the reply', (tester) async {
      final fake = FakeRemoteChatClient(replyFor: (_) => 'remote says hi');
      final keyStore = InMemoryRemoteChatKeyStore();
      final db = openTestDatabase();
      await _configureRemote(db, keyStore);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            remoteChatKeyStoreProvider.overrideWithValue(keyStore),
            remoteChatClientProvider.overrideWithValue(fake),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RemoteChatScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        final l10n = _l10n(tester);
        expect(find.text(l10n.chatRemoteBanner), findsOneWidget);
        expect(find.text(l10n.chatLocalBanner), findsNothing);

        await _send(tester, 'hello remote');
        await tester.pumpAndSettle();

        expect(find.text('hello remote'), findsOneWidget);
        expect(find.text('remote says hi'), findsOneWidget);
        expect(fake.calls, hasLength(1));
        final call = fake.calls.single;
        expect(call.endpoint, Uri.parse('https://example.com/chat'));
        expect(call.apiKey, 'sk-test');
        expect(call.history.last.text, 'hello remote');
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('shows the thinking indicator while waiting', (tester) async {
      final gate = Completer<void>();
      final fake = FakeRemoteChatClient()..replyGate = () => gate.future;
      final keyStore = InMemoryRemoteChatKeyStore();
      final db = openTestDatabase();
      await _configureRemote(db, keyStore);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            remoteChatKeyStoreProvider.overrideWithValue(keyStore),
            remoteChatClientProvider.overrideWithValue(fake),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RemoteChatScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        await _send(tester, 'hello?');
        expect(find.byKey(const Key('chatThinking')), findsOneWidget);
        gate.complete();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('chatThinking')), findsNothing);
        expect(find.text('echo: hello?'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('remote failure shows the error message', (tester) async {
      final fake = FakeRemoteChatClient()
        ..failureToThrow = const RemoteChatException(
          RemoteChatFailure.networkError,
        );
      final keyStore = InMemoryRemoteChatKeyStore();
      final db = openTestDatabase();
      await _configureRemote(db, keyStore);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            remoteChatKeyStoreProvider.overrideWithValue(keyStore),
            remoteChatClientProvider.overrideWithValue(fake),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RemoteChatScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        final l10n = _l10n(tester);
        await _send(tester, 'hello?');
        await tester.pumpAndSettle();
        expect(find.text(l10n.chatRemoteError), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });

  group('remote chat opt-in sheet', () {
    Future<AppDatabase> pumpSettings(WidgetTester tester) async {
      final db = openTestDatabase();
      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            remoteChatKeyStoreProvider.overrideWithValue(
              InMemoryRemoteChatKeyStore(),
            ),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return db;
    }

    Future<void> openSheet(WidgetTester tester) async {
      final row = find.byKey(const Key('settingsRemoteChatRow'));
      await tester.scrollUntilVisible(row, 200);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    testWidgets('shows the privacy warning and gates save on opt-in', (
      tester,
    ) async {
      final db = await pumpSettings(tester);
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        )!;
        await openSheet(tester);

        expect(find.text(l10n.chatSetupWarning), findsOneWidget);
        expect(find.text(l10n.chatSetupOptInLabel), findsOneWidget);

        // Save is disabled until opt-in + valid endpoint + key.
        final save = find.byKey(const Key('chatSaveButton'));
        expect(tester.widget<FilledButton>(save).onPressed, isNull);

        await tester.enterText(
          find.byKey(const Key('chatEndpointField')),
          'https://example.com/chat',
        );
        await tester.enterText(
          find.byKey(const Key('chatApiKeyField')),
          'sk-test',
        );
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(save).onPressed, isNull);

        await tester.tap(find.byKey(const Key('chatOptInCheckbox')));
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('non-HTTPS endpoint is rejected', (tester) async {
      final db = await pumpSettings(tester);
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        )!;
        await openSheet(tester);

        await tester.enterText(
          find.byKey(const Key('chatEndpointField')),
          'http://example.com/chat',
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.chatSetupEndpointError), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('chatApiKeyField')),
          'sk-test',
        );
        await tester.tap(find.byKey(const Key('chatOptInCheckbox')));
        await tester.pumpAndSettle();
        final save = find.byKey(const Key('chatSaveButton'));
        expect(tester.widget<FilledButton>(save).onPressed, isNull);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('saving enables remote chat and reveals the chat row', (
      tester,
    ) async {
      final db = await pumpSettings(tester);
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        )!;
        // The chat entry point is hidden until configured.
        expect(find.byKey(const Key('settingsOpenChatRow')), findsNothing);

        await openSheet(tester);
        await tester.enterText(
          find.byKey(const Key('chatEndpointField')),
          'https://example.com/chat',
        );
        await tester.enterText(
          find.byKey(const Key('chatApiKeyField')),
          'sk-test',
        );
        await tester.tap(find.byKey(const Key('chatOptInCheckbox')));
        await tester.pumpAndSettle();
        final save = find.byKey(const Key('chatSaveButton'));
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();

        expect(find.text(l10n.settingsRemoteChatOnSubtitle), findsOneWidget);
        expect(find.byKey(const Key('settingsOpenChatRow')), findsOneWidget);

        final settings = RemoteChatSettings(db.settingsDao);
        expect(await settings.isRemoteChatEnabled(), isTrue);
        expect(
          await settings.getEndpoint(),
          Uri.parse('https://example.com/chat'),
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('test connection reports success and failure', (tester) async {
      final fake = FakeRemoteChatClient(replyFor: (_) => 'pong');
      final db = openTestDatabase();
      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            remoteChatKeyStoreProvider.overrideWithValue(
              InMemoryRemoteChatKeyStore(),
            ),
            remoteChatClientProvider.overrideWithValue(fake),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        )!;
        await openSheet(tester);
        await tester.enterText(
          find.byKey(const Key('chatEndpointField')),
          'https://example.com/chat',
        );
        await tester.enterText(
          find.byKey(const Key('chatApiKeyField')),
          'sk-test',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('chatTestButton')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.chatSetupTestOk), findsOneWidget);
        expect(fake.calls, hasLength(1));

        fake.failureToThrow = const RemoteChatException(
          RemoteChatFailure.serverError,
          statusCode: 500,
        );
        await tester.tap(find.byKey(const Key('chatTestButton')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.chatSetupTestFailedServer(500)), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets(
      'test connection maps each failure kind to a localized message',
      (tester) async {
        final fake = FakeRemoteChatClient(replyFor: (_) => 'pong');
        final db = openTestDatabase();
        final router = GoRouter(
          initialLocation: '/settings',
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              remoteChatKeyStoreProvider.overrideWithValue(
                InMemoryRemoteChatKeyStore(),
              ),
              remoteChatClientProvider.overrideWithValue(fake),
            ],
            child: MaterialApp.router(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        try {
          final l10n = AppLocalizations.of(
            tester.element(find.byType(SettingsScreen)),
          )!;
          await openSheet(tester);
          await tester.enterText(
            find.byKey(const Key('chatEndpointField')),
            'https://example.com/chat',
          );
          await tester.enterText(
            find.byKey(const Key('chatApiKeyField')),
            'sk-test',
          );
          await tester.pumpAndSettle();

          // Error UX audit: every failure kind gets a user-meaningful
          // message; the raw enum name never reaches the UI.
          final cases = <RemoteChatException, String>{
            const RemoteChatException(RemoteChatFailure.networkError):
                l10n.chatSetupTestFailedNetwork,
            const RemoteChatException(
              RemoteChatFailure.serverError,
              statusCode: 503,
            ): l10n.chatSetupTestFailedServer(
              503,
            ),
            const RemoteChatException(RemoteChatFailure.invalidResponse):
                l10n.chatSetupTestFailedInvalid,
          };
          for (final entry in cases.entries) {
            fake.failureToThrow = entry.key;
            await tester.tap(find.byKey(const Key('chatTestButton')));
            await tester.pumpAndSettle();
            expect(find.text(entry.value), findsOneWidget);
            expect(
              find.textContaining(entry.key.failure.name),
              findsNothing,
              reason: 'raw failure name must not leak: ${entry.key.failure}',
            );
          }
        } finally {
          await _closeDatabase(tester, db);
        }
      },
    );

    testWidgets('disable clears the configuration', (tester) async {
      final keyStore = InMemoryRemoteChatKeyStore();
      final db = openTestDatabase();
      await _configureRemote(db, keyStore);
      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            remoteChatKeyStoreProvider.overrideWithValue(keyStore),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      try {
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        )!;
        final setupRow = find.byKey(const Key('settingsRemoteChatRow'));
        await tester.scrollUntilVisible(setupRow, 200);
        await tester.pumpAndSettle();
        expect(find.text(l10n.settingsRemoteChatOnSubtitle), findsOneWidget);

        await openSheet(tester);
        final disable = find.byKey(const Key('chatDisableButton'));
        await tester.ensureVisible(disable);
        await tester.pumpAndSettle();
        await tester.tap(disable);
        await tester.pumpAndSettle();

        expect(find.text(l10n.settingsRemoteChatOffSubtitle), findsOneWidget);
        expect(find.byKey(const Key('settingsOpenChatRow')), findsNothing);
        final settings = RemoteChatSettings(db.settingsDao);
        expect(await settings.isRemoteChatEnabled(), isFalse);
        expect(await settings.getEndpoint(), isNull);
        expect(await keyStore.readApiKey(), isNull);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
