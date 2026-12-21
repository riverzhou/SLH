import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  final timestamp = DateTime.utc(2026, 12, 21, 12);

  test('trace records carry versioned metadata without raw text fields', () {
    final request = TraceRecord.modelRequest(
      index: 0,
      profileId: 'cloud-deepseek-v4.1-flash',
      promptProfileId: 'code_workspace.v11',
      timestamp: timestamp,
    );
    expect(request.schemaVersion, 'slh.trace.v1');
    expect(request.kind, TraceEventKind.modelRequest);
    expect(request.profileId, 'cloud-deepseek-v4.1-flash');
    expect(request.promptProfileId, 'code_workspace.v11');
    expect(request.timestamp, timestamp);
    expect(request.toolName, isNull);
    expect(request.tokenSource, isNull);
  });

  test('model usage preserves token source and timing metadata', () {
    final local = TraceRecord.modelUsage(
      index: 1,
      inputTokens: 120,
      outputTokens: 30,
      source: TraceTokenSource.localEstimate,
      durationMs: 200,
    );
    final provider = TraceRecord.modelUsage(
      index: 2,
      inputTokens: 0,
      outputTokens: 3600000,
      source: TraceTokenSource.providerReported,
      durationMs: 3600000,
    );
    expect(local.tokenSource, TraceTokenSource.localEstimate);
    expect(provider.tokenSource, TraceTokenSource.providerReported);
    expect(provider.durationMs, 3600000);
  });

  test('tool events preserve allowlisted names success and duration only', () {
    final started = TraceRecord.toolStarted(
      index: 3,
      toolName: 'code_symbols',
      timestamp: timestamp,
    );
    final failed = TraceRecord.toolFinished(
      index: 4,
      toolName: 'code_symbols',
      success: false,
      durationMs: 15,
    );
    expect(started.toolName, 'code_symbols');
    expect(failed.success, isFalse);
    expect(failed.durationMs, 15);
    expect(failed.inputTokens, isNull);
  });

  test(
    'compression metadata uses local estimates and keeps dropped counts',
    () {
      final record = TraceRecord.compressionDecision(
        index: 5,
        beforeTokens: 1000,
        afterTokens: 250,
        retainedMessages: 6,
        droppedMessages: 24,
      );
      expect(record.tokenSource, TraceTokenSource.localEstimate);
      expect(record.beforeTokens, 1000);
      expect(record.afterTokens, 250);
      expect(record.retainedMessages, 6);
      expect(record.droppedMessages, 24);
      final grew = TraceRecord.compressionDecision(
        index: 6,
        beforeTokens: 10,
        afterTokens: 20,
        retainedMessages: 1,
        droppedMessages: 0,
      );
      expect(grew.afterTokens, 20);
    },
  );

  test(
    'rejects non-positive/oversized counts names and non-UTC timestamps',
    () {
      expect(
        () => TraceRecord.modelRequest(
          index: -1,
          profileId: 'profile',
          promptProfileId: 'prompt',
        ),
        throwsArgumentError,
      );
      expect(
        () => TraceRecord.modelRequest(
          index: 0,
          profileId: 'contains space',
          promptProfileId: 'prompt',
        ),
        throwsArgumentError,
      );
      expect(
        () => TraceRecord.modelRequest(
          index: 0,
          profileId: 'profile',
          promptProfileId: 'prompt',
          timestamp: DateTime(2026),
        ),
        throwsArgumentError,
      );
      expect(
        () => TraceRecord.modelUsage(
          index: 0,
          inputTokens: -1,
          outputTokens: 1,
          source: TraceTokenSource.localEstimate,
        ),
        throwsArgumentError,
      );
      expect(
        () => TraceRecord.toolStarted(index: 0, toolName: '../secret'),
        throwsArgumentError,
      );
      expect(
        () => TraceRecord.toolFinished(
          index: 0,
          toolName: 'read_file',
          success: true,
          durationMs: 3600001,
        ),
        throwsArgumentError,
      );
      expect(
        () => TraceRecord.compressionDecision(
          index: 0,
          beforeTokens: 10,
          afterTokens: 5,
          retainedMessages: 1000001,
          droppedMessages: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => TraceRecord.sessionClosed(index: 0, durationMs: -1),
        throwsArgumentError,
      );
    },
  );
}
