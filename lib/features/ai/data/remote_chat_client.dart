import 'dart:async';
import 'dart:io';

import 'package:budgetwise/features/ai/domain/remote_chat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The transport seam for the optional remote LLM chat.
///
/// Exactly one HTTPS call per message, to the user's own configured
/// endpoint — no SDK, no telemetry, no other network surface. Returns
/// the assistant's reply text; throws [RemoteChatException] on failure.
/// The API key is passed through and never logged or stored here.
abstract class RemoteChatClient {
  /// Sends [history] (newest last) to [endpoint] with [apiKey] and
  /// returns the assistant's reply.
  Future<String> sendMessage({
    required Uri endpoint,
    required String apiKey,
    required List<ChatMessage> history,
  });
}

/// [RemoteChatClient] over `dart:io`'s [HttpClient] — the only network
/// code the remote chat needs, so no provider SDK dependency.
///
/// Per [RemoteChatContract]: POST JSON, `Authorization: Bearer <key>`,
/// 30s timeout. Socket/timeout failures map to
/// [RemoteChatFailure.networkError]; status/body mapping is the pure
/// [parseChatResponse].
class HttpRemoteChatClient implements RemoteChatClient {
  /// Creates the client; a custom [HttpClient] may be injected.
  new({this._httpClient});

  final HttpClient? _httpClient;

  /// How long one chat call may take before it fails.
  static const Duration timeout = Duration(seconds: 30);

  @override
  Future<String> sendMessage({
    required Uri endpoint,
    required String apiKey,
    required List<ChatMessage> history,
  }) async {
    final client = _httpClient ?? HttpClient();
    try {
      final request = await client.postUrl(endpoint).timeout(timeout);
      request.headers.contentType = ContentType.json;
      request.headers.set(
        RemoteChatContract.authorizationHeader,
        'Bearer $apiKey',
      );
      request.write(buildChatRequestBody(history));
      final response = await request.close().timeout(timeout);
      final body = await response
          .transform(const SystemEncoding().decoder)
          .join()
          .timeout(timeout);
      return parseChatResponse(response.statusCode, body);
    } on RemoteChatException {
      rethrow;
    } on TimeoutException {
      throw const RemoteChatException(RemoteChatFailure.networkError);
    } on SocketException {
      throw const RemoteChatException(RemoteChatFailure.networkError);
    } on HttpException {
      throw const RemoteChatException(RemoteChatFailure.networkError);
    } finally {
      if (_httpClient == null) {
        client.close(force: true);
      }
    }
  }
}

/// In-memory [RemoteChatClient] for tests.
///
/// Records every call in [calls] and answers from the reply function,
/// or throws [failureToThrow] when set. Widget tests assert [calls]
/// stays empty while remote chat is disabled.
class FakeRemoteChatClient implements RemoteChatClient {
  /// Creates the fake; the reply function defaults to echoing the
  /// last message.
  new({this._replyFor});

  final String Function(List<ChatMessage> history)? _replyFor;

  /// Every call made, in order.
  final List<RemoteChatCall> calls = [];

  /// When set, every call throws this instead of replying.
  RemoteChatException? failureToThrow;

  /// When set, awaited before answering — lets tests observe the
  /// in-flight ("thinking") state deterministically.
  Future<void> Function()? replyGate;

  @override
  Future<String> sendMessage({
    required Uri endpoint,
    required String apiKey,
    required List<ChatMessage> history,
  }) async {
    calls.add(
      RemoteChatCall(endpoint: endpoint, apiKey: apiKey, history: history),
    );
    final failure = failureToThrow;
    if (failure != null) throw failure;
    final gate = replyGate;
    if (gate != null) await gate();
    final replyFor = _replyFor;
    if (replyFor != null) return replyFor(history);
    final last = history.isEmpty ? '' : history.last.text;
    return 'echo: $last';
  }
}

/// One recorded [FakeRemoteChatClient] call.
class RemoteChatCall {
  /// Creates the record.
  const new({
    required this.endpoint,
    required this.apiKey,
    required this.history,
  });

  /// The endpoint the call targeted.
  final Uri endpoint;

  /// The API key it carried (assert redaction with care in tests —
  /// never print this).
  final String apiKey;

  /// The history it sent.
  final List<ChatMessage> history;
}

/// The app's [RemoteChatClient].
///
/// Override with [FakeRemoteChatClient] in tests.
final Provider<RemoteChatClient> remoteChatClientProvider =
    Provider<RemoteChatClient>((ref) => HttpRemoteChatClient());
