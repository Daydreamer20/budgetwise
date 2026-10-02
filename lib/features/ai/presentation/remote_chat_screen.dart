import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/ai/data/remote_chat_client.dart';
import 'package:budgetwise/features/ai/domain/local_faq_assistant.dart';
import 'package:budgetwise/features/ai/domain/remote_chat.dart';
import 'package:budgetwise/features/ai/presentation/remote_chat_setup_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One visible chat entry. History lives in widget state only — it is
/// never persisted to the database (PLAN.md Phase 8, Task 5).
class _ChatEntry {
  new user(this.text) : role = ChatRole.user, isError = false;

  new assistant(this.text) : role = ChatRole.assistant, isError = false;

  new error(this.text) : role = ChatRole.assistant, isError = true;

  final ChatRole role;
  final String text;
  final bool isError;
}

/// Resolves a [LocalFaqAnswers] key to localized text.
String _faqAnswerText(AppLocalizations l10n, String key) {
  switch (key) {
    case LocalFaqAnswers.addTransaction:
      return l10n.chatFaqAddTransaction;
    case LocalFaqAnswers.budgets:
      return l10n.chatFaqBudgets;
    case LocalFaqAnswers.bills:
      return l10n.chatFaqBills;
    case LocalFaqAnswers.backup:
      return l10n.chatFaqBackup;
    case LocalFaqAnswers.importExport:
      return l10n.chatFaqImport;
    case LocalFaqAnswers.privacy:
      return l10n.chatFaqPrivacy;
    case LocalFaqAnswers.lock:
      return l10n.chatFaqLock;
    case LocalFaqAnswers.reports:
      return l10n.chatFaqReports;
    default:
      return l10n.chatFaqUnknown;
  }
}

/// The chat assistant screen (PLAN.md Phase 8, Task 5).
///
/// Two modes, both visible at all times via a persistent banner:
/// - Remote mode — enabled, endpoint, and API key are all configured;
///   messages go to the user's own HTTPS endpoint.
/// - Local mode — anything else; the on-device FAQ/rules assistant
///   answers and no network call is ever made.
class RemoteChatScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<RemoteChatScreen> createState() => _RemoteChatScreenState();
}

class _RemoteChatScreenState extends ConsumerState<RemoteChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatEntry> _entries = [];
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context)!;
    final config = ref.read(remoteChatConfigProvider).value;
    final faqKey = config == null ? answerLocalFaq(text) : null;
    final faqAnswer = faqKey == null ? null : _faqAnswerText(l10n, faqKey);
    setState(() {
      _entries.add(_ChatEntry.user(text));
      _controller.clear();
      _sending = true;
    });
    _scrollToBottom();
    try {
      if (config != null) {
        final history = _entries
            .map((e) => ChatMessage(role: e.role, text: e.text))
            .toList();
        final capped = history.length > remoteChatHistoryLimit
            ? history.sublist(history.length - remoteChatHistoryLimit)
            : history;
        final reply = await ref
            .read(remoteChatClientProvider)
            .sendMessage(
              endpoint: config.endpoint,
              apiKey: config.apiKey,
              history: capped,
            );
        if (!mounted) return;
        setState(() => _entries.add(_ChatEntry.assistant(reply)));
      } else {
        // Local mode: answered synchronously from the on-device rules.
        setState(() => _entries.add(_ChatEntry.assistant(faqAnswer!)));
      }
    } on RemoteChatException {
      if (!mounted) return;
      setState(() => _entries.add(_ChatEntry.error(l10n.chatRemoteError)));
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final config = ref.watch(remoteChatConfigProvider).value;
    final isRemote = config != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.chatTitle),
        actions: [
          IconButton(
            key: const Key('chatSetupAction'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.chatSetupTitle,
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (sheetContext) => const RemoteChatSetupSheet(),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _ModeBanner(isRemote: isRemote, key: const Key('chatModeBanner')),
          Expanded(
            child: _entries.isEmpty && !_sending
                ? _EmptyState(l10n: l10n)
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: _entries.length + (_sending && isRemote ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= _entries.length) {
                        return _ThinkingBubble(l10n: l10n);
                      }
                      final entry = _entries[index];
                      return _MessageBubble(
                        key: Key('chatMessage-$index'),
                        entry: entry,
                      );
                    },
                  ),
          ),
          _InputRow(
            controller: _controller,
            sending: _sending,
            l10n: l10n,
            onSend: _send,
          ),
        ],
      ),
    );
  }
}

/// Persistent banner stating which mode the chat is in.
class _ModeBanner extends StatelessWidget {
  const new({required this.isRemote, super.key});

  final bool isRemote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final background = isRemote
        ? theme.colorScheme.errorContainer
        : theme.colorScheme.surfaceContainerHighest;
    final foreground = isRemote
        ? theme.colorScheme.onErrorContainer
        : theme.colorScheme.onSurfaceVariant;
    return Container(
      width: double.infinity,
      color: background,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(
            isRemote ? Icons.cloud_outlined : Icons.smartphone_outlined,
            size: 18,
            color: foreground,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isRemote ? l10n.chatRemoteBanner : l10n.chatLocalBanner,
              style: theme.textTheme.bodySmall?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const new({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.chatEmptyTitle,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.chatEmptyBody,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const new({required this.entry, super.key});

  final _ChatEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = entry.role == ChatRole.user;
    final background = entry.isError
        ? theme.colorScheme.errorContainer
        : isUser
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surfaceContainerHighest;
    final foreground = entry.isError
        ? theme.colorScheme.onErrorContainer
        : isUser
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.onSurfaceVariant;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          entry.text,
          style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
        ),
      ),
    );
  }
}

/// The "remote processing" indicator shown while the endpoint replies.
class _ThinkingBubble extends StatelessWidget {
  const new({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const Key('chatThinking'),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(l10n.chatThinking, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _InputRow extends StatelessWidget {
  const new({
    required this.controller,
    required this.sending,
    required this.l10n,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final AppLocalizations l10n;
  final Future<void> Function() onSend;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('chatInput'),
                controller: controller,
                decoration: InputDecoration(
                  hintText: l10n.chatInputHint,
                  border: const OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.send,
                enabled: !sending,
                onSubmitted: (_) => onSend(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('chatSendButton'),
              icon: const Icon(Icons.send_outlined),
              tooltip: l10n.chatSend,
              onPressed: sending ? null : onSend,
            ),
          ],
        ),
      ),
    );
  }
}
