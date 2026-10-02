/// Pure domain for the optional remote LLM chat (PLAN.md Phase 8, Task 5).
///
/// Everything here is transport- and storage-free: endpoint validation,
/// the documented request/response contract, and typed failure mapping.
/// The network call itself lives in the data layer behind a client
/// interface, so the HTTP surface is exactly one user-configured HTTPS
/// endpoint.
library;

import 'dart:convert';

import 'package:meta/meta.dart';

/// A chat message in a conversation.
@immutable
class ChatMessage {
  /// Creates a message with a role and text.
  const new({required this.role, required this.text});

  /// Who sent the message.
  final ChatRole role;

  /// The message text.
  final String text;

  @override
  bool operator ==(Object other) =>
      other is ChatMessage && other.role == role && other.text == text;

  @override
  int get hashCode => Object.hash(role, text);
}

/// The sender of a [ChatMessage].
enum ChatRole {
  /// The app user.
  user,

  /// The remote assistant.
  assistant,
}

/// Validates a user-supplied chat endpoint URL.
///
/// Only absolute `https://` URLs with a non-empty host are accepted —
/// `http://`, relative paths, unparseable input, and URLs carrying
/// embedded credentials (`user:pass@host`) are rejected. Returns null
/// for anything invalid.
Uri? parseChatEndpoint(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null) return null;
  if (!uri.isAbsolute) return null;
  if (uri.scheme.toLowerCase() != 'https') return null;
  if (uri.host.isEmpty) return null;
  if (uri.userInfo.isNotEmpty) return null;
  return uri;
}

/// The request/response contract every remote endpoint must honor.
///
/// Documented here and in DECISIONS.md so users can point BudgetWise at
/// any compatible server — no provider SDK is required:
///
/// - Request: `POST` to the configured URL, `Content-Type: application/json`,
///   `Authorization: Bearer <apiKey>`, body
///   `{"messages":[{"role":"user","content":"..."},
///   {"role":"assistant","content":"..."}]}`. The full recent history is
///   sent (newest last) so stateless endpoints work; callers cap the
///   history length.
/// - Response: HTTP 200 with `{"reply":"..."}`. Any other status is a
///   [RemoteChatFailure.serverError]; a 200 without a string `reply`
///   field is a [RemoteChatFailure.invalidResponse].
class RemoteChatContract {
  new _();

  /// The bearer authorization header name.
  static const String authorizationHeader = 'authorization';

  /// The JSON field carrying the assistant's reply.
  static const String replyField = 'reply';
}

/// Builds the JSON request body for [history] per [RemoteChatContract].
String buildChatRequestBody(List<ChatMessage> history) {
  return jsonEncode({
    'messages': history
        .map(
          (m) => <String, String>{
            'role': m.role == ChatRole.user ? 'user' : 'assistant',
            'content': m.text,
          },
        )
        .toList(),
  });
}

/// Why a remote chat call failed.
enum RemoteChatFailure {
  /// No route to the endpoint (socket error, DNS, timeout).
  networkError,

  /// The endpoint answered with a non-200 status.
  serverError,

  /// The endpoint answered 200 but the body was not the documented
  /// `{"reply": "..."}` shape.
  invalidResponse,
}

/// Thrown when a remote chat call fails. Carries the failure kind and,
/// for [RemoteChatFailure.serverError], the HTTP status code. The API
/// key and request bodies are never included.
class RemoteChatException implements Exception {
  /// Creates the exception for [failure], optionally with [statusCode].
  const new(this.failure, {this.statusCode});

  /// What went wrong.
  final RemoteChatFailure failure;

  /// The HTTP status, set only for [RemoteChatFailure.serverError].
  final int? statusCode;

  @override
  String toString() {
    final status = statusCode == null ? '' : ', $statusCode';
    return 'RemoteChatException($failure$status)';
  }
}

/// Maps an HTTP status + body to either the assistant's reply or a
/// [RemoteChatException], per [RemoteChatContract].
String parseChatResponse(int statusCode, String body) {
  if (statusCode != 200) {
    throw RemoteChatException(
      RemoteChatFailure.serverError,
      statusCode: statusCode,
    );
  }
  final reply = _extractReply(body);
  if (reply == null) {
    throw const RemoteChatException(RemoteChatFailure.invalidResponse);
  }
  return reply;
}

/// Extracts the string `reply` field from a JSON object body, or null
/// when the body is not the documented shape.
String? _extractReply(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, Object?>) return null;
    final reply = decoded[RemoteChatContract.replyField];
    return reply is String ? reply : null;
  } on FormatException {
    return null;
  }
}

/// Configuration for one remote chat call: the validated endpoint plus
/// the API key. Both are required before any network call is made.
@immutable
class RemoteChatConfig {
  /// Creates the config.
  const new({required this.endpoint, required this.apiKey});

  /// The validated HTTPS endpoint.
  final Uri endpoint;

  /// The user's API key (from secure storage, never logged).
  final String apiKey;

  @override
  bool operator ==(Object other) =>
      other is RemoteChatConfig &&
      other.endpoint == endpoint &&
      other.apiKey == apiKey;

  @override
  int get hashCode => Object.hash(endpoint, apiKey);
}

/// How many of the most recent messages are sent to the endpoint per
/// call. Caps request size and keeps stateless endpoints cheap.
const int remoteChatHistoryLimit = 20;
