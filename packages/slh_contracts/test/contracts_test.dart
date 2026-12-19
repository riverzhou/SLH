import 'dart:async';

import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

final class _FakePromptAssembler implements PromptAssembler {
  @override
  AssembledPrompt assemble(SessionState session, Budget budget) {
    return AssembledPrompt(
      stablePrefix: 'Stable system prefix.',
      dynamicContext: session.rollingSummary ?? '',
      messages: session.history,
      budget: budget,
      promptTokens: TokenCount.localEstimate(12),
    );
  }
}

final class _FakeContextManager implements ContextManager {
  @override
  Future<CompressionResult> maybeCompress(
    List<Message> history,
    Usage usage,
  ) async {
    final estimate = TokenCount.localEstimate(history.length * 4);
    return CompressionResult(
      messages: history,
      wasCompressed: false,
      beforeTokens: estimate,
      afterTokens: estimate,
    );
  }
}

final class _FakeModelGateway implements ModelGateway {
  @override
  TokenCount countTokens(String text) => TokenCount.localEstimate(text.length);

  @override
  Stream<ModelEvent> stream(
    AssembledPrompt prompt,
    CancelToken? cancel,
  ) async* {
    if (cancel?.isCancelled ?? false) {
      yield const ModelCancelled(reason: 'cancelled before start');
      return;
    }
    yield ModelTextDelta('hello');
    yield const ModelCompleted(finishReason: FinishReason.stop);
  }
}

void main() {
  test('domain types compose through the three firewall interfaces', () async {
    PromptAssembler assembler = _FakePromptAssembler();
    ContextManager contextManager = _FakeContextManager();
    ModelGateway gateway = _FakeModelGateway();
    final budget = Budget(contextWindow: 2048, maxOutputTokens: 256);
    final history = [Message(id: 'm-1', role: MessageRole.user, content: 'hi')];
    final session = SessionState(id: 's-1', history: history);
    final usage = Usage(
      promptTokens: TokenCount.localEstimate(10),
      completionTokens: TokenCount.localEstimate(4),
    );

    final compressed = await contextManager.maybeCompress(history, usage);
    final prompt = assembler.assemble(session, budget);
    final events = await gateway.stream(prompt, CancelToken()).toList();

    expect(compressed.messages, history);
    expect(prompt.systemPrompt, 'Stable system prefix.');
    expect(prompt.budget.availablePromptTokens, 1792);
    expect(events, [
      ModelTextDelta('hello'),
      const ModelCompleted(finishReason: FinishReason.stop),
    ]);
    expect(gateway.countTokens('abc'), TokenCount.localEstimate(3));
  });

  test(
    'an already-cancelled gateway stream terminates with cancelled',
    () async {
      ModelGateway gateway = _FakeModelGateway();
      final budget = Budget(contextWindow: 1024, maxOutputTokens: 128);
      final prompt = _FakePromptAssembler().assemble(
        SessionState(id: 's-1'),
        budget,
      );
      final cancel = CancelToken()..cancel();

      final events = await gateway.stream(prompt, cancel).toList();

      expect(events, [const ModelCancelled(reason: 'cancelled before start')]);
    },
  );
}
