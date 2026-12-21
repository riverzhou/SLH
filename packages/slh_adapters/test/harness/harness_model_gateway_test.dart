import 'dart:async';
import 'dart:io';

import 'package:agentic_harness/agentic_harness.dart' as harness;
import 'package:agentic_harness/testing.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_adapters/src/harness/harness_model_gateway.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  final budget = Budget(contextWindow: 4096, maxOutputTokens: 512);

  AssembledPrompt makePrompt({
    List<Message>? messages,
    String dynamicContext = '',
  }) {
    return AssembledPrompt(
      stablePrefix: 'You are Super Light Harness.',
      dynamicContext: dynamicContext,
      messages:
          messages ??
          [Message(id: 'm-1', role: MessageRole.user, content: 'Say hello')],
      budget: budget,
      promptTokens: TokenCount.localEstimate(20),
    );
  }

  group('HarnessModelGateway', () {
    test(
      'runs one text turn through Runner and maps delta plus completion',
      () async {
        final client = FakeModelClient([
          FakeTurn.text('Hello from the harness.'),
        ]);
        final gateway = HarnessModelGateway(modelClient: client);
        final prompt = makePrompt(
          dynamicContext: 'Conversation summary:\nWe are testing.',
        );

        final events = await gateway.stream(prompt, null).toList();

        expect(
          events.whereType<ModelTextDelta>().map((event) => event.text).join(),
          'Hello from the harness.',
        );
        expect(events.whereType<ModelCompleted>(), hasLength(1));
        expect(
          events.whereType<ModelCompleted>().single,
          isA<ModelCompleted>()
              .having(
                (event) => event.finishReason,
                'finish',
                FinishReason.stop,
              )
              .having(
                (event) => event.usage?.promptTokens,
                'prompt tokens',
                TokenCount.providerReported(10),
              )
              .having(
                (event) => event.usage?.completionTokens,
                'completion tokens',
                TokenCount.providerReported(5),
              )
              .having(
                (event) => event.usage?.cachedPromptTokens,
                'unknown cache usage',
                isNull,
              ),
        );
        expect(events.last, isA<ModelCompleted>());
        expect(events.whereType<ModelCancelled>(), isEmpty);

        final request = client.requests.single;
        expect(request.system, prompt.systemPrompt);
        expect(request.messages.map((message) => message.text), ['Say hello']);
        expect(request.maxOutputTokens, budget.maxOutputTokens);
        expect(request.tools, isEmpty);
        expect(request.cacheKey, isNull);
      },
    );

    test(
      'preserves text history and the last user message separately',
      () async {
        final client = FakeModelClient([FakeTurn.text('ok')]);
        final gateway = HarnessModelGateway(modelClient: client);
        final messages = [
          Message(
            id: 'm-1',
            role: MessageRole.user,
            content: 'Earlier question',
          ),
          Message(
            id: 'm-2',
            role: MessageRole.assistant,
            content: 'Earlier answer',
          ),
          Message(id: 'm-3', role: MessageRole.user, content: 'New question'),
        ];

        await gateway.stream(makePrompt(messages: messages), null).toList();

        final request = client.requests.single;
        expect(request.messages.map((message) => message.text), [
          'Earlier question',
          'Earlier answer',
          'New question',
        ]);
        expect(request.messages.map((message) => message.role.name), [
          'user',
          'assistant',
          'user',
        ]);
      },
    );

    test(
      'keeps the provider stop reason visible through the ModelClient wrapper',
      () async {
        final client = FakeModelClient([
          const FakeTurn(
            text: 'truncated answer',
            stop: harness.ModelStopReason.maxTokens,
            usage: harness.Usage(
              inputTokens: 20,
              outputTokens: 8,
              cacheReadTokens: 6,
            ),
          ),
        ]);
        final gateway = HarnessModelGateway(modelClient: client);

        final events = await gateway.stream(makePrompt(), null).toList();
        final completed = events.last as ModelCompleted;

        expect(completed.finishReason, FinishReason.length);
        expect(completed.usage?.promptTokens, TokenCount.providerReported(20));
        expect(
          completed.usage?.cachedPromptTokens,
          TokenCount.providerReported(6),
        );
        expect(completed.usage?.cachedPromptTokens?.isProviderReported, isTrue);
      },
    );

    test('maps a provider refusal to FinishReason.refusal', () async {
      final client = FakeModelClient([
        const FakeTurn(
          text: 'I cannot help with that.',
          stop: harness.ModelStopReason.refusal,
        ),
      ]);
      final gateway = HarnessModelGateway(modelClient: client);

      final events = await gateway.stream(makePrompt(), null).toList();

      expect(
        (events.last as ModelCompleted).finishReason,
        FinishReason.refusal,
      );
    });

    test('maps upstream thinking separately from visible text', () async {
      final gateway = HarnessModelGateway(modelClient: _ThinkingModelClient());

      final events = await gateway.stream(makePrompt(), null).toList();

      expect(events.whereType<ModelTextDelta>(), [
        ModelTextDelta('Visible answer'),
      ]);
      expect(events.whereType<ModelThinkingDelta>(), [
        ModelThinkingDelta('private reasoning'),
      ]);
      expect(events.last, isA<ModelCompleted>());
      expect(
        (events.last as ModelCompleted).usage?.promptTokens,
        TokenCount.providerReported(9),
      );
    });

    test(
      'leaves usage null when the client says it does not report usage',
      () async {
        final client = FakeModelClient([
          FakeTurn.text('ok'),
        ], capabilities: const harness.ModelCapabilities(reportsUsage: false));
        final gateway = HarnessModelGateway(modelClient: client);

        final events = await gateway.stream(makePrompt(), null).toList();
        final completed = events.last as ModelCompleted;

        expect(completed.finishReason, FinishReason.stop);
        expect(completed.usage, isNull);
      },
    );

    test(
      'maps a RunError plus RunCompleted(error) to one terminal failure',
      () async {
        final client = FakeModelClient([
          const FakeTurn(
            error: harness.ProviderError('Upstream exploded', statusCode: 500),
          ),
        ]);
        final gateway = HarnessModelGateway(modelClient: client);

        final events = await gateway.stream(makePrompt(), null).toList();

        expect(events, hasLength(1));
        expect(
          events.single,
          isA<ModelFailed>()
              .having((event) => event.code, 'code', 'provider')
              .having((event) => event.message, 'message', 'Upstream exploded')
              .having((event) => event.retryable, 'retryable', isFalse),
        );
      },
    );

    test('carries retryability from retryable HarnessError subtypes', () async {
      final client = FakeModelClient([
        const FakeTurn(error: harness.RateLimitError('Slow down')),
      ]);
      final gateway = HarnessModelGateway(modelClient: client);

      final events = await gateway.stream(makePrompt(), null).toList();

      expect(events.last, isA<ModelFailed>());
      expect((events.last as ModelFailed).code, 'rateLimit');
      expect((events.last as ModelFailed).retryable, isTrue);
    });

    test(
      'terminates with cancelled for a pre-cancelled token without a request',
      () async {
        final client = FakeModelClient([FakeTurn.text('should not run')]);
        final gateway = HarnessModelGateway(modelClient: client);
        final cancel = CancelToken()..cancel();

        final events = await gateway.stream(makePrompt(), cancel).toList();

        expect(events, [isA<ModelCancelled>()]);
        expect(client.requests, isEmpty);
      },
    );

    test(
      'relays an in-flight CancelToken and stops the run promptly',
      () async {
        final client = FakeModelClient([
          const FakeTurn(text: 'late answer', delay: Duration(seconds: 10)),
        ]);
        final gateway = HarnessModelGateway(modelClient: client);
        final cancel = CancelToken();

        final eventsFuture = gateway.stream(makePrompt(), cancel).toList();
        await Future<void>.delayed(Duration.zero);
        cancel.cancel();
        final events = await eventsFuture.timeout(const Duration(seconds: 2));

        expect(events.last, isA<ModelCancelled>());
        expect(events.whereType<ModelCompleted>(), isEmpty);
      },
    );

    test(
      'rejects prompts the plain-text v1 adapter cannot represent',
      () async {
        final client = FakeModelClient([FakeTurn.text('should not run')]);
        final gateway = HarnessModelGateway(modelClient: client);

        expect(
          (await gateway.stream(makePrompt(messages: const []), null).toList())
              .single,
          isA<ModelFailed>().having(
            (event) => event.code,
            'code',
            'empty_prompt',
          ),
        );
        expect(
          (await gateway
                  .stream(
                    makePrompt(
                      messages: [
                        Message(
                          id: 'tool-1',
                          role: MessageRole.tool,
                          content: 'result',
                        ),
                      ],
                    ),
                    null,
                  )
                  .toList())
              .single,
          isA<ModelFailed>().having(
            (event) => event.code,
            'code',
            'unsupported_tool_message',
          ),
        );
        expect(
          (await gateway
                  .stream(
                    makePrompt(
                      messages: [
                        Message(
                          id: 'm-1',
                          role: MessageRole.assistant,
                          content: 'not a prompt',
                        ),
                      ],
                    ),
                    null,
                  )
                  .toList())
              .single,
          isA<ModelFailed>().having(
            (event) => event.code,
            'code',
            'last_message_not_user',
          ),
        );
        expect(client.requests, isEmpty);
      },
    );

    test(
      'runs a real cloud subagent through SubagentTool and maps its lifecycle',
      () async {
        final client = FakeModelClient([
          FakeTurn.tools([
            const FakeToolCall('call-sub-1', 'delegate_task', {
              'task': 'Inspect the budget rule and return three short facts.',
            }),
          ], text: 'I will delegate a focused check. '),
          FakeTurn.text('Subagent findings: three short facts.'),
          FakeTurn.text('Final synthesis.'),
        ]);
        final gateway = HarnessModelGateway(
          modelClient: client,
          enableSubagents: true,
        );

        final events = await gateway
            .stream(
              makePrompt(
                messages: [
                  Message(
                    id: 'm-1',
                    role: MessageRole.user,
                    content: 'Use a subagent to inspect the budget rule.',
                  ),
                ],
              ),
              null,
            )
            .toList();

        final started = events.whereType<ModelSubagentStarted>().single;
        expect(started.taskId, 'call-sub-1');
        expect(started.label, contains('Inspect the budget rule'));
        final toolStarted = events.whereType<ModelToolCallStarted>().single;
        expect(toolStarted.name, 'delegate_task');
        expect(
          toolStarted.detail,
          'Inspect the budget rule and return three short facts.',
        );
        final toolFinished = events.whereType<ModelToolCallFinished>().single;
        expect(toolFinished.failed, isFalse);
        expect(toolFinished.output, contains('three short facts'));
        final finished = events.whereType<ModelSubagentFinished>().single;
        expect(finished.taskId, 'call-sub-1');
        expect(finished.failed, isFalse);
        expect(finished.resultSummary, 'Subagent findings: three short facts.');
        final text = events
            .whereType<ModelTextDelta>()
            .map((event) => event.text)
            .join();
        expect(text, contains('I will delegate a focused check.'));
        expect(text, contains('Final synthesis.'));
        expect(events.last, isA<ModelCompleted>());

        expect(client.requests, hasLength(3));
        expect(
          client.requests[0].tools.map((tool) => tool.name),
          contains('delegate_task'),
        );
        expect(client.requests[1].tools, isEmpty);
        expect(
          client.requests[1].messages.single.text,
          contains('Inspect the budget rule'),
        );
        final completed = events.last as ModelCompleted;
        expect(completed.usage?.promptTokens.isProviderReported, isTrue);
        expect(completed.usage!.promptTokens.value, greaterThan(10));
      },
    );

    test('applies the live R4 truncation policy before a delegated result reaches the parent', () async {
      final longResult = 'HEAD ${'Z' * 900} TAIL';
      final client = FakeModelClient([
        FakeTurn.tools([
          const FakeToolCall('call-trunc-1', 'delegate_task', {
            'task': 'Return a long result.',
          }),
        ]),
        FakeTurn.text(longResult),
        FakeTurn.text('Parent synthesis.'),
      ]);
      var policy = const ToolOutputTruncationPolicy(
        enabled: true,
        maxCharacters: 256,
      );
      final gateway = HarnessModelGateway(
        modelClient: client,
        enableSubagents: true,
        toolOutputPolicyProvider: () => policy,
      );

      final events = await gateway
          .stream(
            makePrompt(
              messages: [
                Message(
                  id: 'm-1',
                  role: MessageRole.user,
                  content: 'Delegate and return the result.',
                ),
              ],
            ),
            null,
          )
          .toList();

      final finished = events.whereType<ModelToolCallFinished>().single;
      expect(finished.output, isNotNull);
      expect(finished.output!.length, lessThanOrEqualTo(256));
      expect(finished.output, startsWith('HEAD'));
      expect(finished.output, endsWith('TAIL'));
      expect(finished.output, contains('已截断'));
      final parentContext = client.requests[2].messages
          .map(
            (message) =>
                '${message.text}\n'
                '${message.toolResults.map((result) => result.text).join('\n')}',
          )
          .join('\n');
      expect(parentContext, contains('已截断'));
      expect(parentContext, contains('HEAD'));
      expect(parentContext, contains('TAIL'));
      expect(parentContext.length, lessThan(600));
      expect(events.last, isA<ModelCompleted>());

      policy = const ToolOutputTruncationPolicy(enabled: false);
      final disabledClient = FakeModelClient([
        FakeTurn.tools([
          const FakeToolCall('call-trunc-2', 'delegate_task', {
            'task': 'Return a long result.',
          }),
        ]),
        FakeTurn.text(longResult),
        FakeTurn.text('Parent synthesis.'),
      ]);
      final disabledGateway = HarnessModelGateway(
        modelClient: disabledClient,
        enableSubagents: true,
        toolOutputPolicyProvider: () => policy,
      );
      final disabledEvents = await disabledGateway
          .stream(
            makePrompt(
              messages: [
                Message(
                  id: 'm-1',
                  role: MessageRole.user,
                  content: 'Delegate and return the result.',
                ),
              ],
            ),
            null,
          )
          .toList();
      expect(
        disabledEvents.whereType<ModelToolCallFinished>().single.output,
        longResult,
      );
    });

    test('applies the live R4 policy to ordinary code tool results', () async {
      final longResult =
          'HEAD path=/project/src/main.dart\n'
          '${'Z' * 1000}\n'
          'ERROR E_TRACE_MISSING format=json E_TAIL=42';
      var policy = const ToolOutputTruncationPolicy(
        enabled: true,
        maxCharacters: 256,
      );
      final client = FakeModelClient([
        FakeTurn.tools([
          const FakeToolCall('call-code-trunc-1', 'long_tool', {}),
        ]),
        FakeTurn.text('processed'),
      ]);
      final gateway = HarnessModelGateway(
        modelClient: client,
        codeTools: [_LongResultTool(longResult)],
        toolOutputPolicyProvider: () => policy,
      );

      final events = await gateway.stream(makePrompt(), null).toList();

      final finished = events.whereType<ModelToolCallFinished>().single;
      expect(finished.failed, isFalse);
      expect(finished.output, isNotNull);
      expect(finished.output!.length, lessThanOrEqualTo(256));
      expect(finished.output, startsWith('HEAD path=/project/src/main.dart'));
      expect(
        finished.output,
        endsWith('ERROR E_TRACE_MISSING format=json E_TAIL=42'),
      );
      expect(finished.output, contains('已截断'));
      final results = client.requests[1].messages
          .expand(
            (message) => message.content.whereType<harness.ToolResultBlock>(),
          )
          .toList();
      expect(results, hasLength(1));
      expect(results.single.text, finished.output);
      expect(results.single.text.length, lessThanOrEqualTo(256));
      expect(events.last, isA<ModelCompleted>());

      policy = const ToolOutputTruncationPolicy(enabled: false);
      final disabledClient = FakeModelClient([
        FakeTurn.tools([
          const FakeToolCall('call-code-trunc-2', 'long_tool', {}),
        ]),
        FakeTurn.text('processed'),
      ]);
      final disabledGateway = HarnessModelGateway(
        modelClient: disabledClient,
        codeTools: [_LongResultTool(longResult)],
        toolOutputPolicyProvider: () => policy,
      );
      final disabledEvents = await disabledGateway
          .stream(makePrompt(), null)
          .toList();
      expect(
        disabledEvents.whereType<ModelToolCallFinished>().single.output,
        longResult,
      );
      final disabledResults = disabledClient.requests[1].messages
          .expand(
            (message) => message.content.whereType<harness.ToolResultBlock>(),
          )
          .toList();
      expect(disabledResults.single.text, longResult);
    });

    test(
      'applies live truncation to a real read_file code tool result',
      () async {
        final root = Directory.systemTemp.createTempSync(
          'slh-gateway-read-trunc-',
        );
        addTearDown(() {
          if (root.existsSync()) root.deleteSync(recursive: true);
        });
        File('${root.path}${Platform.pathSeparator}long.txt')
            .writeAsStringSync('HEAD_LOCAL ${'Z' * 1000} E_TAIL=42');
        final client = FakeModelClient([
          FakeTurn.tools([
            const FakeToolCall('call-read-long', 'read_file', {
              'path': 'long.txt',
            }),
          ]),
          FakeTurn.text('read complete'),
        ]);
        final gateway = HarnessModelGateway(
          modelClient: client,
          codeTools: createReadOnlyWorkspaceTools(root.path),
          toolOutputPolicyProvider: () => const ToolOutputTruncationPolicy(
            enabled: true,
            maxCharacters: 256,
          ),
        );

        final events = await gateway.stream(makePrompt(), null).toList();

        final finished = events.whereType<ModelToolCallFinished>().single;
        expect(finished.failed, isFalse);
        expect(finished.output, isNotNull);
        expect(finished.output!.length, lessThanOrEqualTo(256));
        expect(finished.output, contains('已截断'));
        expect(finished.output, contains('HEAD_LOCAL'));
        expect(finished.output, contains('E_TAIL=42'));
        final results = client.requests[1].messages
            .expand(
              (message) => message.content.whereType<harness.ToolResultBlock>(),
            )
            .toList();
        expect(results, hasLength(1));
        expect(results.single.text, finished.output);
        expect(events.last, isA<ModelCompleted>());
      },
    );

    test('requests provider thinking only when explicitly enabled', () async {
      final enabledClient = FakeModelClient([FakeTurn.text('with thinking')]);
      final enabled = HarnessModelGateway(
        modelClient: enabledClient,
        enableThinking: true,
      );
      await enabled.stream(makePrompt(), null).toList();
      expect(enabledClient.requests.single.thinking?.enabled, isTrue);

      final defaultClient = FakeModelClient([FakeTurn.text('plain')]);
      await HarnessModelGateway(modelClient: defaultClient)
          .stream(makePrompt(), null)
          .toList();
      expect(defaultClient.requests.single.thinking?.enabled ?? false, isFalse);
    });

    test('countTokens labels the local estimator as local', () {
      final client = FakeModelClient([FakeTurn.text('unused')]);
      final gateway = HarnessModelGateway(modelClient: client);

      expect(gateway.countTokens('abcd'), TokenCount.localEstimate(1));
      expect(gateway.countTokens('你好').isLocalEstimate, isTrue);
      expect(
        () => HarnessModelGateway(modelClient: client, agentName: ' '),
        throwsArgumentError,
      );
    });

    test('forwards user image blocks with unchanged bytes', () async {
      final client = FakeModelClient([FakeTurn.text('seen')]);
      final gateway = HarnessModelGateway(modelClient: client);
      final image = MessageImage.fromBytes(const [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        1,
        2,
        3,
      ], name: 'screen.png');
      final prompt = makePrompt(
        messages: [
          Message(
            id: 'm-image',
            role: MessageRole.user,
            content: 'What is shown in this screenshot?',
            images: [image],
          ),
        ],
      );

      final events = await gateway.stream(prompt, null).toList();

      expect(events.last, isA<ModelCompleted>());
      final request = client.requests.single;
      final blocks = request.messages.single.content
          .whereType<harness.ImageBlock>()
          .toList();
      expect(blocks, hasLength(1));
      expect(blocks.single.mediaType, 'image/png');
      expect(blocks.single.bytes, orderedEquals(image.bytes));
      expect(request.messages.single.text, contains('What is shown'));
    });

    test(
      'forwards images returned by a code tool to the next model turn',
      () async {
        final image = MessageImage.fromBytes(const [
          0xFF,
          0xD8,
          0xFF,
          0xE0,
          1,
          2,
          3,
        ], name: 'tool.jpg');
        final client = FakeModelClient([
          FakeTurn.tools([const FakeToolCall('call-image', 'view_image', {})]),
          FakeTurn.text('The image contains a red square.'),
        ]);
        final gateway = HarnessModelGateway(
          modelClient: client,
          codeTools: [_ImageReturningTool(image)],
        );

        final events = await gateway.stream(makePrompt(), null).toList();

        expect(client.requests, hasLength(2));
        final results = client.requests[1].messages
            .expand(
              (message) => message.content.whereType<harness.ToolResultBlock>(),
            )
            .toList();
        expect(results, hasLength(1));
        expect(results.single.text, contains('image metadata'));
        final blocks = results.single.content
            .whereType<harness.ImageBlock>()
            .toList();
        expect(blocks, hasLength(1));
        expect(blocks.single.mediaType, 'image/jpeg');
        expect(blocks.single.bytes, orderedEquals(image.bytes));
        expect(
          events.whereType<ModelToolCallFinished>().single.failed,
          isFalse,
        );
        final finished = events.whereType<ModelToolCallFinished>().single;
        expect(finished.images, hasLength(1));
        expect(finished.images.single.bytes, orderedEquals(image.bytes));
        expect(events.last, isA<ModelCompleted>());
      },
    );

    test('forwards a real approved browser screenshot image to the next model turn', () async {
      if (resolveBrowserExecutable() == null) return;
      final workspace = Directory.systemTemp.createTempSync(
        'slh-gateway-browser-shot-',
      );
      addTearDown(() {
        if (workspace.existsSync()) workspace.deleteSync(recursive: true);
      });
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          '<!doctype html><html><head><title>Gateway shot</title></head>'
          '<body><button id="inc" '
          'onclick="document.getElementById(\'out\').textContent=\'clicked\'">'
          'Increment</button><p id="out">idle</p></body></html>',
        );
        await request.response.close();
      });
      final broker = SlhInputApprovalBroker();
      var approvals = 0;
      broker.setHandler((request, cancel) async {
        approvals++;
        return const SlhInputApprovalDecision.approved();
      });
      final tools = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
      );
      final client = FakeModelClient([
        FakeTurn.tools([
          FakeToolCall('call-browser-shot', 'browser_interact', {
            'url': 'http://127.0.0.1:${server.port}/',
            'actions': [
              {'type': 'click', 'selector': '#inc'},
            ],
            'screenshot': true,
          }),
        ]),
        FakeTurn.text('I received the screenshot.'),
      ]);
      final gateway = HarnessModelGateway(
        modelClient: client,
        codeTools: tools,
      );
      final events = await gateway.stream(makePrompt(), null).toList();
      expect(events.last, isA<ModelCompleted>());
      expect(approvals, 1);
      expect(client.requests, hasLength(2));
      final results = client.requests[1].messages
          .expand(
            (message) => message.content.whereType<harness.ToolResultBlock>(),
          )
          .toList();
      expect(results, hasLength(1));
      expect(results.single.text, contains('screenshot sha256:'));
      final blocks = results.single.content
          .whereType<harness.ImageBlock>()
          .toList();
      expect(blocks, hasLength(1));
      expect(blocks.single.mediaType, 'image/png');
      final imageBytes = blocks.single.bytes!;
      expect(imageBytes.take(8).toList(), [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
      final match = RegExp(
        r'^screenshot: (.+)$',
        multiLine: true,
      ).firstMatch(results.single.text);
      final artifact = File(match!.group(1)!.trim());
      addTearDown(() {
        if (artifact.existsSync()) artifact.deleteSync();
      });
      expect(artifact.readAsBytesSync(), orderedEquals(imageBytes));
      final finished = events.whereType<ModelToolCallFinished>().single;
      expect(finished.failed, isFalse);
      expect(finished.images, hasLength(1));
      expect(finished.images.single.bytes, orderedEquals(imageBytes));
    }, timeout: const Timeout(Duration(seconds: 120)));

    test(
      'redacts controlled-input fill text and desktop value from call details',
      () async {
        final client = FakeModelClient([
          FakeTurn.tools([
            const FakeToolCall('call-browser', 'browser_interact', {
              'url': 'http://127.0.0.1/',
              'actions': [
                {'type': 'click', 'selector': '#go'},
                {'type': 'fill', 'selector': '#name', 'text': 's3cret'},
              ],
            }),
            const FakeToolCall('call-desktop', 'desktop_interact', {
              'hwnd': 123,
              'name': 'Name',
              'action': 'set_value',
              'value': 's3cret',
            }),
          ]),
          FakeTurn.text('done'),
        ]);
        final gateway = HarnessModelGateway(
          modelClient: client,
          codeTools: [
            _StubInputTool('browser_interact'),
            _StubInputTool('desktop_interact'),
          ],
        );
        final events = await gateway.stream(makePrompt(), null).toList();
        final started = events.whereType<ModelToolCallStarted>().toList();
        expect(started, hasLength(2));
        expect(started[0].detail, contains('"text":"<redacted: 6 chars>"'));
        expect(started[0].detail, contains('"selector":"#go"'));
        expect(started[0].detail, isNot(contains('s3cret')));
        expect(started[1].detail, contains('"value":"<redacted: 6 chars>"'));
        expect(started[1].detail, isNot(contains('s3cret')));
        expect(events.last, isA<ModelCompleted>());
      },
    );
  });
}

