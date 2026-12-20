import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

const _openAiSecret = 'sk-openai-test-secret';
const _anthropicSecret = 'sk-ant-test-secret';

final _prompt = AssembledPrompt(
  stablePrefix: 'You are a test assistant.',
  messages: [Message(id: 'u-1', role: MessageRole.user, content: 'Say hello')],
  budget: Budget(contextWindow: 4096, maxOutputTokens: 48),
  promptTokens: TokenCount.localEstimate(20),
);

final _imageBytes = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2];

AssembledPrompt _promptWithImage() {
  return AssembledPrompt(
    stablePrefix: 'You are a test assistant.',
    messages: [
      Message(
        id: 'u-image',
        role: MessageRole.user,
        content: 'What is in the screenshot?',
        images: [MessageImage.fromBytes(_imageBytes, name: 'screen.png')],
      ),
    ],
    budget: Budget(contextWindow: 4096, maxOutputTokens: 48),
    promptTokens: TokenCount.localEstimate(20),
  );
}

http.StreamedResponse _sse(List<String> events, {int status = 200}) {
  return http.StreamedResponse(
    Stream.fromIterable(events.map(utf8.encode)),
    status,
    headers: {'content-type': 'text/event-stream'},
  );
}

String? _header(http.BaseRequest request, String name) {
  for (final entry in request.headers.entries) {
    if (entry.key.toLowerCase() == name.toLowerCase()) {
      return entry.value;
    }
  }
  return null;
}

List<String> _openAiTextEvents() {
  Map<String, Object?> event(Map<String, Object?> value) => value;
  final events = <Map<String, Object?>>[
    event({
      'type': 'response.created',
      'response': {'id': 'resp_test'},
    }),
    event({
      'type': 'response.output_item.added',
      'output_index': 0,
      'item': {'type': 'message', 'role': 'assistant', 'content': <Object?>[]},
    }),
    event({
      'type': 'response.output_text.delta',
      'output_index': 0,
      'delta': 'Hel',
    }),
    event({
      'type': 'response.output_text.delta',
      'output_index': 0,
      'delta': 'lo',
    }),
    event({
      'type': 'response.output_item.done',
      'output_index': 0,
      'item': {
        'type': 'message',
        'role': 'assistant',
        'content': [
          {'type': 'output_text', 'text': 'Hello'},
        ],
      },
    }),
    event({
      'type': 'response.completed',
      'response': {
        'id': 'resp_test',
        'status': 'completed',
        'usage': {
          'input_tokens': 11,
          'output_tokens': 4,
          'input_tokens_details': {'cached_tokens': 3},
        },
      },
    }),
  ];
  return [
    for (final event in events)
      'event: ${event['type']}\ndata: ${jsonEncode(event)}\n\n',
  ];
}

List<String> _anthropicTextEvents() {
  return [
    'event: message_start\n'
        'data: {"type":"message_start","message":{"id":"msg_test","type":"message",'
        '"role":"assistant","content":[],"stop_reason":null,"stop_sequence":null,'
        '"usage":{"input_tokens":12,"output_tokens":1}}}\n\n',
    'data: {"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}\n\n',
    'data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Bon"}}\n\n',
    'data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"jour"}}\n\n',
    'data: {"type":"content_block_stop","index":0}\n\n',
    'data: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":6}}\n\n',
    'data: {"type":"message_stop"}\n\n',
  ];
}

