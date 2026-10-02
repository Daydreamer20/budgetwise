import 'dart:convert';
import 'dart:io';

import 'package:budgetwise/features/ai/data/remote_chat_client.dart';
import 'package:budgetwise/features/ai/domain/remote_chat.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serves one canned response per request on 127.0.0.1.
class _CannedServer {
  new _(this.server);

  final HttpServer server;

  Uri get uri => Uri.parse('http://127.0.0.1:${server.port}/chat');

  static Future<_CannedServer> bind(
    Future<void> Function(HttpRequest request) handler,
  ) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      try {
        await handler(request);
      } finally {
        await request.response.close();
      }
    });
    return _CannedServer._(server);
  }

  Future<void> close() => server.close(force: true);
}

const _testMessages = [
  ChatMessage(role: ChatRole.user, text: 'hello'),
  ChatMessage(role: ChatRole.assistant, text: 'hi'),
  ChatMessage(role: ChatRole.user, text: 'how are you?'),
];

void main() {
  group('HttpRemoteChatClient against a loopback server', () {
    test('returns the reply and sends the documented contract', () async {
      var sawAuth = '';
      var sawContentType = '';
      var sawBody = '';
      final server = await _CannedServer.bind((request) async {
        sawAuth = request.headers.value('authorization') ?? '';
        sawContentType = request.headers.contentType?.mimeType ?? '';
        sawBody = await utf8.decoder.bind(request).join();
        request.response.statusCode = 200;
        request.response.write('{"reply":"doing well"}');
      });
      try {
        final client = HttpRemoteChatClient();
        final reply = await client.sendMessage(
          endpoint: server.uri,
          apiKey: 'test-key-123',
          history: _testMessages,
        );
        expect(reply, 'doing well');
        expect(sawAuth, 'Bearer test-key-123');
        expect(sawContentType, 'application/json');
        final body = jsonDecode(sawBody) as Map<String, Object?>;
        final messages = body['messages']! as List;
        expect(messages, hasLength(3));
        expect(messages.last, {'role': 'user', 'content': 'how are you?'});
      } finally {
        await server.close();
      }
    });

    test('non-200 status maps to serverError', () async {
      final server = await _CannedServer.bind((request) async {
        request.response.statusCode = 503;
        request.response.write('unavailable');
      });
      try {
        final client = HttpRemoteChatClient();
        try {
          await client.sendMessage(
            endpoint: server.uri,
            apiKey: 'k',
            history: _testMessages,
          );
          fail('expected RemoteChatException');
        } on RemoteChatException catch (e) {
          expect(e.failure, RemoteChatFailure.serverError);
          expect(e.statusCode, 503);
        }
      } finally {
        await server.close();
      }
    });

    test('malformed 200 body maps to invalidResponse', () async {
      final server = await _CannedServer.bind((request) async {
        request.response.statusCode = 200;
        request.response.write('{"nope":true}');
      });
      try {
        final client = HttpRemoteChatClient();
        try {
          await client.sendMessage(
            endpoint: server.uri,
            apiKey: 'k',
            history: _testMessages,
          );
          fail('expected RemoteChatException');
        } on RemoteChatException catch (e) {
          expect(e.failure, RemoteChatFailure.invalidResponse);
        }
      } finally {
        await server.close();
      }
    });

    test('connection refused maps to networkError', () async {
      final server = await _CannedServer.bind((_) async {});
      final uri = server.uri;
      await server.close();
      final client = HttpRemoteChatClient();
      try {
        await client.sendMessage(
          endpoint: uri,
          apiKey: 'k',
          history: _testMessages,
        );
        fail('expected RemoteChatException');
      } on RemoteChatException catch (e) {
        expect(e.failure, RemoteChatFailure.networkError);
      }
    });
  });

  group('FakeRemoteChatClient', () {
    test('records calls and echoes by default', () async {
      final fake = FakeRemoteChatClient();
      final endpoint = Uri.parse('https://example.com/chat');
      final reply = await fake.sendMessage(
        endpoint: endpoint,
        apiKey: 'k',
        history: _testMessages,
      );
      expect(reply, 'echo: how are you?');
      expect(fake.calls, hasLength(1));
      expect(fake.calls.single.endpoint, endpoint);
      expect(fake.calls.single.history, _testMessages);
    });

    test('throws the scripted failure when set', () async {
      final fake = FakeRemoteChatClient()
        ..failureToThrow = const RemoteChatException(
          RemoteChatFailure.networkError,
        );
      try {
        await fake.sendMessage(
          endpoint: Uri.parse('https://example.com/chat'),
          apiKey: 'k',
          history: _testMessages,
        );
        fail('expected RemoteChatException');
      } on RemoteChatException catch (e) {
        expect(e.failure, RemoteChatFailure.networkError);
      }
    });
  });
}
