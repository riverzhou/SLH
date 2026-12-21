import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  final usage = Usage(
    promptTokens: TokenCount.providerReported(20),
    completionTokens: TokenCount.providerReported(5),
  );

  group('ModelEvent', () {
    test('exposes a closed set of streaming events', () {
      String describe(ModelEvent event) {
        return switch (event) {
          ModelTextDelta(:final text) => 'delta:$text',
          ModelThinkingDelta(:final text) => 'thinking:$text',
          ModelToolCallStarted(:final name) => 'tool:started:$name',
          ModelToolCallFinished(:final toolCallId) =>
            'tool:finished:$toolCallId',
          ModelCompleted(:final finishReason) => 'done:${finishReason.name}',
          ModelFailed(:final message) => 'failed:$message',
          ModelCancelled(:final reason) => 'cancelled:$reason',
          ModelSubagentStarted(:final taskId) => 'subagent:started:$taskId',
          ModelSubagentProgress(:final taskId) => 'subagent:progress:$taskId',
          ModelSubagentFinished(:final taskId) => 'subagent:finished:$taskId',
        };
      }

      expect(describe(ModelTextDelta('Hel')), 'delta:Hel');
      expect(
        describe(ModelCompleted(finishReason: FinishReason.stop, usage: usage)),
        'done:stop',
      );
      expect(
        describe(ModelCompleted(finishReason: FinishReason.refusal)),
        'done:refusal',
      );
      expect(
        describe(ModelFailed(message: 'offline', retryable: true)),
        'failed:offline',
      );
      expect(describe(const ModelCancelled(reason: 'user')), 'cancelled:user');
    });

    test(
      'has value equality for deltas, completions, failures, and cancels',
      () {
        expect(ModelTextDelta('a'), ModelTextDelta('a'));
        expect(
          ModelCompleted(finishReason: FinishReason.length, usage: usage),
          ModelCompleted(finishReason: FinishReason.length, usage: usage),
        );
        expect(
          ModelFailed(message: 'no route', code: 'E_NET', retryable: true),
          ModelFailed(message: 'no route', code: 'E_NET', retryable: true),
        );
        expect(
          const ModelCancelled(reason: 'stop'),
          const ModelCancelled(reason: 'stop'),
        );
      },
    );

    test(
      'allows completion without provider usage instead of inventing zero',
      () {
        const completed = ModelCompleted(finishReason: FinishReason.stop);

        expect(completed.usage, isNull);
      },
    );

    test('rejects empty deltas and empty failure messages', () {
      expect(() => ModelTextDelta(''), throwsArgumentError);
      expect(() => ModelFailed(message: '  '), throwsArgumentError);
    });

    test('carries a closed, value-equal subagent lifecycle', () {
      const started = ModelSubagentStarted(taskId: 'c1', label: 'inspect');
      const progress = ModelSubagentProgress(taskId: 'c1', message: 'reading');
      const finished = ModelSubagentFinished(
        taskId: 'c1',
        failed: false,
        resultSummary: 'found it',
      );

      const sameStarted = ModelSubagentStarted(taskId: 'c1', label: 'inspect');
      expect(started, sameStarted);
      expect(started.hashCode, sameStarted.hashCode);
      expect(
        progress,
        const ModelSubagentProgress(taskId: 'c1', message: 'reading'),
      );
      expect(
        finished,
        const ModelSubagentFinished(
          taskId: 'c1',
          failed: false,
          resultSummary: 'found it',
        ),
      );
      expect(
        started,
        isNot(ModelSubagentStarted(taskId: 'c2', label: 'inspect')),
      );
    });

    test('carries provider thinking and tool-call observations as non-terminal events', () {
      expect(ModelThinkingDelta('step'), ModelThinkingDelta('step'));
      expect(() => ModelThinkingDelta(''), throwsArgumentError);
      const started = ModelToolCallStarted(
        toolCallId: 'c1',
        name: 'delegate_task',
        label: 'inspect',
        detail: 'Inspect the budget.',
      );
      const finished = ModelToolCallFinished(
        toolCallId: 'c1',
        failed: false,
        output: 'three facts',
      );
      expect(
        started,
        const ModelToolCallStarted(
          toolCallId: 'c1',
          name: 'delegate_task',
          label: 'inspect',
          detail: 'Inspect the budget.',
        ),
      );
      expect(
        finished,
        const ModelToolCallFinished(
          toolCallId: 'c1',
          failed: false,
          output: 'three facts',
        ),
      );
    });

    test('tool-call finished events compare host-only images by content', () {
      final first = MessageImage.fromBytes(const [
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
      ], name: 'shot.png');
      final second = MessageImage.fromBytes(const [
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
      ], name: 'shot.png');
      final a = ModelToolCallFinished(
        toolCallId: 'c1',
        failed: false,
        output: 'shot',
        images: [first],
      );
      final b = ModelToolCallFinished(
        toolCallId: 'c1',
        failed: false,
        output: 'shot',
        images: [second],
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a,
        isNot(
          ModelToolCallFinished(
            toolCallId: 'c1',
            failed: false,
            output: 'shot',
            images: [
              MessageImage.fromBytes(const [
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
                4,
              ], name: 'shot.png'),
            ],
          ),
        ),
      );
      expect(
        const ModelToolCallFinished(toolCallId: 'c1', failed: false).images,
        isEmpty,
      );
    });
  });
}
