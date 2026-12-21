import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

final class _FakeGateway implements ModelGateway {
  _FakeGateway(this.events);
  final List<ModelEvent> events;

  @override
  Stream<ModelEvent> stream(
    AssembledPrompt prompt,
    CancelToken? cancel,
  ) async* {
    for (final event in events) {
      yield event;
    }
  }

  @override
  TokenCount countTokens(String text) =>
      TokenCount.localEstimate(text.length + 1000);
}

AssembledPrompt _prompt() => AssembledPrompt(
  stablePrefix: 'stable test prefix',
  budget: Budget(contextWindow: 100, maxOutputTokens: 10),
  promptTokens: TokenCount.localEstimate(5),
);

void main() {
  test(
    'observes provider usage and tool lifecycle without storing raw text',
    () async {
      final events = <ModelEvent>[
        ModelTextDelta('RAW_TEXT_SENTINEL'),
        ModelToolCallStarted(
          toolCallId: 'call-1',
          name: 'read_file',
          label: 'Read file',
          detail: 'RAW_ARGUMENT_SENTINEL',
        ),
        ModelToolCallFinished(
          toolCallId: 'call-1',
          failed: false,
          output: 'RAW_OUTPUT_SENTINEL',
        ),
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: Usage(
            promptTokens: TokenCount.providerReported(12),
            completionTokens: TokenCount.providerReported(3),
          ),
        ),
      ];
      final inner = _FakeGateway(events);
      final recorder = TraceMetadataRecorder(
        profileId: 'cloud-profile',
        promptProfileId: 'code_workspace.v11',
      );
      final gateway = recorder.recordingGateway(inner);
      expect(gateway.countTokens('abc').value, 1003);
      final observed = await gateway.stream(_prompt(), null).toList();
      expect(observed, events);
      final records = recorder.records;
      expect(records.map((record) => record.kind), [
        TraceEventKind.modelRequest,
        TraceEventKind.toolStarted,
        TraceEventKind.toolFinished,
        TraceEventKind.modelUsage,
        TraceEventKind.sessionClosed,
      ]);
      expect(records.map((record) => record.index), [0, 1, 2, 3, 4]);
      expect(records[1].toolName, 'read_file');
      expect(records[2].toolName, 'read_file');
      expect(records[2].success, isTrue);
      expect(records[2].durationMs, isNotNull);
      expect(records[3].inputTokens, 12);
      expect(records[3].outputTokens, 3);
      expect(records[3].tokenSource, TraceTokenSource.providerReported);
      final text = records.map(encodeTraceRecordJsonLine).join('\n');
      expect(text, isNot(contains('RAW_TEXT_SENTINEL')));
      expect(text, isNot(contains('RAW_ARGUMENT_SENTINEL')));
      expect(text, isNot(contains('RAW_OUTPUT_SENTINEL')));
      expect(text, isNot(contains('Read file')));
    },
  );

  test(
    'records failed tool and local estimate usage while forwarding ModelFailed',
    () async {
      final events = <ModelEvent>[
        ModelToolCallStarted(
          toolCallId: 'call-2',
          name: 'write_file',
          label: 'Write file',
        ),
        ModelToolCallFinished(toolCallId: 'call-2', failed: true),
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: Usage(
            promptTokens: TokenCount.localEstimate(20),
            completionTokens: TokenCount.localEstimate(4),
          ),
        ),
        ModelFailed(message: 'RAW_ERROR_SENTINEL', code: 'E_TEST'),
      ];
      final recorder = TraceMetadataRecorder(
        profileId: 'profile',
        promptProfileId: 'code_workspace.v11',
      );
      final observed = await recorder
          .recordingGateway(_FakeGateway(events))
          .stream(_prompt(), null)
          .toList();
      expect(observed, events);
      final records = recorder.records;
      expect(records.map((record) => record.kind), [
        TraceEventKind.modelRequest,
        TraceEventKind.toolStarted,
        TraceEventKind.toolFinished,
        TraceEventKind.modelUsage,
        TraceEventKind.sessionClosed,
      ]);
      expect(records[2].success, isFalse);
      expect(records[3].tokenSource, TraceTokenSource.localEstimate);
      final text = records.map(encodeTraceRecordJsonLine).join('\n');
      expect(text, isNot(contains('RAW_ERROR_SENTINEL')));
    },
  );

  test('records sessionClosed on a terminal cancelled stream', () async {
    final events = <ModelEvent>[ModelCancelled(reason: 'RAW_CANCEL_SENTINEL')];
    final recorder = TraceMetadataRecorder(
      profileId: 'profile',
      promptProfileId: 'code_workspace.v11',
    );
    final observed = await recorder
        .recordingGateway(_FakeGateway(events))
        .stream(_prompt(), null)
        .toList();
    expect(observed, events);
    expect(recorder.records.map((record) => record.kind), [
      TraceEventKind.modelRequest,
      TraceEventKind.sessionClosed,
    ]);
    expect(
      recorder.records.map(encodeTraceRecordJsonLine).join('\n'),
      isNot(contains('RAW_CANCEL_SENTINEL')),
    );
  });

  test('preserves upstream stream exceptions and still closes the observed session', () async {
    final recorder = TraceMetadataRecorder(
      profileId: 'profile',
      promptProfileId: 'code_workspace.v11',
    );
    final inner = _ThrowingGateway();
    await expectLater(
      recorder.recordingGateway(inner).stream(_prompt(), null).toList(),
      throwsA(isA<StateError>()),
    );
    expect(recorder.records.map((record) => record.kind), [
      TraceEventKind.modelRequest,
      TraceEventKind.sessionClosed,
    ]);
    expect(recorder.records.last.durationMs, isNotNull);
  });

  test(
    'counts dropped invalid metadata without changing forwarded model events',
    () async {
      final events = <ModelEvent>[
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: Usage(
            promptTokens: TokenCount.providerReported(1000000001),
            completionTokens: TokenCount.providerReported(3),
          ),
        ),
      ];
      final recorder = TraceMetadataRecorder(
        profileId: 'profile',
        promptProfileId: 'code_workspace.v11',
      );
      final observed = await recorder
          .recordingGateway(_FakeGateway(events))
          .stream(_prompt(), null)
          .toList();
      expect(observed, events);
      expect(recorder.droppedRecords, 1);
      expect(recorder.records.map((record) => record.kind), [
        TraceEventKind.modelRequest,
        TraceEventKind.sessionClosed,
      ]);
      expect(
        recorder.records.map(encodeTraceRecordJsonLine).join('\n'),
        isNot(contains('1000000001')),
      );
    },
  );

  test('bounds retained metadata at the exporter record cap and counts overflow drops', () async {
    final usage = Usage(
      promptTokens: TokenCount.providerReported(5),
      completionTokens: TokenCount.providerReported(2),
    );
    final events = List<ModelEvent>.filled(
      maxTraceRecordCount,
      ModelCompleted(finishReason: FinishReason.stop, usage: usage),
    );
    final recorder = TraceMetadataRecorder(
      profileId: 'profile',
      promptProfileId: 'prompt',
    );
    final observed = await recorder
        .recordingGateway(_FakeGateway(events))
        .stream(_prompt(), null)
        .toList();
    expect(observed, hasLength(maxTraceRecordCount));
    expect(recorder.records, hasLength(maxTraceRecordCount));
    expect(recorder.records.last.index, maxTraceRecordCount - 1);
    expect(
      recorder.records.every(
        (record) => record.kind != TraceEventKind.sessionClosed,
      ),
      isTrue,
      reason: 'sessionClosed overflow must be counted as dropped',
    );
    expect(recorder.droppedRecords, 2);
    final totalBytes = recorder.records
        .map((record) => encodeTraceRecordJsonLine(record).length)
        .fold<int>(0, (sum, length) => sum + length);
    expect(
      totalBytes + recorder.records.length,
      lessThanOrEqualTo(maxTraceRecordTotalBytes),
    );
  });

  test(
    'records actual compression decisions alongside the model stream',
    () async {
      final history = [
        Message(
          id: 'm-1',
          role: MessageRole.user,
          content: 'RAW_PROMPT_SENTINEL',
        ),
        Message(
          id: 'm-2',
          role: MessageRole.assistant,
          content: 'RAW_ANSWER_SENTINEL',
        ),
        Message(id: 'm-3', role: MessageRole.user, content: 'latest'),
      ];
      final compressed = [
        Message(
          id: 'summary',
          role: MessageRole.user,
          content:
              '[Summary of the earlier conversation]\nRAW_SUMMARY_SENTINEL',
        ),
        history.last,
      ];
      CompressionResult? returned;
      final manager = _FakeContextManager((input, usage) async {
        returned = CompressionResult(
          messages: compressed,
          wasCompressed: true,
          beforeTokens: TokenCount.localEstimate(321),
          afterTokens: TokenCount.localEstimate(87),
        );
        return returned!;
      });
      final recorder = TraceMetadataRecorder(
        profileId: 'profile',
        promptProfileId: 'code_workspace.v11',
      );
      final wrapped = recorder.recordingContextManager(manager);

      final result = await wrapped.maybeCompress(
        history,
        Usage(
          promptTokens: TokenCount.localEstimate(11),
          completionTokens: TokenCount.localEstimate(2),
        ),
      );

      expect(identical(result, returned), isTrue);
      expect(manager.calls, 1);
      var records = recorder.records;
      expect(records.map((record) => record.kind), [
        TraceEventKind.compressionDecision,
      ]);
      expect(records.single.index, 0);
      expect(records.single.beforeTokens, 321);
      expect(records.single.afterTokens, 87);
      expect(records.single.retainedMessages, 2);
      expect(records.single.droppedMessages, 1);
      expect(records.single.tokenSource, TraceTokenSource.localEstimate);
      expect(records.single.timestamp?.isUtc, isTrue);
      var text = records.map(encodeTraceRecordJsonLine).join('\n');
      expect(text, isNot(contains('RAW_PROMPT_SENTINEL')));
      expect(text, isNot(contains('RAW_ANSWER_SENTINEL')));
      expect(text, isNot(contains('RAW_SUMMARY_SENTINEL')));

      await recorder
          .recordingGateway(_FakeGateway([ModelTextDelta('RAW_TEXT_SENTINEL')]))
          .stream(_prompt(), null)
          .toList();
      records = recorder.records;
      expect(records.map((record) => record.kind), [
        TraceEventKind.compressionDecision,
        TraceEventKind.modelRequest,
        TraceEventKind.sessionClosed,
      ]);
      expect(records.map((record) => record.index), [0, 1, 2]);
      expect(
        records.map(encodeTraceRecordJsonLine).join('\n'),
        isNot(contains('RAW_TEXT_SENTINEL')),
      );
    },
  );

  test(
    'skips no-op compression and propagates context manager failures',
    () async {
      final history = [
        Message(id: 'm-1', role: MessageRole.user, content: 'keep'),
      ];
      final usage = Usage(
        promptTokens: TokenCount.localEstimate(10),
        completionTokens: TokenCount.localEstimate(2),
      );
      final recorder = TraceMetadataRecorder(
        profileId: 'profile',
        promptProfileId: 'code_workspace.v11',
      );
      final noOp = _FakeContextManager((input, usage) async {
        return CompressionResult(
          messages: input,
          wasCompressed: false,
          beforeTokens: TokenCount.localEstimate(10),
          afterTokens: TokenCount.localEstimate(10),
        );
      });

      final result = await recorder
          .recordingContextManager(noOp)
          .maybeCompress(history, usage);

      expect(result.wasCompressed, isFalse);
      expect(noOp.calls, 1);
      expect(recorder.records, isEmpty);

      final throwing = _FakeContextManager((input, usage) async {
        throw StateError('compression failed');
      });
      await expectLater(
        recorder
            .recordingContextManager(throwing)
            .maybeCompress(history, usage),
        throwsA(isA<StateError>()),
      );
      expect(throwing.calls, 1);
      expect(recorder.records, isEmpty);
      expect(recorder.droppedRecords, 0);
    },
  );
}

final class _ThrowingGateway implements ModelGateway {
  @override
  Stream<ModelEvent> stream(
    AssembledPrompt prompt,
    CancelToken? cancel,
  ) async* {
    yield ModelTextDelta('before failure');
    throw StateError('upstream failure');
  }

  @override
  TokenCount countTokens(String text) => TokenCount.localEstimate(1);
}

final class _FakeContextManager implements ContextManager {
  _FakeContextManager(this._handler);

  final Future<CompressionResult> Function(List<Message>, Usage) _handler;
  int calls = 0;

  @override
  Future<CompressionResult> maybeCompress(List<Message> history, Usage usage) {
    calls++;
    return _handler(history, usage);
  }
}