final class _StubInputTool implements SlhAgentTool {
  _StubInputTool(this.specName);

  final String specName;

  @override
  SlhToolSpec get spec => SlhToolSpec(
    name: specName,
    description: 'Stub controlled-input tool for detail-redaction tests.',
    readOnly: false,
    inputSchema: const {'type': 'object'},
  );

  @override
  Future<SlhToolResult> call(Map<String, Object?> input) async =>
      const SlhToolResult(text: 'stub result');
}

final class _ImageReturningTool implements SlhAgentTool {
  _ImageReturningTool(this.image);

  final MessageImage image;

  @override
  SlhToolSpec get spec => const SlhToolSpec(
    name: 'view_image',
    description: 'Return one image for the model to inspect.',
    inputSchema: {'type': 'object', 'additionalProperties': false},
  );

  @override
  Future<SlhToolResult> call(Map<String, Object?> input) async =>
      SlhToolResult(text: 'image metadata', images: [image]);
}

final class _LongResultTool implements SlhAgentTool {
  _LongResultTool(this.text);

  final String text;

  @override
  SlhToolSpec get spec => const SlhToolSpec(
    name: 'long_tool',
    description: 'Return a long text result for truncation tests.',
    inputSchema: {'type': 'object', 'additionalProperties': false},
  );

  @override
  Future<SlhToolResult> call(Map<String, Object?> input) async =>
      SlhToolResult(text: text);
}

final class _ThinkingModelClient implements harness.ModelClient {
  @override
  String get id => 'scripted-thinking-client';

  @override
  harness.ModelCapabilities get capabilities =>
      const harness.ModelCapabilities();

  @override
  Stream<harness.ModelStreamEvent> stream(
    harness.ModelRequest request, {
    harness.CancelToken? cancel,
  }) async* {
    yield const harness.ThinkingDeltaEvent('private reasoning');
    yield const harness.ThinkingCompleteEvent(
      'private reasoning',
      signature: 'sig',
    );
    yield const harness.TextDeltaEvent('Visible answer');
    yield const harness.UsageReport(
      harness.Usage(inputTokens: 9, outputTokens: 4),
    );
    yield const harness.MessageStop(harness.ModelStopReason.endTurn);
  }

  @override
  Future<void> close() async {}
}
