import 'package:agentic_harness/agentic_harness.dart' as harness;
import 'package:agentic_harness/testing.dart';
import 'package:slh_adapters/src/harness/harness_context_manager.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  Message message(String id, MessageRole role, String content) {
    return Message(id: id, role: role, content: content);
  }

  List<Message> fourLongMessages() {
    return [
      message('m-1', MessageRole.user, 'A' * 100),
      message('m-2', MessageRole.assistant, 'B' * 100),
      message('m-3', MessageRole.user, 'C' * 100),
      message('m-4', MessageRole.assistant, 'D' * 100),
    ];
  }

  Usage localUsage([int promptTokens = 100]) {
    return Usage(
      promptTokens: TokenCount.localEstimate(promptTokens),
      completionTokens: TokenCount.localEstimate(20),
    );
  }

  group('HarnessContextManager', () {
    test(
      'compacts through upstream stages and keeps local before/after counts',
      () async {
        final manager = HarnessContextManager(
          policy: const harness.ContextPolicy(
            compactAt: 0.5,
            keepRecentMessages: 1,
            summarize: false,
          ),
          budget: Budget(contextWindow: 100, maxOutputTokens: 10),
        );
        final history = fourLongMessages();

        final result = await manager.maybeCompress(history, localUsage());

        expect(result.wasCompressed, isTrue);
        expect(result.beforeTokens, TokenCount.localEstimate(108));
        expect(result.afterTokens, TokenCount.localEstimate(27));
        expect(result.beforeTokens.isLocalEstimate, isTrue);
        expect(result.afterTokens.isLocalEstimate, isTrue);
        expect(result.tokenDelta, 81);
        expect(result.messages.map((message) => message.id), ['m-4']);
        expect(result.messages.single.role, MessageRole.assistant);
        expect(result.summary, isNull);
      },
    );

    test('returns the history unchanged below the threshold', () async {
      final manager = HarnessContextManager(
        policy: const harness.ContextPolicy(compactAt: 0.8),
        budget: Budget(contextWindow: 4096, maxOutputTokens: 512),
      );
      final history = fourLongMessages();

      final result = await manager.maybeCompress(history, localUsage());

      expect(result.wasCompressed, isFalse);
      expect(
        result.messages.map((message) => message.id),
        history.map((message) => message.id),
      );
      expect(result.beforeTokens, result.afterTokens);
      expect(result.beforeTokens, TokenCount.localEstimate(108));
      expect(result.summary, isNull);
    });

    test('does no compaction when upstream policy is disabled', () async {
      final manager = HarnessContextManager(
        policy: harness.ContextPolicy.disabled,
        budget: Budget(contextWindow: 100, maxOutputTokens: 10),
      );
      final history = fourLongMessages();

      final result = await manager.maybeCompress(history, localUsage());

      expect(result.wasCompressed, isFalse);
      expect(result.messages, hasLength(4));
      expect(result.beforeTokens, result.afterTokens);
    });

    test(
      'uses provider-reported usage for calibration but never local estimates',
      () async {
        final budget = Budget(contextWindow: 100, maxOutputTokens: 10);
        const policy = harness.ContextPolicy(
          compactAt: 0.8,
          keepRecentMessages: 1,
          summarize: false,
        );
        final history = [
          message('m-1', MessageRole.user, 'A' * 100),
          message('m-2', MessageRole.assistant, 'B' * 100),
        ];
        final localOnly = HarnessContextManager(policy: policy, budget: budget);
        final reported = HarnessContextManager(policy: policy, budget: budget);

        final reportedUsage = Usage(
          promptTokens: TokenCount.providerReported(80),
          completionTokens: TokenCount.providerReported(0),
        );
        // Each manager first records the outgoing estimate for its next call.
        // A single first call therefore only seeds the calibration anchor.
        expect(
          (await reported.maybeCompress(history, localUsage())).wasCompressed,
          isFalse,
        );
        expect(
          (await localOnly.maybeCompress(
            history,
            localUsage(80),
          )).wasCompressed,
          isFalse,
        );
        final compressed = await reported.maybeCompress(history, reportedUsage);
        final unchanged = await localOnly.maybeCompress(
          history,
          localUsage(80),
        );

        expect(compressed.wasCompressed, isTrue);
        expect(compressed.beforeTokens, TokenCount.localEstimate(80));
        expect(compressed.afterTokens.value, lessThan(80));
        expect(unchanged.wasCompressed, isFalse);
        expect(unchanged.beforeTokens, TokenCount.localEstimate(54));
      },
    );

    test(
      'passes a vendor summarizer through real upstream compaction',
      () async {
        final summarizer = FakeModelClient([FakeTurn.text('Short summary.')]);
        final manager = HarnessContextManager(
          policy: const harness.ContextPolicy(
            compactAt: 0.05,
            keepRecentMessages: 1,
            summarize: true,
          ),
          budget: Budget(contextWindow: 1000, maxOutputTokens: 0),
          summarizer: summarizer,
        );
        final history = [
          message('m-1', MessageRole.user, 'A' * 100),
          message('m-2', MessageRole.assistant, 'B' * 100),
          message('m-3', MessageRole.user, 'C' * 100),
          // Deliberately collides with the synthetic id prefix.
          message('harness_compaction_1', MessageRole.assistant, 'D' * 100),
        ];

        final result = await manager.maybeCompress(history, localUsage());

        expect(summarizer.requests, hasLength(1));
        expect(
          summarizer.requests.single.system,
          contains('Copy such identifiers, assignments, field names'),
        );
        expect(summarizer.requests.single.system, contains('VERBATIM'));
        expect(summarizer.requests.single.maxOutputTokens, 256);
        expect(result.wasCompressed, isTrue);
        expect(result.beforeTokens, TokenCount.localEstimate(108));
        expect(result.afterTokens, TokenCount.localEstimate(42));
        expect(result.summary, isNull);
        expect(result.messages, hasLength(2));
        expect(
          result.messages.first.content,
          contains('[Summary of the earlier conversation]\nShort summary.'),
        );
        expect(
          result.messages.first.content,
          contains('copy every value in Exact constraints (verbatim)'),
        );
        expect(result.messages.first.role, MessageRole.user);
        expect(result.messages.first.id, 'harness_compaction_2');
        expect(result.messages.last.id, 'harness_compaction_1');
        expect(result.messages.last.role, MessageRole.assistant);
      },
    );

    test('uses an injected versioned summary prompt asset', () async {
      final summarizer = FakeModelClient([FakeTurn.text('Asset summary.')]);
      final manager = HarnessContextManager(
        policy: const harness.ContextPolicy(
          compactAt: 0.05,
          keepRecentMessages: 1,
          summarize: true,
        ),
        budget: Budget(contextWindow: 1000, maxOutputTokens: 0),
        summaryPromptInstructions:
            'You compress conversations. Asset v1 fidelity instructions.',
        summarizer: summarizer,
      );

      final result = await manager.maybeCompress(
        fourLongMessages(),
        localUsage(),
      );

      expect(
        summarizer.requests.single.system,
        'You compress conversations. Asset v1 fidelity instructions.',
      );
      expect(result.wasCompressed, isTrue);
      expect(
        result.messages.first.content,
        contains('[Summary of the earlier conversation]\nAsset summary.'),
      );
      expect(
        () => HarnessContextManager(
          policy: const harness.ContextPolicy(compactAt: 0.05, summarize: true),
          budget: Budget(contextWindow: 1000, maxOutputTokens: 0),
          summaryPromptInstructions: 'Missing upstream prefix.',
          summarizer: summarizer,
        ),
        throwsArgumentError,
      );
    });

    test('appends a deterministic verbatim digest to the model summary', () async {
      final summarizer = FakeModelClient([FakeTurn.text('Short summary.')]);
      final manager = HarnessContextManager(
        policy: const harness.ContextPolicy(
          compactAt: 0.05,
          keepRecentMessages: 1,
          summarize: true,
        ),
        budget: Budget(contextWindow: 5000, maxOutputTokens: 0),
        summarizer: summarizer,
      );
      final history = [
        message(
          'm-1',
          MessageRole.user,
          'Review record: path src/auth/token_refresh.dart; '
              'refresh_skew_seconds=45; error E_AUTH_REFRESH_409; '
              'must not delete existing tokens; format JSON. ${'filler ' * 80}',
        ),
        message('m-2', MessageRole.assistant, 'Acknowledged. ' * 20),
        message('m-3', MessageRole.user, 'Unrelated small talk. ' * 20),
        message('m-4', MessageRole.assistant, 'Acknowledged. ' * 20),
      ];

      final result = await manager.maybeCompress(history, localUsage());

      expect(result.wasCompressed, isTrue);
      final summary = result.messages.first.content;
      expect(summary, contains('Short summary.'));
      expect(summary, contains('Exact constraints (verbatim, local digest):'));
      for (final token in [
        'src/auth/token_refresh.dart',
        'refresh_skew_seconds=45',
        'E_AUTH_REFRESH_409',
        'delete existing tokens',
        'JSON',
      ]) {
        expect(summary, contains(token));
      }
    });

    test(
      'rejects tool-role content instead of silently losing its meaning',
      () async {
        final manager = HarnessContextManager(
          policy: const harness.ContextPolicy(),
          budget: Budget(contextWindow: 4096, maxOutputTokens: 512),
        );
        final history = [message('tool-1', MessageRole.tool, 'tool output')];

        await expectLater(
          manager.maybeCompress(history, localUsage()),
          throwsUnsupportedError,
        );
      },
    );

    test('preserves a user image that survives upstream compaction', () async {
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
      final manager = HarnessContextManager(
        policy: const harness.ContextPolicy(
          compactAt: 0.01,
          keepRecentMessages: 1,
          summarize: false,
        ),
        budget: Budget(contextWindow: 2000, maxOutputTokens: 0),
      );
      final history = [
        message('m-1', MessageRole.user, 'old context ${'A' * 1000}'),
        message('m-2', MessageRole.assistant, 'old answer ${'B' * 1000}'),
        Message(
          id: 'm-3',
          role: MessageRole.user,
          content: 'What changed in this screenshot?',
          images: [image],
        ),
      ];

      final result = await manager.maybeCompress(history, localUsage());

      expect(result.wasCompressed, isTrue);
      expect(result.messages.map((m) => m.id), contains('m-3'));
      final kept = result.messages.singleWhere((m) => m.id == 'm-3');
      expect(kept.content, 'What changed in this screenshot?');
      expect(kept.images, hasLength(1));
      expect(kept.images.single.mediaType, 'image/png');
      expect(kept.images.single.bytes, orderedEquals(image.bytes));
    });

    test('fails closed without dropping history when a requested summary is unusable', () async {
      final manager = HarnessContextManager(
        policy: const harness.ContextPolicy(
          compactAt: 0.05,
          keepRecentMessages: 1,
          summarize: true,
        ),
        budget: Budget(contextWindow: 1000, maxOutputTokens: 0),
      );
      final history = fourLongMessages();

      final result = await manager.maybeCompress(history, localUsage());

      expect(result.wasCompressed, isFalse);
      expect(result.messages.map((message) => message.id), [
        'm-1',
        'm-2',
        'm-3',
        'm-4',
      ]);
      expect(result.beforeTokens, TokenCount.localEstimate(108));
      expect(result.afterTokens, result.beforeTokens);
      expect(result.tokenDelta, 0);
      expect(result.summary, isNull);
    });
  });
}