void main() {
  group('OpenAiResponsesGateway', () {
    test(
      'streams the standard Responses API through the public gateway',
      () async {
        late http.BaseRequest request;
        late Map<String, Object?> body;
        final client = MockClient.streaming((incoming, bodyStream) async {
          request = incoming;
          body = jsonDecode(
            await utf8.decodeStream(bodyStream),
          ) as Map<String, Object?>;
          return _sse(_openAiTextEvents());
        });
        final gateway = OpenAiResponsesGateway(
          model: 'test-responses-model',
          apiKey: _openAiSecret,
          baseUrl: 'https://proxy.example.test/v1/',
          httpClient: client,
        );
        addTearDown(gateway.close);

        final events = await gateway.stream(_prompt, null).toList();

        expect(
          events.whereType<ModelTextDelta>().map((event) => event.text).join(),
          'Hello',
        );
        final completed = events.last as ModelCompleted;
        expect(completed.finishReason, FinishReason.stop);
        expect(completed.usage?.promptTokens, TokenCount.providerReported(11));
        expect(
          completed.usage?.completionTokens,
          TokenCount.providerReported(4),
        );
        expect(
          completed.usage?.cachedPromptTokens,
          TokenCount.providerReported(3),
        );

        expect(request.method, 'POST');
        expect(
          request.url.toString(),
          'https://proxy.example.test/v1/responses',
        );
        expect(_header(request, 'authorization'), 'Bearer $_openAiSecret');
        expect(
          _header(request, 'content-type'),
          startsWith('application/json'),
        );
        expect(body['model'], 'test-responses-model');
        expect(body['instructions'], 'You are a test assistant.');
        expect(body['stream'], isTrue);
        expect(body['store'], isFalse);
        expect(body['max_output_tokens'], 48);
        expect(body.containsKey('tools'), isFalse);
        expect(jsonEncode(body['input']), contains('Say hello'));
      },
    );

    test(
      'requests reasoning and normalizes non-standard reasoning_text deltas',
      () async {
        late Map<String, Object?> body;
        final events = <Map<String, Object?>>[
          {
            'type': 'response.created',
            'response': {'id': 'resp_reason'},
          },
          {
            'type': 'response.output_item.added',
            'output_index': 0,
            'item': {'type': 'reasoning', 'id': 'rs_1', 'summary': <Object?>[]},
          },
          {
            'type': 'response.reasoning_text.delta',
            'output_index': 0,
            'item_id': 'rs_1',
            'content_index': 0,
            'delta': 'Check the question.',
          },
          {
            'type': 'response.output_item.done',
            'output_index': 0,
            'item': {'type': 'reasoning', 'id': 'rs_1', 'summary': <Object?>[]},
          },
          {
            'type': 'response.output_item.added',
            'output_index': 1,
            'item': {
              'type': 'message',
              'role': 'assistant',
              'content': <Object?>[],
            },
          },
          {
            'type': 'response.output_text.delta',
            'output_index': 1,
            'delta': 'pong',
          },
          {
            'type': 'response.output_item.done',
            'output_index': 1,
            'item': {
              'type': 'message',
              'role': 'assistant',
              'content': [
                {'type': 'output_text', 'text': 'pong'},
              ],
            },
          },
          {
            'type': 'response.completed',
            'response': {
              'id': 'resp_reason',
              'status': 'completed',
              'usage': {'input_tokens': 20, 'output_tokens': 8},
            },
          },
        ];
        final sse = [
          for (final event in events)
            'event: ${event['type']}\ndata: ${jsonEncode(event)}\n\n',
        ];
        final client = MockClient.streaming((request, bodyStream) async {
          body = jsonDecode(
            await utf8.decodeStream(bodyStream),
          ) as Map<String, Object?>;
          return _sse(sse);
        });
        final gateway = OpenAiResponsesGateway(
          model: 'test-reasoning-model',
          apiKey: _openAiSecret,
          baseUrl: 'https://proxy.example.test/v1',
          enableThinking: true,
          httpClient: client,
        );
        addTearDown(gateway.close);

        final output = await gateway.stream(_prompt, null).toList();

        expect(body['reasoning'], {'summary': 'auto'});
        expect(body['include'], contains('reasoning.encrypted_content'));
        expect(
          output
              .whereType<ModelThinkingDelta>()
              .map((event) => event.text)
              .join(),
          contains('Check the question.'),
        );
        expect(
          output.whereType<ModelTextDelta>().map((event) => event.text).join(),
          'pong',
        );
        expect(output.last, isA<ModelCompleted>());
      },
    );

    test('forwards user images as input_image data URLs', () async {
      late Map<String, Object?> body;
      final client = MockClient.streaming((incoming, bodyStream) async {
        body = jsonDecode(
          await utf8.decodeStream(bodyStream),
        ) as Map<String, Object?>;
        return _sse(_openAiTextEvents());
      });
      final gateway = OpenAiResponsesGateway(
        model: 'test-responses-model',
        apiKey: _openAiSecret,
        httpClient: client,
      );
      addTearDown(gateway.close);

      final events = await gateway.stream(_promptWithImage(), null).toList();

      expect(events.last, isA<ModelCompleted>());
      final input = jsonEncode(body['input']);
      expect(input, contains('"type":"input_image"'));
      expect(
        input,
        contains('data:image/png;base64,${base64Encode(_imageBytes)}'),
      );
      expect(input, contains('What is in the screenshot?'));
    });

    test('public context manager factory uses real policy and leaves history unchanged when off', () async {
      final gateway = OpenAiResponsesGateway(
        model: 'test-model',
        apiKey: _openAiSecret,
        httpClient: MockClient.streaming((request, bodyStream) async {
          await bodyStream.drain<void>();
          throw StateError('network must not be called for a disabled policy');
        }),
      );
      addTearDown(gateway.close);
      final history = [
        Message(id: 'm-1', role: MessageRole.user, content: 'keep me'),
        Message(id: 'm-2', role: MessageRole.assistant, content: 'kept'),
      ];
      final usage = Usage(
        promptTokens: TokenCount.localEstimate(20),
        completionTokens: TokenCount.localEstimate(4),
      );
      final disabled = gateway.createContextManager(
        config: const ContextStrategyConfig(),
        budget: Budget(contextWindow: 4096, maxOutputTokens: 512),
        systemPrompt: 'system',
      );
      final unchanged = await disabled.maybeCompress(history, usage);
      expect(unchanged.wasCompressed, isFalse);
      expect(unchanged.messages, history);

      final enabled = gateway.createContextManager(
        config: const ContextStrategyConfig(
          rollingSummaryEnabled: true,
          summaryThresholdRatio: 0.8,
          keepRecentMessages: 2,
        ),
        budget: Budget(contextWindow: 4096, maxOutputTokens: 512),
        systemPrompt: 'system',
      );
      final below = await enabled.maybeCompress(history, usage);
      expect(below.wasCompressed, isFalse);
      expect(below.messages, history);
    });

    test('maps an HTTP auth error to one ModelFailed without leaking the key', () async {
      final client = MockClient.streaming((request, bodyStream) async {
        await bodyStream.drain<void>();
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              '{"error":{"message":"Invalid credentials","type":"auth_error"}}',
            ),
          ),
          401,
          headers: {'content-type': 'application/json'},
        );
      });
      final gateway = OpenAiResponsesGateway(
        model: 'test-responses-model',
        apiKey: _openAiSecret,
        httpClient: client,
      );
      addTearDown(gateway.close);

      final events = await gateway.stream(_prompt, null).toList();

      expect(events, hasLength(1));
      final failed = events.single as ModelFailed;
      expect(failed.code, 'auth');
      expect(failed.retryable, isFalse);
      expect(failed.message, isNot(contains(_openAiSecret)));
    });

    test('requires HTTPS for remote hosts and a non-empty model', () {
      expect(
        () => OpenAiResponsesGateway(
          model: 'm',
          apiKey: 'k',
          baseUrl: 'http://api.openai.com/v1',
        ),
        throwsArgumentError,
      );
      expect(
        () => OpenAiResponsesGateway(model: ' ', apiKey: 'k'),
        throwsArgumentError,
      );
    });
  });

  group('AnthropicGateway', () {
    test('streams the standard Messages API with Anthropic headers', () async {
      late http.BaseRequest request;
      late Map<String, Object?> body;
      final client = MockClient.streaming((incoming, bodyStream) async {
        request = incoming;
        body = jsonDecode(
          await utf8.decodeStream(bodyStream),
        ) as Map<String, Object?>;
        return _sse(_anthropicTextEvents());
      });
      final gateway = AnthropicGateway(
        model: 'claude-test-model',
        apiKey: _anthropicSecret,
        httpClient: client,
      );
      addTearDown(gateway.close);

      final events = await gateway.stream(_prompt, null).toList();

      expect(
        events.whereType<ModelTextDelta>().map((event) => event.text).join(),
        'Bonjour',
      );
      final completed = events.last as ModelCompleted;
      expect(completed.finishReason, FinishReason.stop);
      expect(completed.usage?.promptTokens, TokenCount.providerReported(12));
      expect(completed.usage?.completionTokens, TokenCount.providerReported(6));
      expect(completed.usage?.cachedPromptTokens, isNull);

      expect(request.method, 'POST');
      expect(request.url.toString(), 'https://api.anthropic.com/v1/messages');
      expect(_header(request, 'x-api-key'), _anthropicSecret);
      expect(_header(request, 'anthropic-version'), '2023-06-01');
      expect(body['model'], 'claude-test-model');
      expect(body['max_tokens'], 48);
      expect(body['stream'], isTrue);
      expect(jsonEncode(body['system']), contains('You are a test assistant.'));
      expect(jsonEncode(body['messages']), contains('Say hello'));
    });

    test('maps an Anthropic HTTP auth error to one ModelFailed', () async {
      final client = MockClient.streaming((request, bodyStream) async {
        await bodyStream.drain<void>();
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              '{"type":"error","error":{"type":"authentication_error",'
              '"message":"Invalid x-api-key"}}',
            ),
          ),
          401,
          headers: {'content-type': 'application/json'},
        );
      });
      final gateway = AnthropicGateway(
        model: 'claude-test-model',
        apiKey: _anthropicSecret,
        httpClient: client,
      );
      addTearDown(gateway.close);

      final events = await gateway.stream(_prompt, null).toList();

      expect(events, hasLength(1));
      final failed = events.single as ModelFailed;
      expect(failed.code, 'auth');
      expect(failed.retryable, isFalse);
      expect(failed.message, isNot(contains(_anthropicSecret)));
    });

    test('forwards user images as Anthropic base64 image blocks', () async {
      late Map<String, Object?> body;
      final client = MockClient.streaming((incoming, bodyStream) async {
        body = jsonDecode(
          await utf8.decodeStream(bodyStream),
        ) as Map<String, Object?>;
        return _sse(_anthropicTextEvents());
      });
      final gateway = AnthropicGateway(
        model: 'claude-test-model',
        apiKey: _anthropicSecret,
        httpClient: client,
      );
      addTearDown(gateway.close);

      final events = await gateway.stream(_promptWithImage(), null).toList();

      expect(events.last, isA<ModelCompleted>());
      final messages = jsonEncode(body['messages']);
      expect(messages, contains('"type":"image"'));
      expect(messages, contains('"media_type":"image/png"'));
      expect(messages, contains(base64Encode(_imageBytes)));
      expect(messages, contains('What is in the screenshot?'));
    });

    test('requires HTTPS and a non-empty key', () {
      expect(
        () => AnthropicGateway(
          model: 'm',
          apiKey: 'k',
          baseUrl: 'http://api.anthropic.com',
        ),
        throwsArgumentError,
      );
      expect(
        () => AnthropicGateway(model: 'm', apiKey: ''),
        throwsArgumentError,
      );
    });
  });

  group('Local Strata via the OpenAI Responses gateway', () {
    test('uses the loopback endpoint without requiring a key', () async {
      late http.BaseRequest request;
      late Map<String, Object?> body;
      final client = MockClient.streaming((incoming, bodyStream) async {
        request = incoming;
        body = jsonDecode(
          await utf8.decodeStream(bodyStream),
        ) as Map<String, Object?>;
        return _sse(_openAiTextEvents());
      });
      final gateway = OpenAiResponsesGateway(
        model: 'local-model-id',
        baseUrl: 'http://127.0.0.1:8080/v1',
        httpClient: client,
      );
      addTearDown(gateway.close);

      final events = await gateway.stream(_prompt, null).toList();

      expect(
        events.whereType<ModelTextDelta>().map((event) => event.text).join(),
        'Hello',
      );
      expect(events.last, isA<ModelCompleted>());
      expect(request.url.toString(), 'http://127.0.0.1:8080/v1/responses');
      expect(_header(request, 'authorization'), isNull);
      expect(body['model'], 'local-model-id');
      expect(body['instructions'], 'You are a test assistant.');
      expect(body['stream'], isTrue);
    });

    test('passes a configured key and a custom loopback base URL', () async {
      late http.BaseRequest request;
      final client = MockClient.streaming((incoming, bodyStream) async {
        request = incoming;
        await bodyStream.drain<void>();
        return _sse(_openAiTextEvents());
      });
      final gateway = OpenAiResponsesGateway(
        model: 'local-model-id',
        baseUrl: 'http://127.0.0.1:9099/v1/',
        apiKey: 'local-strata-key',
        httpClient: client,
      );
      addTearDown(gateway.close);

      await gateway.stream(_prompt, null).toList();

      expect(request.url.toString(), 'http://127.0.0.1:9099/v1/responses');
      expect(_header(request, 'authorization'), 'Bearer local-strata-key');
    });

    test('rejects plain HTTP for non-loopback hosts', () {
      expect(
        () => OpenAiResponsesGateway(
          model: 'm',
          baseUrl: 'http://192.168.1.5:8080/v1',
        ),
        throwsArgumentError,
      );
      expect(
        () => OpenAiResponsesGateway(model: 'm', baseUrl: 'ftp://localhost/v1'),
        throwsArgumentError,
      );
    });

    test('allows private LAN HTTP only with explicit opt-in', () async {
      expect(
        () => OpenAiResponsesGateway(
          model: 'm',
          baseUrl: 'http://example.com/v1',
          allowPrivateHttp: true,
        ),
        throwsArgumentError,
      );
      final gateway = OpenAiResponsesGateway(
        model: 'm',
        baseUrl: 'http://192.168.10.20:8080/v1',
        apiKey: 'test-only-strata-key',
        allowPrivateHttp: true,
      );
      await gateway.close();
    });
  });
}
