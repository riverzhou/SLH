import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_adapters/src/harness/slh_token_estimator.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  const stableInstructions =
      'You are Super Light Harness.\nAnswer with evidence and preserve facts.';
  final budget = Budget(contextWindow: 4096, maxOutputTokens: 512);
  final history = [
    Message(id: 'm-1', role: MessageRole.user, content: 'Where are we?'),
    Message(
      id: 'm-2',
      role: MessageRole.assistant,
      content: 'We are at step 3.',
    ),
  ];

  group('HarnessPromptAssembler', () {
    test('keeps the stable prefix byte-identical when the summary changes', () {
      final assembler = HarnessPromptAssembler(
        stableInstructions: stableInstructions,
      );
      final withoutSummary = assembler.assemble(
        SessionState(id: 's-1', history: history),
        budget,
      );
      final withSummary = assembler.assemble(
        SessionState(
          id: 's-1',
          history: history,
          rollingSummary: 'We chose a local-first plan.',
        ),
        budget,
      );

      expect(withoutSummary.stablePrefix, stableInstructions);
      expect(withSummary.stablePrefix, withoutSummary.stablePrefix);
      expect(withoutSummary.dynamicContext, isEmpty);
      expect(withoutSummary.systemPrompt, stableInstructions);
      expect(
        withSummary.dynamicContext,
        'Conversation summary:\nWe chose a local-first plan.',
      );
      expect(
        withSummary.systemPrompt,
        '$stableInstructions\n\n${withSummary.dynamicContext}',
      );
      expect(withSummary.systemPrompt.startsWith(stableInstructions), isTrue);
      expect(
        withSummary.messages.map((message) => message.id),
        history.map((message) => message.id),
      );
    });

    test(
      'estimates the rendered prompt locally and keeps an empty history',
      () {
        final assembler = HarnessPromptAssembler(
          stableInstructions: stableInstructions,
        );
        final assembled = assembler.assemble(
          SessionState(id: 's-1', history: history),
          budget,
        );

        expect(
          assembled.promptTokens,
          const SlhTokenEstimator().countPrompt(
            systemPrompt: assembled.systemPrompt,
            messages: history,
          ),
        );
        expect(assembled.promptTokens.isLocalEstimate, isTrue);
        expect(assembled.budget, budget);
        expect(assembled.messages.map((message) => message.id), ['m-1', 'm-2']);
        expect(
          assembler.assemble(SessionState(id: 's-empty'), budget).messages,
          isEmpty,
        );
      },
    );

    test('fails instead of silently assembling over the budget', () {
      final assembler = HarnessPromptAssembler(
        stableInstructions: stableInstructions,
      );

      expect(
        () => assembler.assemble(
          SessionState(id: 's-1', history: history),
          Budget(contextWindow: 8, maxOutputTokens: 0),
        ),
        throwsStateError,
      );
    });

    test('rejects an empty stable instruction prefix', () {
      expect(
        () => HarnessPromptAssembler(stableInstructions: '  \n'),
        throwsArgumentError,
      );
    });

    test('appends a fresh dynamic provider section after the summary without changing the prefix', () {
      var extra = 'Working set: first';
      final assembler = HarnessPromptAssembler(
        stableInstructions: stableInstructions,
        dynamicContextProvider: () => extra,
      );
      final first = assembler.assemble(
        SessionState(id: 's-1', history: history),
        budget,
      );
      expect(first.stablePrefix, stableInstructions);
      expect(first.dynamicContext, extra);
      expect(first.systemPrompt, '$stableInstructions\n\n$extra');

      extra = 'Working set: second';
      final second = assembler.assemble(
        SessionState(
          id: 's-1',
          history: history,
          rollingSummary: 'We chose a local-first plan.',
        ),
        budget,
      );
      expect(second.stablePrefix, stableInstructions);
      expect(
        second.dynamicContext,
        'Conversation summary:\nWe chose a local-first plan.\n\n'
        'Working set: second',
      );
      expect(
        second.promptTokens,
        const SlhTokenEstimator().countPrompt(
          systemPrompt: second.systemPrompt,
          messages: history,
        ),
      );
    });

    test('ignores an empty or whitespace-only dynamic provider result', () {
      final assembler = HarnessPromptAssembler(
        stableInstructions: stableInstructions,
        dynamicContextProvider: () => '  \n\t ',
      );
      final assembled = assembler.assemble(
        SessionState(id: 's-1', history: history),
        budget,
      );
      expect(assembled.dynamicContext, isEmpty);
      expect(assembled.systemPrompt, stableInstructions);
    });
  });
}
