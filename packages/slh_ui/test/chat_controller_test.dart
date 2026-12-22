import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

import 'support/chat_fakes.dart';

ProviderContainer _container(ChatConnection connection) {
  final container = ProviderContainer(
    overrides: [chatConnectionProvider.overrideWithValue(connection)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test(
    'sends image-only turns and keeps images in later prompt history',
    () async {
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
      final gateway = ScriptedGateway([
        [
          ModelTextDelta('The screenshot shows an error.'),
          ModelCompleted(
            finishReason: FinishReason.stop,
            usage: reportedUsage(),
          ),
        ],
        [
          ModelTextDelta('Still visible.'),
          ModelCompleted(finishReason: FinishReason.stop),
        ],
      ]);
      final assembler = FakePromptAssembler();
      final container = _container(
        testConnection(gateway, assembler: assembler, visionEnabled: true),
      );
      final notifier = container.read(chatControllerProvider.notifier);

      await notifier.send('', images: [image]);
      var state = container.read(chatControllerProvider);
      expect(state.entries.first.text, '');
      expect(state.entries.first.images, [image]);
      expect(
        state.entries.last.status,
        ChatEntryStatus.complete,
        reason:
            '${state.entries.last.errorCode}: '
            '${state.entries.last.errorMessage}',
      );
      expect(gateway.prompts.single.messages.single.images, [image]);
      expect(chatSessionTitle(state.entries), '图片消息');
      expect(
        state.lastComposition!.historyTokens,
        greaterThanOrEqualTo(MessageImage.estimatedTokens),
      );

      await notifier.send('Describe it again.');
      state = container.read(chatControllerProvider);
      expect(gateway.prompts, hasLength(2));
      expect(gateway.prompts.last.messages, hasLength(3));
      expect(gateway.prompts.last.messages.first.images, [image]);
      expect(assembler.histories.last.first.images, [image]);
      expect(chatSessionTitle(state.entries), '图片消息');
    },
  );

  test(
    'keeps host-only tool images out of later outgoing prompt history',
    () async {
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
      ], name: 'tool-shot.png');
      final gateway = ScriptedGateway([
        [
          const ModelToolCallStarted(
            toolCallId: 'call-shot',
            name: 'browser_interact',
            label: '受控浏览器输入',
            detail: '{"screenshot":true}',
          ),
          ModelToolCallFinished(
            toolCallId: 'call-shot',
            failed: false,
            output: 'screenshot returned',
            images: [image],
          ),
          ModelTextDelta('I received the tool image.'),
          ModelCompleted(finishReason: FinishReason.stop),
        ],
        [
          ModelTextDelta('Second answer.'),
          ModelCompleted(finishReason: FinishReason.stop),
        ],
      ]);
      final assembler = FakePromptAssembler();
      final container = _container(
        testConnection(gateway, assembler: assembler, visionEnabled: true),
      );
      final notifier = container.read(chatControllerProvider.notifier);

      await notifier.send('show the tool screenshot');
      var state = container.read(chatControllerProvider);
      expect(state.entries.last.toolCalls.single.images, [image]);
      expect(gateway.prompts.single.messages.expand((m) => m.images), isEmpty);

      await notifier.send('follow up without resending it');
      state = container.read(chatControllerProvider);
      expect(gateway.prompts, hasLength(2));
      expect(gateway.prompts.last.messages, hasLength(3));
      for (final message in gateway.prompts.last.messages) {
        expect(message.images, isEmpty);
        expect(message.isTool, isFalse);
      }
      expect(assembler.histories.last.expand((m) => m.images), isEmpty);
      final assistant = state.entries.singleWhere(
        (entry) => entry.toolCalls.isNotEmpty,
      );
      expect(assistant.toolCalls.single.images, [image]);
    },
  );

  test(
    'streams, commits a completed turn, and reuses it in the next prompt',
    () async {
      final gateway = ScriptedGateway([
        [
          ModelTextDelta('Hel'),
          ModelTextDelta('lo'),
          ModelCompleted(
            finishReason: FinishReason.stop,
            usage: reportedUsage(),
          ),
        ],
        [
          ModelTextDelta('Second answer'),
          ModelCompleted(finishReason: FinishReason.stop),
        ],
      ]);
      final assembler = FakePromptAssembler();
      final container = _container(
        testConnection(gateway, assembler: assembler),
      );
      final notifier = container.read(chatControllerProvider.notifier);

      await notifier.send('first question');
      var state = container.read(chatControllerProvider);
      expect(state.entries, hasLength(2));
      expect(state.entries.first.text, 'first question');
      expect(state.entries.last.text, 'Hello');
      expect(state.entries.last.status, ChatEntryStatus.complete);
      expect(state.lastUsage, reportedUsage());
      expect(state.lastPromptEstimate, TokenCount.localEstimate(12));
      expect(state.isStreaming, isFalse);

      await notifier.send('second question');
      state = container.read(chatControllerProvider);
      expect(gateway.prompts, hasLength(2));
      expect(gateway.prompts[1].messages.map((message) => message.content), [
        'first question',
        'Hello',
        'second question',
      ]);
      expect(assembler.histories[1].map((message) => message.id), [
        'u-1',
        'a-2',
        'u-3',
      ]);
      expect(state.lastUsage, isNull);
    },
  );

  test(
    'surfaces a failed stream without committing it to future context',
    () async {
      final gateway = ScriptedGateway([
        [ModelFailed(message: 'upstream exploded', code: 'provider')],
      ]);
      final assembler = FakePromptAssembler();
      final container = _container(
        testConnection(gateway, assembler: assembler),
      );
      final notifier = container.read(chatControllerProvider.notifier);

      await notifier.send('will fail');
      final state = container.read(chatControllerProvider);

      expect(state.entries.last.status, ChatEntryStatus.failed);
      expect(state.entries.last.errorCode, 'provider');
      expect(state.entries.last.errorMessage, 'upstream exploded');
      expect(state.lastUsage, isNull);
      expect(state.isStreaming, isFalse);
      await notifier.send('try again');
      expect(gateway.prompts.last.messages.map((message) => message.content), [
        'try again',
      ]);
    },
  );

  test('does not call the gateway when prompt assembly fails', () async {
    final gateway = ScriptedGateway([]);
    final container = _container(
      testConnection(
        gateway,
        assembler: FakePromptAssembler(
          failure: StateError('Prompt exceeds the local budget.'),
        ),
      ),
    );
    final notifier = container.read(chatControllerProvider.notifier);

    await notifier.send('too large');
    final state = container.read(chatControllerProvider);

    expect(gateway.prompts, isEmpty);
    expect(state.entries.last.status, ChatEntryStatus.failed);
    expect(state.entries.last.errorCode, 'prompt_error');
    expect(state.entries.last.errorMessage, 'Prompt exceeds the local budget.');
    expect(state.isStreaming, isFalse);
  });

  test('cancels an active stream and marks it not committed', () async {
    final gateway = ControllableGateway();
    addTearDown(gateway.closeAll);
    final container = _container(testConnection(gateway));
    final notifier = container.read(chatControllerProvider.notifier);

    final pending = notifier.send('stop this');
    await Future<void>.delayed(Duration.zero);
    gateway.latest.add(ModelTextDelta('partial'));
    await Future<void>.delayed(Duration.zero);
    notifier.cancelActive();
    await pending;
    final state = container.read(chatControllerProvider);

    expect(state.isStreaming, isFalse);
    expect(state.entries.last.text, 'partial');
    expect(state.entries.last.status, ChatEntryStatus.cancelled);
    expect(state.lastUsage, isNull);
    expect(gateway.cancels.single?.isCancelled, isTrue);
  });

  test(
    'tracks real subagent lifecycle separately from assistant text',
    () async {
      final gateway = ScriptedGateway([
        [
          const ModelSubagentStarted(taskId: 'c1', label: 'check the budget'),
          const ModelSubagentProgress(taskId: 'c1', message: 'reading limits'),
          const ModelSubagentFinished(
            taskId: 'c1',
            failed: false,
            resultSummary: 'found three facts',
          ),
          ModelTextDelta('Final synthesis'),
          ModelCompleted(
            finishReason: FinishReason.stop,
            usage: reportedUsage(prompt: 80, completion: 20, cached: 12),
          ),
        ],
      ]);
      final container = _container(
        testConnection(gateway, subagentsEnabled: true),
      );

      await container.read(chatControllerProvider.notifier).send('delegate');
      final state = container.read(chatControllerProvider);

      expect(state.subagents, hasLength(1));
      expect(state.subagents.single.label, 'check the budget');
      expect(state.subagents.single.status, ChatSubagentStatus.completed);
      expect(state.subagents.single.progress, 'reading limits');
      expect(state.subagents.single.summary, 'found three facts');
      expect(state.entries.last.text, 'Final synthesis');
      expect(state.runningSubagentCount, 0);
      expect(state.lastUsage?.promptTokens, TokenCount.providerReported(80));
      expect(
        state.lastUsage?.cachedPromptTokens,
        TokenCount.providerReported(12),
      );
    },
  );

  test(
    'starting a new session clears messages, usage, and subagents',
    () async {
      final gateway = ScriptedGateway([
        [
          const ModelSubagentStarted(taskId: 'c1', label: 'one task'),
          const ModelSubagentFinished(taskId: 'c1', failed: false),
          ModelTextDelta('answer'),
          ModelCompleted(
            finishReason: FinishReason.stop,
            usage: reportedUsage(),
          ),
        ],
      ]);
      final container = _container(
        testConnection(gateway, subagentsEnabled: true),
      );
      final notifier = container.read(chatControllerProvider.notifier);
      await notifier.send('question');
      expect(container.read(chatControllerProvider).entries, isNotEmpty);

      notifier.startNewSession();
      final state = container.read(chatControllerProvider);
      expect(state.entries, isEmpty);
      expect(state.subagents, isEmpty);
      expect(state.lastUsage, isNull);
      expect(state.lastPromptEstimate, isNull);
      expect(state.isStreaming, isFalse);
    },
  );

  test(
    'measures live estimated speed and provider-based cumulative average',
    () async {
      final gateway = ControllableGateway();
      addTearDown(gateway.closeAll);
      var now = DateTime(2026, 1, 1, 12);
      final container = ProviderContainer(
        overrides: [
          chatConnectionProvider.overrideWithValue(testConnection(gateway)),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(chatControllerProvider.notifier);

      final pending = notifier.send('measure speed');
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(chatControllerProvider).liveOutputTokensPerSecond,
        isNull,
      );

      now = now.add(const Duration(seconds: 2));
      gateway.latest.add(ModelTextDelta('abcd'));
      await Future<void>.delayed(Duration.zero);
      var state = container.read(chatControllerProvider);
      expect(state.liveOutputTokenEstimate, 4);
      expect(state.liveOutputTokensPerSecond, 4 / 2);

      now = now.add(const Duration(seconds: 2));
      gateway.latest.add(ModelTextDelta('efgh'));
      await Future<void>.delayed(Duration.zero);
      state = container.read(chatControllerProvider);
      expect(state.liveOutputTokenEstimate, 8);
      expect(state.liveOutputTokensPerSecond, 8 / 4);
      expect(state.averageOutputTokensPerSecond, isNull);

      now = now.add(const Duration(seconds: 2));
      gateway.latest.add(
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: reportedUsage(prompt: 100, completion: 12),
        ),
      );
      await gateway.latest.close();
      await pending;

      state = container.read(chatControllerProvider);
      final entry = state.entries.last;
      expect(entry.elapsed, const Duration(seconds: 6));
      expect(entry.timeToFirstToken, const Duration(seconds: 2));
      expect(state.liveOutputTokensPerSecond, isNull);
      expect(state.liveOutputTokenEstimate, isNull);
      expect(state.averageOutputTokensPerSecond, 12 / 6);
      expect(
        state.lastUsage?.completionTokens,
        TokenCount.providerReported(12),
      );
    },
  );

  test(
    'keeps provider thinking and tool calls separate from visible text',
    () async {
      final gateway = ScriptedGateway([
        [
          ModelThinkingDelta('Plan the check. '),
          ModelThinkingDelta('Then answer briefly.'),
          const ModelToolCallStarted(
            toolCallId: 'call-1',
            name: 'delegate_task',
            label: 'Inspect the budget rule',
            detail: 'Inspect the budget rule and return three facts.',
          ),
          const ModelToolCallFinished(
            toolCallId: 'call-1',
            failed: false,
            output: 'Three facts.',
          ),
          ModelTextDelta('Visible answer.'),
          ModelCompleted(
            finishReason: FinishReason.stop,
            usage: reportedUsage(prompt: 80, completion: 20),
          ),
        ],
      ]);
      final container = _container(
        testConnection(gateway, thinkingEnabled: true),
      );

      await container.read(chatControllerProvider.notifier).send('inspect');
      final state = container.read(chatControllerProvider);
      final entry = state.entries.last;

      expect(entry.text, 'Visible answer.');
      expect(entry.thinking, 'Plan the check. Then answer briefly.');
      expect(entry.toolCalls, hasLength(1));
      expect(entry.toolCalls.single.name, 'delegate_task');
      expect(entry.toolCalls.single.status, ChatToolCallStatus.completed);
      expect(
        entry.toolCalls.single.detail,
        'Inspect the budget rule and return three facts.',
      );
      expect(entry.toolCalls.single.output, 'Three facts.');
      expect(entry.elapsed, isNotNull);
    },
  );

  test('applies real context decisions before assembly, records composition and rebuilds on settings change', () async {
    final gateway = ScriptedGateway([
      [
        ModelTextDelta('first answer'),
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: reportedUsage(prompt: 44, completion: 19),
        ),
      ],
      [
        ModelTextDelta('second answer'),
        ModelCompleted(finishReason: FinishReason.stop),
      ],
      [
        ModelTextDelta('third answer'),
        ModelCompleted(finishReason: FinishReason.stop),
      ],
    ]);
    final assembler = FakePromptAssembler();
    final managers = <_RecordingContextManager>[];
    final factoryConfigs = <ContextStrategyConfig>[];
    final applied = <ContextStrategyConfig>[];
    final initial = const ContextStrategyConfig(
      rollingSummaryEnabled: true,
      summaryThresholdRatio: 0.75,
      keepRecentMessages: 2,
    );
    final container = _container(
      testConnection(
        gateway,
        assembler: assembler,
        strategyConfig: initial,
        applyStrategyConfig: applied.add,
        contextManagerFactory: (config) {
          factoryConfigs.add(config);
          final manager = _RecordingContextManager();
          managers.add(manager);
          return manager;
        },
      ),
    );
    final notifier = container.read(chatControllerProvider.notifier);

    await notifier.send('one');
    var state = container.read(chatControllerProvider);
    expect(managers, hasLength(1));
    expect(factoryConfigs.single, initial);
    expect(managers.single.histories.single.map((m) => m.id), ['u-1']);
    expect(managers.single.usages.single.promptTokens, TokenCount.zero);
    expect(state.lastCompression?.wasCompressed, isFalse);
    expect(state.lastComposition, isNotNull);
    expect(state.lastComposition!.stablePrefixTokens, greaterThan(0));
    expect(state.lastComposition!.historyTokens, greaterThan(0));
    expect(state.lastComposition!.totalTokens, state.lastPromptEstimate!.value);

    await notifier.send('two');
    state = container.read(chatControllerProvider);
    expect(
      managers.single.usages[1].promptTokens,
      TokenCount.providerReported(44),
    );
    expect(managers.single.histories[1].map((m) => m.id), [
      'u-1',
      'a-2',
      'u-3',
    ]);
    expect(state.lastCompression?.wasCompressed, isTrue);
    expect(state.lastCompression?.beforeTokens.value, 120);
    expect(state.lastCompression?.afterTokens.value, 30);
    expect(state.lastCompression?.tokenDelta, 90);
    expect(assembler.histories.last.map((m) => m.id), ['summary-1', 'u-3']);
    expect(state.lastComposition!.summaryTokens, greaterThan(0));
    expect(state.entries, hasLength(4));

    final changed = state.strategyConfig.copyWith(
      summaryThresholdRatio: 0.65,
      keepRecentMessages: 4,
    );
    notifier.updateStrategyConfig(changed);
    state = container.read(chatControllerProvider);
    expect(applied.single, changed);
    expect(state.strategyConfig, changed);
    expect(state.lastCompression, isNull);

    await notifier.send('three');
    expect(managers, hasLength(2));
    expect(factoryConfigs.last, changed);
    expect(managers.last.histories.single.map((m) => m.id), [
      'summary-1',
      'u-3',
      'a-4',
      'u-5',
    ]);
  });

  test(
    'waits for explicit UI input approval before completing the tool call',
    () async {
      final broker = SlhInputApprovalBroker();
      final gateway = ApprovalGateway(broker);
      final container = _container(
        testConnection(gateway, inputApprovalBroker: broker),
      );
      final notifier = container.read(chatControllerProvider.notifier);
      final turn = notifier.send('click the button');
      await _waitForPendingApproval(container);
      var state = container.read(chatControllerProvider);
      expect(state.isStreaming, isTrue);
      expect(state.pendingInputApproval?.toolName, 'browser_interact');
      expect(state.pendingInputApproval?.target, 'http://127.0.0.1/test');
      expect(state.pendingInputApproval?.actions, [
        'click selector="#go"',
        'one approval for this plan',
      ]);
      expect(gateway.decisions, isEmpty);
      notifier.respondInputApproval(true);
      await turn;
      state = container.read(chatControllerProvider);
      expect(gateway.decisions.single.approved, isTrue);
      expect(state.pendingInputApproval, isNull);
      expect(state.entries.last.status, ChatEntryStatus.complete);
      expect(state.entries.last.text, 'approved done');
      expect(state.isStreaming, isFalse);
      expect(broker.hasHandler, isFalse);
    },
  );

  test(
    'user denial settles the tool as failed and clears the approval state',
    () async {
      final broker = SlhInputApprovalBroker();
      final gateway = ApprovalGateway(broker);
      final container = _container(
        testConnection(gateway, inputApprovalBroker: broker),
      );
      final notifier = container.read(chatControllerProvider.notifier);
      final turn = notifier.send('click the button');
      await _waitForPendingApproval(container);
      notifier.respondInputApproval(false);
      await turn;
      final state = container.read(chatControllerProvider);
      expect(gateway.decisions.single.approved, isFalse);
      expect(gateway.decisions.single.reason, 'denied by user');
      expect(state.pendingInputApproval, isNull);
      expect(state.entries.last.status, ChatEntryStatus.complete);
      expect(state.entries.last.text, 'denied done');
      expect(
        state.entries.last.toolCalls.single.status,
        ChatToolCallStatus.failed,
      );
      expect(broker.hasHandler, isFalse);
    },
  );

  test(
    'cancelling while approval is pending denies input and clears the panel',
    () async {
      final broker = SlhInputApprovalBroker();
      final gateway = ApprovalGateway(broker);
      final container = _container(
        testConnection(gateway, inputApprovalBroker: broker),
      );
      final notifier = container.read(chatControllerProvider.notifier);
      final turn = notifier.send('click the button');
      await _waitForPendingApproval(container);
      notifier.cancelActive();
      await turn;
      final state = container.read(chatControllerProvider);
      expect(gateway.decisions.single.approved, isFalse);
      expect(gateway.decisions.single.reason, 'cancelled');
      expect(state.pendingInputApproval, isNull);
      expect(state.entries.last.status, ChatEntryStatus.cancelled);
      expect(state.isStreaming, isFalse);
      expect(broker.hasHandler, isFalse);
    },
  );

  test(
    'starting a new session while approval is pending denies input',
    () async {
      final broker = SlhInputApprovalBroker();
      final gateway = ApprovalGateway(broker);
      final container = _container(
        testConnection(gateway, inputApprovalBroker: broker),
      );
      final notifier = container.read(chatControllerProvider.notifier);
      final turn = notifier.send('click the button');
      await _waitForPendingApproval(container);
      notifier.startNewSession();
      await turn;
      final state = container.read(chatControllerProvider);
      expect(gateway.decisions.single.approved, isFalse);
      expect(gateway.decisions.single.reason, 'cancelled');
      expect(state.pendingInputApproval, isNull);
      expect(state.entries, isEmpty);
      expect(state.isStreaming, isFalse);
      expect(broker.hasHandler, isFalse);
    },
  );

  test(
    'starting a new session denies a pending approval that has no cancel token',
    () async {
      final broker = SlhInputApprovalBroker();
      final gateway = ApprovalGateway(broker, forwardCancel: false);
      final container = _container(
        testConnection(gateway, inputApprovalBroker: broker),
      );
      final notifier = container.read(chatControllerProvider.notifier);
      final turn = notifier.send('click the button');
      await _waitForPendingApproval(container);
      notifier.startNewSession();
      await turn;
      final state = container.read(chatControllerProvider);
      expect(gateway.decisions.single.approved, isFalse);
      expect(gateway.decisions.single.reason, 'new_session');
      expect(state.pendingInputApproval, isNull);
      expect(state.entries, isEmpty);
      expect(state.isStreaming, isFalse);
      expect(broker.hasHandler, isFalse);
    },
  );

  test(
    'a new session can request approval immediately after settling one',
    () async {
      final broker = SlhInputApprovalBroker();
      final gateway = ApprovalGateway(broker, forwardCancel: false);
      final container = _container(
        testConnection(gateway, inputApprovalBroker: broker),
      );
      final notifier = container.read(chatControllerProvider.notifier);
      final oldTurn = notifier.send('first');
      await _waitForPendingApproval(container);
      notifier.startNewSession();
      await Future<void>.delayed(Duration.zero);
      final nextTurn = notifier.send('second');
      await _waitForPendingApproval(container);
      expect(
        container.read(chatControllerProvider).pendingInputApproval,
        isNotNull,
      );
      notifier.respondInputApproval(true);
      await Future.wait([oldTurn, nextTurn]);
      final state = container.read(chatControllerProvider);
      expect(gateway.decisions, hasLength(2));
      expect(gateway.decisions[0].approved, isFalse);
      expect(gateway.decisions[0].reason, 'new_session');
      expect(gateway.decisions[1].approved, isTrue);
      expect(state.pendingInputApproval, isNull);
      expect(state.isStreaming, isFalse);
      expect(state.entries.last.status, ChatEntryStatus.complete);
      expect(broker.hasHandler, isFalse);
    },
  );

  test(
    'session approval for an MCP tool skips repeat prompts until reset',
    () async {
      final broker = SlhInputApprovalBroker();
      final gateway = _McpApprovalGateway(
        broker,
        targets: const ['Browser MCP / browser', 'Browser MCP / browser'],
      );
      final container = _container(
        testConnection(gateway, inputApprovalBroker: broker),
      );
      final notifier = container.read(chatControllerProvider.notifier);
      final first = notifier.send('search news');
      await _waitForPendingApproval(container);
      notifier.respondInputApproval(true, rememberForSession: true);
      await first;
      expect(gateway.decisions.map((decision) => decision.approved), [
        true,
        true,
      ]);
      expect(
        container.read(chatControllerProvider).entries.last.text,
        'mcp approved twice',
      );
      expect(
        container.read(chatControllerProvider).pendingInputApproval,
        isNull,
      );

      gateway.targets = const ['Browser MCP / browser'];
      notifier.startNewSession();
      final second = notifier.send('new session');
      await _waitForPendingApproval(container);
      expect(gateway.decisions, hasLength(2));
      notifier.respondInputApproval(false);
      await second;
      expect(gateway.decisions.last.approved, isFalse);
    },
  );

  test('session approval for an MCP server covers its other tools', () async {
    final broker = SlhInputApprovalBroker();
    final gateway = _McpApprovalGateway(
      broker,
      targets: const ['Browser MCP / browser', 'Browser MCP / another_tool'],
    );
    final container = _container(
      testConnection(gateway, inputApprovalBroker: broker),
    );
    final notifier = container.read(chatControllerProvider.notifier);
    final turn = notifier.send('use any browser mcp tool');
    await _waitForPendingApproval(container);
    notifier.respondInputApproval(true, rememberMcpServer: true);
    await turn;
    expect(gateway.decisions.map((decision) => decision.approved), [
      true,
      true,
    ]);
    expect(broker.hasHandler, isFalse);
  });
}

