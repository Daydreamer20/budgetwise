import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/ai/data/remote_chat_settings.dart';
import 'package:budgetwise/features/ai/domain/remote_chat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  group('RemoteChatSettings', () {
    late AppDatabase db;
    late RemoteChatSettings settings;

    setUp(() {
      db = openTestDatabase();
      settings = RemoteChatSettings(db.settingsDao);
    });

    tearDown(() => db.close());

    test('enabled defaults to false', () async {
      expect(await settings.isRemoteChatEnabled(), isFalse);
    });

    test('enabled round-trips', () async {
      await settings.setRemoteChatEnabled(enabled: true);
      expect(await settings.isRemoteChatEnabled(), isTrue);
      await settings.setRemoteChatEnabled(enabled: false);
      expect(await settings.isRemoteChatEnabled(), isFalse);
    });

    test('corrupt enabled value reads as false', () async {
      await db.settingsDao.setValue(
        RemoteChatSettingKeys.remoteChatEnabled,
        'not-a-bool',
      );
      expect(await settings.isRemoteChatEnabled(), isFalse);
    });

    test('watch emits the default then updates', () async {
      // Drift's watch stream does not guarantee the initial emission
      // lands before a subsequent write — give it a beat first, then
      // assert the transition (the codebase's settings-stream pattern).
      final values = <bool>[];
      final sub = settings.watchRemoteChatEnabled().listen(values.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await settings.setRemoteChatEnabled(enabled: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(values, contains(false));
      expect(values.last, isTrue);
    });

    test('endpoint defaults to null', () async {
      expect(await settings.getEndpoint(), isNull);
    });

    test('endpoint round-trips', () async {
      await settings.setEndpoint('https://example.com/chat');
      expect(
        await settings.getEndpoint(),
        Uri.parse('https://example.com/chat'),
      );
    });

    test('setEndpoint rejects non-HTTPS', () async {
      for (final bad in [
        'http://example.com/chat',
        'example.com/chat',
        'not a url',
        '',
      ]) {
        expect(
          () => settings.setEndpoint(bad),
          throwsArgumentError,
          reason: bad,
        );
      }
      expect(await settings.getEndpoint(), isNull);
    });

    test('corrupt endpoint value reads as null', () async {
      await db.settingsDao.setValue(
        RemoteChatSettingKeys.remoteChatEndpoint,
        'http://evil.example.com',
      );
      expect(await settings.getEndpoint(), isNull);
    });

    test('clearEndpoint removes the endpoint', () async {
      await settings.setEndpoint('https://example.com/chat');
      await settings.clearEndpoint();
      expect(await settings.getEndpoint(), isNull);
    });
  });

  group('RemoteChatKeyStore', () {
    test('in-memory round-trip and clear', () async {
      final store = InMemoryRemoteChatKeyStore();
      expect(await store.readApiKey(), isNull);
      await store.writeApiKey('sk-test');
      expect(await store.readApiKey(), 'sk-test');
      await store.writeApiKey('sk-test-2');
      expect(await store.readApiKey(), 'sk-test-2');
      await store.clearApiKey();
      expect(await store.readApiKey(), isNull);
    });

    test('secure store uses the documented key', () {
      expect(remoteChatApiKeyStoreKey, 'budgetwise.ai.remoteChatApiKey.v1');
    });
  });

  group('remoteChatConfigProvider', () {
    late AppDatabase db;
    late InMemoryRemoteChatKeyStore keyStore;
    late ProviderContainer container;
    late ProviderSubscription<AsyncValue<RemoteChatConfig?>> configSub;

    setUp(() {
      db = openTestDatabase();
      keyStore = InMemoryRemoteChatKeyStore();
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          remoteChatKeyStoreProvider.overrideWithValue(keyStore),
        ],
      );
      // A raw container drops unlistened providers mid-flight ("disposed
      // during loading"); holding a subscription keeps the composition
      // — and its stream dependencies — alive for the whole test.
      configSub = container.listen(remoteChatConfigProvider, (_, _) {});
    });

    tearDown(() async {
      configSub.close();
      container.dispose();
      await db.close();
    });

    /// Writes the full configuration and re-derives the provider.
    Future<void> configure() async {
      final settings = RemoteChatSettings(db.settingsDao);
      await settings.setRemoteChatEnabled(enabled: true);
      await settings.setEndpoint('https://example.com/chat');
      await keyStore.writeApiKey('sk-test');
      container.invalidate(remoteChatConfigProvider);
    }

    /// Waits for the underlying settings streams to emit, then for the
    /// config composition to settle, and returns its value.
    ///
    /// Polls on provider state (never fixed sleeps) so this stays
    /// deterministic on a loaded VM.
    Future<RemoteChatConfig?> readConfig() async {
      for (var i = 0; i < 600; i++) {
        final enabled = container.read(remoteChatEnabledProvider);
        final endpoint = container.read(remoteChatEndpointProvider);
        if (enabled.hasValue && endpoint.hasValue) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      for (var i = 0; i < 600; i++) {
        final config = container.read(remoteChatConfigProvider);
        if (!config.isLoading) return config.value;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      throw StateError('config provider did not settle');
    }

    test('null when disabled', () async {
      expect(await readConfig(), isNull);
    });

    test('null when enabled but no endpoint or key', () async {
      await RemoteChatSettings(db.settingsDao)
          .setRemoteChatEnabled(enabled: true);
      container.invalidate(remoteChatConfigProvider);
      expect(await readConfig(), isNull);
    });

    test('null when endpoint and flag set but no key', () async {
      final settings = RemoteChatSettings(db.settingsDao);
      await settings.setRemoteChatEnabled(enabled: true);
      await settings.setEndpoint('https://example.com/chat');
      container.invalidate(remoteChatConfigProvider);
      expect(await readConfig(), isNull);
    });

    test('config when fully configured', () async {
      await configure();
      final config = await readConfig();
      expect(config, isNotNull);
      expect(config!.endpoint, Uri.parse('https://example.com/chat'));
      expect(config.apiKey, 'sk-test');
    });

    test('null again after disable', () async {
      await configure();
      expect(await readConfig(), isNotNull);
      await RemoteChatSettings(db.settingsDao)
          .setRemoteChatEnabled(enabled: false);
      container.invalidate(remoteChatConfigProvider);
      expect(await readConfig(), isNull);
    });
  });
}
