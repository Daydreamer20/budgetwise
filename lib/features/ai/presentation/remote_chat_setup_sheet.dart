import 'dart:async';

import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/ai/data/remote_chat_client.dart';
import 'package:budgetwise/features/ai/data/remote_chat_settings.dart';
import 'package:budgetwise/features/ai/domain/remote_chat.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Explicit opt-in sheet for the remote chat (PLAN.md Phase 8, Task 5).
///
/// The privacy warning is always visible; the save button stays disabled
/// until the user checks the opt-in box, enters a valid HTTPS endpoint,
/// and provides an API key (or one is already stored — the stored key
/// is never displayed). A test-connection button probes the endpoint
/// with the documented contract before anything is enabled.
class RemoteChatSetupSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<RemoteChatSetupSheet> createState() =>
      _RemoteChatSetupSheetState();
}

class _RemoteChatSetupSheetState extends ConsumerState<RemoteChatSetupSheet> {
  final TextEditingController _endpointController = TextEditingController();
  final TextEditingController _apiKeyController = TextEditingController();
  bool _optIn = false;
  bool _hasStoredKey = false;
  bool _currentlyEnabled = false;
  bool _initialized = false;
  bool _saving = false;
  bool _testing = false;
  String? _testResult;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    _initialized = true;
    final settings = ref.read(remoteChatSettingsProvider);
    final enabled = await settings.isRemoteChatEnabled();
    final endpoint = await settings.getEndpoint();
    final storedKey = await ref.read(remoteChatKeyStoreProvider).readApiKey();
    if (!mounted) return;
    setState(() {
      _optIn = enabled;
      _currentlyEnabled = enabled;
      _endpointController.text = endpoint?.toString() ?? '';
      _hasStoredKey = storedKey != null && storedKey.isNotEmpty;
    });
  }

  bool get _endpointValid =>
      parseChatEndpoint(_endpointController.text) != null;

  bool get _keyAvailable =>
      _apiKeyController.text.trim().isNotEmpty || _hasStoredKey;

  bool get _canSave => !_saving && _optIn && _endpointValid && _keyAvailable;

  Future<String> _effectiveApiKey() async {
    final typed = _apiKeyController.text.trim();
    if (typed.isNotEmpty) return typed;
    return (await ref.read(remoteChatKeyStoreProvider).readApiKey()) ?? '';
  }

  Future<void> _testConnection() async {
    final l10n = AppLocalizations.of(context)!;
    final endpoint = parseChatEndpoint(_endpointController.text);
    final apiKey = await _effectiveApiKey();
    if (endpoint == null || apiKey.isEmpty) return;
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      await ref
          .read(remoteChatClientProvider)
          .sendMessage(
            endpoint: endpoint,
            apiKey: apiKey,
            history: const [ChatMessage(role: ChatRole.user, text: 'ping')],
          );
      if (!mounted) return;
      setState(() => _testResult = l10n.chatSetupTestOk);
    } on RemoteChatException catch (e) {
      if (!mounted) return;
      setState(() => _testResult = _testFailureMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    try {
      final settings = ref.read(remoteChatSettingsProvider);
      await settings.setEndpoint(_endpointController.text);
      final typedKey = _apiKeyController.text.trim();
      if (typedKey.isNotEmpty) {
        await ref.read(remoteChatKeyStoreProvider).writeApiKey(typedKey);
      }
      await settings.setRemoteChatEnabled(enabled: true);
      ref.invalidate(remoteChatConfigProvider);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _disable() async {
    setState(() => _saving = true);
    try {
      final settings = ref.read(remoteChatSettingsProvider);
      await settings.setRemoteChatEnabled(enabled: false);
      await settings.clearEndpoint();
      await ref.read(remoteChatKeyStoreProvider).clearApiKey();
      ref.invalidate(remoteChatConfigProvider);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _initialized
            ? _buildForm(context, l10n, theme)
            : const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final endpointText = _endpointController.text;
    final endpointError = endpointText.trim().isEmpty || _endpointValid
        ? null
        : l10n.chatSetupEndpointError;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.chatSetupTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_outlined,
                  color: theme.colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.chatSetupWarning,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            key: const Key('chatOptInCheckbox'),
            value: _optIn,
            onChanged: (value) => setState(() => _optIn = value ?? false),
            title: Text(l10n.chatSetupOptInLabel),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
          TextField(
            key: const Key('chatEndpointField'),
            controller: _endpointController,
            decoration: InputDecoration(
              labelText: l10n.chatSetupEndpointLabel,
              hintText: l10n.chatSetupEndpointHint,
              errorText: endpointError,
              border: const OutlineInputBorder(),
            ),
            keyboardType: TextInputType.url,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('chatApiKeyField'),
            controller: _apiKeyController,
            decoration: InputDecoration(
              labelText: l10n.chatSetupApiKeyLabel,
              hintText: _hasStoredKey ? '••••••••' : l10n.chatSetupApiKeyHint,
              border: const OutlineInputBorder(),
            ),
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('chatTestButton'),
            icon: _testing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.plumbing_outlined),
            label: Text(l10n.chatSetupTest),
            onPressed: _testing || !_endpointValid || !_keyAvailable
                ? null
                : _testConnection,
          ),
          if (_testResult != null) ...[
            const SizedBox(height: 8),
            Text(
              _testResult!,
              key: const Key('chatTestResult'),
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('chatSaveButton'),
            onPressed: _canSave ? _save : null,
            child: Text(l10n.chatSetupSave),
          ),
          if (_currentlyEnabled) ...[
            const SizedBox(height: 8),
            TextButton(
              key: const Key('chatDisableButton'),
              onPressed: _saving ? null : _disable,
              child: Text(l10n.chatSetupDisable),
            ),
          ],
        ],
      ),
    );
  }
}

/// Localized, user-meaningful message for a failed test connection.
///
/// Maps each [RemoteChatFailure] to its own string; the raw failure name
/// and status codes never reach the UI unlocalized.
String _testFailureMessage(AppLocalizations l10n, RemoteChatException e) {
  return switch (e.failure) {
    RemoteChatFailure.networkError => l10n.chatSetupTestFailedNetwork,
    RemoteChatFailure.serverError => l10n.chatSetupTestFailedServer(
      e.statusCode ?? 0,
    ),
    RemoteChatFailure.invalidResponse => l10n.chatSetupTestFailedInvalid,
  };
}