final class _McpApprovalGateway implements ModelGateway {
  _McpApprovalGateway(this.broker, {required this.targets});

  final SlhInputApprovalBroker broker;
  List<String> targets;
  final List<SlhInputApprovalDecision> decisions = [];

  @override
  TokenCount countTokens(String text) => TokenCount.localEstimate(text.length);

  @override
  Stream<ModelEvent> stream(
    AssembledPrompt prompt,
    CancelToken? cancel,
  ) async* {
    for (final target in targets) {
      final decision = await broker.request(
        SlhInputApprovalRequest(
          toolName: 'mcp_call',
          target: target,
          actions: const ['call local Browser MCP tool'],
        ),
        cancel: cancel,
      );
      decisions.add(decision);
      if (!decision.approved) {
        yield ModelTextDelta('mcp denied');
        yield const ModelCompleted(finishReason: FinishReason.stop);
        return;
      }
    }
    yield ModelTextDelta('mcp approved twice');
    yield const ModelCompleted(finishReason: FinishReason.stop);
  }
}

Future<void> _waitForPendingApproval(ProviderContainer container) async {
  for (var attempt = 0; attempt < 200; attempt++) {
    if (container.read(chatControllerProvider).pendingInputApproval != null) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  fail('Input approval request was not published.');
}

final class _RecordingContextManager implements ContextManager {
  final histories = <List<Message>>[];
  final usages = <Usage>[];

  @override
  Future<CompressionResult> maybeCompress(
    List<Message> history,
    Usage usage,
  ) async {
    histories.add(List<Message>.of(history));
    usages.add(usage);
    if (history.length < 3) {
      return CompressionResult(
        messages: history,
        wasCompressed: false,
        beforeTokens: TokenCount.localEstimate(120),
        afterTokens: TokenCount.localEstimate(120),
      );
    }
    final last = history.last;
    return CompressionResult(
      messages: [
        Message(
          id: 'summary-1',
          role: MessageRole.user,
          content: '[Summary of the earlier conversation]\nShort.',
        ),
        last,
      ],
      wasCompressed: true,
      beforeTokens: TokenCount.localEstimate(120),
      afterTokens: TokenCount.localEstimate(30),
    );
  }
}
