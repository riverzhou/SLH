import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  final budget = Budget(contextWindow: 4096, maxOutputTokens: 512);
  List<Message> messages() => [
    Message(id: 'm-1', role: MessageRole.user, content: 'hi'),
    Message(id: 'm-2', role: MessageRole.assistant, content: 'hello'),
  ];

  AssembledPrompt prompt({
    String stablePrefix = 'You are SLH.',
    String dynamicContext = '',
    TokenCount? promptTokens,
  }) {
    return AssembledPrompt(
      stablePrefix: stablePrefix,
      dynamicContext: dynamicContext,
      messages: messages(),
      budget: budget,
      promptTokens: promptTokens ?? TokenCount.localEstimate(24),
    );
  }

  group('AssembledPrompt', () {
    test(
      'keeps the stable prefix byte-identical when dynamic context changes',
      () {
        final first = prompt(dynamicContext: 'MODE: chat\nFILES: one.dart');
        final second = prompt(dynamicContext: 'MODE: edit\nFILES: two.dart');

        expect(first.stablePrefix, 'You are SLH.');
        expect(second.stablePrefix, first.stablePrefix);
        expect(first.systemPrompt.startsWith(first.stablePrefix), isTrue);
        expect(
          first.systemPrompt.substring(0, first.stablePrefix.length),
          second.systemPrompt.substring(0, second.stablePrefix.length),
        );
        expect(
          first.systemPrompt,
          'You are SLH.\n\nMODE: chat\nFILES: one.dart',
        );
      },
    );

    test(
      'does not add a dynamic separator when the dynamic region is empty',
      () {
        final assembled = prompt();

        expect(assembled.hasDynamicContext, isFalse);
        expect(assembled.systemPrompt, 'You are SLH.');
      },
    );

    test('exposes immutable messages, budget, and local prompt count', () {
      final assembled = prompt();

      expect(assembled.messages, hasLength(2));
      expect(assembled.budget, budget);
      expect(assembled.promptTokens, TokenCount.localEstimate(24));
      expect(
        () => assembled.messages.add(
          Message(id: 'm-3', role: MessageRole.user, content: 'x'),
        ),
        throwsUnsupportedError,
      );
    });

    test(
      'rejects bad prefixes, duplicate messages, and reported prompt counts',
      () {
        expect(() => prompt(stablePrefix: '  '), throwsArgumentError);
        expect(
          () => AssembledPrompt(
            stablePrefix: 'You are SLH.',
            messages: messages(),
            budget: budget,
            promptTokens: TokenCount.providerReported(24),
          ),
          throwsArgumentError,
        );
        expect(
          () => AssembledPrompt(
            stablePrefix: 'You are SLH.',
            messages: [
              Message(id: 'm-1', role: MessageRole.user, content: 'one'),
              Message(id: 'm-1', role: MessageRole.assistant, content: 'two'),
            ],
            budget: budget,
            promptTokens: TokenCount.localEstimate(24),
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
