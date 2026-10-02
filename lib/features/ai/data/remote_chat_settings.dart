import 'dart:convert';

import 'package:budgetwise/core/database/daos/settings_dao.dart';
import 'package:budgetwise/features/ai/domain/remote_chat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Settings-table keys owned by the remote chat (PLAN.md Phase 8,
/// Task 5). The API key is NOT stored here — see [RemoteChatKeyStore].
class RemoteChatSettingKeys {
  new _();

  /// Whether remote chat is enabled (JSON bool, default false).
  ///
  /// Explicit opt-in only: the settings UI walks the user through a
  /// privacy warning before this can be turned on.
  static const String remoteChatEnabled = 'ai.remoteChatEnabled';

  /// The user-supplied HTTPS endpoint URL (plain string, absent when
  /// unset). Validated with [parseChatEndpoint] on read.
  static const String remoteChatEndpoint = 'ai.remoteChatEndpoint';
}

/// Secure-storage key for the remote chat API key.
const String remoteChatApiKeyStoreKey = 'budgetwise.ai.remoteChatApiKey.v1';

/// Typed access to the remote-chat settings.
///
/// Stored in the key-value [SettingsDao] like the other `ai.*` flags;
/// no schema change is needed. Reads validate and fall back to safe
/// defaults (disabled, no endpoint).
class RemoteChatSettings {
  /// Creates the service on the given DAO.
  new(this._dao);

  final SettingsDao _dao;

  /// Whether remote chat is enabled (default false when unset/invalid).
  Future<bool> isRemoteChatEnabled() async {
    final raw = await _dao.getValue(RemoteChatSettingKeys.remoteChatEnabled);
    return _decodeBool(raw) ?? false;
  }

  /// Watches [isRemoteChatEnabled]; emits false while the row is missing.
  Stream<bool> watchRemoteChatEnabled() {
    return _dao
        .watchValue(RemoteChatSettingKeys.remoteChatEnabled)
        .map((raw) => _decodeBool(raw) ?? false);
  }

  /// Persists the remote-chat flag.
  Future<void> setRemoteChatEnabled({required bool enabled}) {
    return _dao.setValue(
      RemoteChatSettingKeys.remoteChatEnabled,
      jsonEncode(enabled),
    );
  }

  /// The configured endpoint, or null when unset or invalid.
  ///
  /// Invalid values read as null (fail-closed): a hand-edited or
  /// corrupted row can never smuggle a non-HTTPS URL into the client.
  Future<Uri?> getEndpoint() async {
    final raw = await _dao.getValue(RemoteChatSettingKeys.remoteChatEndpoint);
    if (raw == null || raw.isEmpty) return null;
    return parseChatEndpoint(raw);
  }

  /// Watches [getEndpoint].
  Stream<Uri?> watchEndpoint() {
    return _dao
        .watchValue(RemoteChatSettingKeys.remoteChatEndpoint)
        .map(
          (raw) => raw == null || raw.isEmpty ? null : parseChatEndpoint(raw),
        );
  }

  /// Persists the endpoint URL.
  ///
  /// Throws [ArgumentError] when [rawUrl] is not a valid HTTPS endpoint —
  /// callers (the setup sheet) validate first and surface a localized
  /// error, so this is a second line of defense, never the only one.
  Future<void> setEndpoint(String rawUrl) {
    final uri = parseChatEndpoint(rawUrl);
    if (uri == null) {
      throw ArgumentError.value(rawUrl, 'rawUrl', 'Not a valid HTTPS URL');
    }
    return _dao.setValue(
      RemoteChatSettingKeys.remoteChatEndpoint,
      rawUrl.trim(),
    );
  }

  /// Removes the endpoint.
  Future<void> clearEndpoint() {
    return _dao.deleteValue(RemoteChatSettingKeys.remoteChatEndpoint);
  }

  bool? _decodeBool(String? raw) {
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is bool ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}

/// Persistent storage for the remote chat API key.
///
/// The key lives in `flutter_secure_storage` (Android Keystore / iOS
/// Keychain) — never in the Settings table, never in logs, never in
/// reports. Follows the same pattern as the app lock's PIN store.
abstract class RemoteChatKeyStore {
  /// Reads the stored API key, or null when none is set.
  Future<String?> readApiKey();

  /// Persists [apiKey], replacing any previous value.
  Future<void> writeApiKey(String apiKey);

  /// Removes the API key.
  Future<void> clearApiKey();
}

/// [RemoteChatKeyStore] backed by `flutter_secure_storage`.
class SecureRemoteChatKeyStore implements RemoteChatKeyStore {
  /// Creates the store on [storage] (a default instance when omitted).
  new([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readApiKey() => _storage.read(key: remoteChatApiKeyStoreKey);

  @override
  Future<void> writeApiKey(String apiKey) =>
      _storage.write(key: remoteChatApiKeyStoreKey, value: apiKey);

  @override
  Future<void> clearApiKey() => _storage.delete(key: remoteChatApiKeyStoreKey);
}

/// In-memory [RemoteChatKeyStore] for tests.
class InMemoryRemoteChatKeyStore implements RemoteChatKeyStore {
  String? _apiKey;

  @override
  Future<String?> readApiKey() async => _apiKey;

  @override
  Future<void> writeApiKey(String apiKey) async {
    _apiKey = apiKey;
  }

  @override
  Future<void> clearApiKey() async {
    _apiKey = null;
  }
}

/// The app's [RemoteChatKeyStore].
///
/// Override with [InMemoryRemoteChatKeyStore] in tests.
final Provider<RemoteChatKeyStore> remoteChatKeyStoreProvider =
    Provider<RemoteChatKeyStore>((ref) => SecureRemoteChatKeyStore());
