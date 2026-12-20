import 'dart:async';

import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

final class FakePromptAssembler implements PromptAssembler {
  FakePromptAssembler({this.failure});

  final Object? failure;
  final List<List<Message>> histories = [];

  @override
  AssembledPrompt assemble(SessionState session, Budget budget) {
    histories.add(List<Message>.of(session.history));
    final error = failure;
    if (error != null) {
      throw error;
    }
    final imageTokens = session.history.fold<int>(
      0,
      (sum, message) =>
          sum + message.images.length * MessageImage.estimatedTokens,
    );
    return AssembledPrompt(
      stablePrefix: 'You are a test assistant.',
      messages: session.history,
      budget: budget,
      promptTokens: TokenCount.localEstimate(
        4 + session.history.length * 8 + imageTokens,
      ),
    );
  }
}

Usage reportedUsage({int prompt = 44, int completion = 19, int? cached}) {
  return Usage(
    promptTokens: TokenCount.providerReported(prompt),
    completionTokens: TokenCount.providerReported(completion),
    cachedPromptTokens: cached == null
        ? null
        : TokenCount.providerReported(cached),
  );
}

ChatConnection testConnection(
  ModelGateway gateway, {
  PromptAssembler? assembler,
  bool subagentsEnabled = false,
  bool thinkingEnabled = false,
  bool visionEnabled = false,
  ContextStrategyConfig strategyConfig = const ContextStrategyConfig(),
  ContextManager Function(ContextStrategyConfig config)? contextManagerFactory,
  void Function(ContextStrategyConfig config)? applyStrategyConfig,
  SlhInputApprovalBroker? inputApprovalBroker,
}) {
  return ChatConnection(
    gateway: gateway,
    promptAssembler: assembler ?? FakePromptAssembler(),
    budget: Budget(contextWindow: 4096, maxOutputTokens: 512),
    providerLabel: 'Test · Responses',
    modelName: 'test-model',
    destinationLabel: 'test.local/v1',
    subagentsEnabled: subagentsEnabled,
    thinkingEnabled: thinkingEnabled,
    visionEnabled: visionEnabled,
    strategyConfig: strategyConfig,
    contextManagerFactory: contextManagerFactory,
    applyStrategyConfig: applyStrategyConfig,
    inputApprovalBroker: inputApprovalBroker,
  );
}

/// Returns pre-scripted event lists in call order.
final class ScriptedGateway implements ModelGateway {
  ScriptedGateway(List<List<ModelEvent>> turns)
    : _turns = [for (final turn in turns) List<ModelEvent>.of(turn)];

  final List<List<ModelEvent>> _turns;
  final List<AssembledPrompt> prompts = [];
  final List<CancelToken?> cancels = [];

  @override
  TokenCount countTokens(String text) => TokenCount.localEstimate(text.length);

  @override
  Stream<ModelEvent> stream(AssembledPrompt prompt, CancelToken? cancel) {
    prompts.add(prompt);
    cancels.add(cancel);
    final events = _turns.isEmpty
        ? const [ModelCompleted(finishReason: FinishReason.stop)]
        : _turns.removeAt(0);
    return Stream<ModelEvent>.fromIterable(events);
  }
}

/// Lets a widget test push one delta/lifecycle event at a time. Cancelling the
/// supplied token produces a real ModelCancelled terminal event.
final class ControllableGateway implements ModelGateway {
  final List<AssembledPrompt> prompts = [];
  final List<StreamController<ModelEvent>> controllers = [];
  final List<CancelToken?> cancels = [];

  @override
  TokenCount countTokens(String text) => TokenCount.localEstimate(text.length);

  @override
  Stream<ModelEvent> stream(AssembledPrompt prompt, CancelToken? cancel) {
    final controller = StreamController<ModelEvent>();
    prompts.add(prompt);
    controllers.add(controller);
    cancels.add(cancel);
    cancel?.addListener(() {
      if (!controller.isClosed) {
        controller.add(const ModelCancelled(reason: 'test cancel'));
        unawaited(controller.close());
      }
    });
    return controller.stream;
  }

  StreamController<ModelEvent> get latest => controllers.last;

  Future<void> closeAll() async {
    for (final controller in controllers) {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
  }
}

/// Requests one controlled-input approval through the injected broker.
final class ApprovalGateway implements ModelGateway {
  ApprovalGateway(this.broker, {this.forwardCancel = true});

  final SlhInputApprovalBroker broker;
  final bool forwardCancel;
  final List<SlhInputApprovalDecision> decisions = [];
  final List<AssembledPrompt> prompts = [];

  @override
  TokenCount countTokens(String text) => TokenCount.localEstimate(text.length);

  @override
  Stream<ModelEvent> stream(
    AssembledPrompt prompt,
    CancelToken? cancel,
  ) async* {
    prompts.add(prompt);
    final decision = await broker.request(
      SlhInputApprovalRequest(
        toolName: 'browser_interact',
        target: 'http://127.0.0.1/test',
        actions: const ['click selector="#go"', 'one approval for this plan'],
      ),
      cancel: forwardCancel ? cancel : null,
    );
    decisions.add(decision);
    yield const ModelToolCallStarted(
      toolCallId: 'call-input-1',
      name: 'browser_interact',
      label: '受控浏览器输入',
      detail: '{"url":"http://127.0.0.1/test"}',
    );
    yield ModelToolCallFinished(
      toolCallId: 'call-input-1',
      failed: !decision.approved,
      output: decision.approved ? 'completed' : 'approval denied',
    );
    if (cancel?.isCancelled ?? false) {
      yield const ModelCancelled(reason: 'cancelled during approval');
      return;
    }
    yield ModelTextDelta(decision.approved ? 'approved done' : 'denied done');
    yield const ModelCompleted(finishReason: FinishReason.stop);
  }
}
