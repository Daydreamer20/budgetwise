import 'package:budgetwise/features/ai/domain/remote_chat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseChatEndpoint', () {
    test('accepts a plain https URL', () {
      final uri = parseChatEndpoint('https://example.com/chat');
      expect(uri, isNotNull);
      expect(uri!.scheme, 'https');
      expect(uri.host, 'example.com');
    });

    test('accepts https with port and path', () {
      final uri = parseChatEndpoint('https://example.com:8443/v1/chat');
      expect(uri, isNotNull);
      expect(uri!.port, 8443);
    });

    test('trims surrounding whitespace', () {
      expect(parseChatEndpoint('  https://example.com/chat  '), isNotNull);
    });

    test('rejects http', () {
      expect(parseChatEndpoint('http://example.com/chat'), isNull);
    });

    test('rejects missing scheme', () {
      expect(parseChatEndpoint('example.com/chat'), isNull);
    });

    test('rejects empty host', () {
      expect(parseChatEndpoint('https:///chat'), isNull);
    });

    test('rejects garbage', () {
      expect(parseChatEndpoint('not a url'), isNull);
      expect(parseChatEndpoint(''), isNull);
    });

    test('rejects embedded credentials', () {
      expect(parseChatEndpoint('https://user:pass@example.com/chat'), isNull);
    });

    test('rejects non-http schemes', () {
      expect(parseChatEndpoint('ftp://example.com/chat'), isNull);
    });
  });

  group('buildChatRequestBody', () {
    test('serializes roles and content per the contract', () {
      final body = buildChatRequestBody(const [
        ChatMessage(role: ChatRole.user, text: 'hello'),
        ChatMessage(role: ChatRole.assistant, text: 'hi there'),
      ]);
      expect(body, contains('"role":"user"'));
      expect(body, contains('"role":"assistant"'));
      expect(body, contains('"content":"hello"'));
      expect(body, contains('"content":"hi there"'));
      expect(body, contains('"messages"'));
    });

    test('escapes quotes and newlines in content', () {
      final body = buildChatRequestBody(const [
        ChatMessage(role: ChatRole.user, text: 'say "hi"\nnow'),
      ]);
      expect(body, contains(r'say \"hi\"\nnow'));
    });
  });

  group('parseChatResponse', () {
    test('returns the reply on 200 with the documented shape', () {
      expect(parseChatResponse(200, '{"reply":"hello back"}'), 'hello back');
    });

    test('non-200 maps to serverError with the status', () {
      try {
        parseChatResponse(500, 'boom');
        fail('expected RemoteChatException');
      } on RemoteChatException catch (e) {
        expect(e.failure, RemoteChatFailure.serverError);
        expect(e.statusCode, 500);
      }
      try {
        parseChatResponse(401, '{}');
        fail('expected RemoteChatException');
      } on RemoteChatException catch (e) {
        expect(e.failure, RemoteChatFailure.serverError);
        expect(e.statusCode, 401);
      }
    });

    test('200 without a string reply maps to invalidResponse', () {
      for (final body in ['{}', '{"reply":42}', 'not json', '[1,2]']) {
        try {
          parseChatResponse(200, body);
          fail('expected RemoteChatException for $body');
        } on RemoteChatException catch (e) {
          expect(e.failure, RemoteChatFailure.invalidResponse);
          expect(e.statusCode, isNull);
        }
      }
    });

    test('RemoteChatException never carries the key or body', () {
      const e = RemoteChatException(
        RemoteChatFailure.serverError,
        statusCode: 500,
      );
      expect(e.toString(), isNot(contains('sk-')));
      expect(e.toString(), contains('500'));
    });
  });

  group('RemoteChatConfig', () {
    test('value equality', () {
      final uri = Uri.parse('https://example.com/chat');
      const key = 'secret';
      expect(
        RemoteChatConfig(endpoint: uri, apiKey: key),
        RemoteChatConfig(endpoint: uri, apiKey: key),
      );
      expect(
        RemoteChatConfig(endpoint: uri, apiKey: key),
        isNot(RemoteChatConfig(endpoint: uri, apiKey: 'other')),
      );
    });
  });
}
