import 'dart:convert';

import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

List<TraceRecord> _allKinds() => [
  TraceRecord.modelRequest(
    index: 0,
    profileId: 'cloud-profile',
    promptProfileId: 'code_workspace.v11',
    timestamp: DateTime.utc(2026, 12, 21, 12),
  ),
  TraceRecord.modelUsage(
    index: 1,
    inputTokens: 123,
    outputTokens: 45,
    source: TraceTokenSource.providerReported,
    durationMs: 500,
  ),
  TraceRecord.toolStarted(index: 2, toolName: 'read_file'),
  TraceRecord.toolFinished(
    index: 3,
    toolName: 'read_file',
    success: false,
    durationMs: 20,
  ),
  TraceRecord.compressionDecision(
    index: 4,
    beforeTokens: 1000,
    afterTokens: 300,
    retainedMessages: 6,
    droppedMessages: 12,
  ),
  TraceRecord.sessionClosed(index: 5, durationMs: 4000),
];

void main() {
  test('all metadata kinds round-trip through JSON-compatible maps', () {
    for (final original in _allKinds()) {
      final encoded = traceRecordToJsonMap(original);
      expect(encoded['version'], 'slh.trace.v1');
      final decoded = decodeTraceRecordMap(
        (jsonDecode(jsonEncode(encoded)) as Map).cast<String, Object?>(),
      );
      expect(decoded.index, original.index);
      expect(decoded.kind, original.kind);
      expect(decoded.timestamp, original.timestamp);
      expect(decoded.durationMs, original.durationMs);
      expect(decoded.profileId, original.profileId);
      expect(decoded.promptProfileId, original.promptProfileId);
      expect(decoded.toolName, original.toolName);
      expect(decoded.success, original.success);
      expect(decoded.inputTokens, original.inputTokens);
      expect(decoded.outputTokens, original.outputTokens);
      expect(decoded.tokenSource, original.tokenSource);
      expect(decoded.beforeTokens, original.beforeTokens);
      expect(decoded.afterTokens, original.afterTokens);
      expect(decoded.retainedMessages, original.retainedMessages);
      expect(decoded.droppedMessages, original.droppedMessages);
    }
  });

  test('encoding emits only documented metadata fields', () {
    for (final record in _allKinds()) {
      final encoded = traceRecordToJsonMap(record);
      expect(
        encoded.keys,
        everyElement(
          isIn([
            'version',
            'index',
            'kind',
            'timestamp',
            'duration_ms',
            'profile_id',
            'prompt_profile_id',
            'tool_name',
            'success',
            'input_tokens',
            'output_tokens',
            'token_source',
            'before_tokens',
            'after_tokens',
            'retained_messages',
            'dropped_messages',
          ]),
        ),
      );
      expect(encoded.values.whereType<String>(), isNot(contains('prompt')));
    }
  });

  test('rejects unknown fields versions kinds and cross-kind fields', () {
    final base = traceRecordToJsonMap(_allKinds().first);
    for (final patch in <Map<String, Object?>>[
      {'unknown': 1},
      {'version': 'slh.trace.v2'},
      {'kind': 'raw_prompt'},
      {'kind': 1},
      {'duration_ms': 10},
      {'tool_name': 'read_file'},
    ]) {
      final input = Map<String, Object?>.of(base)..addAll(patch);
      expect(
        () => decodeTraceRecordMap(input),
        throwsA(isA<FormatException>()),
        reason: '$patch',
      );
    }
  });

  test('rejects missing required kind fields and unsupported token source', () {
    final usage = traceRecordToJsonMap(_allKinds()[1])..remove('token_source');
    expect(() => decodeTraceRecordMap(usage), throwsA(isA<FormatException>()));
    final tool = traceRecordToJsonMap(_allKinds()[3])..remove('success');
    expect(() => decodeTraceRecordMap(tool), throwsA(isA<FormatException>()));
    final compression = traceRecordToJsonMap(_allKinds()[4])
      ..remove('dropped_messages');
    expect(
      () => decodeTraceRecordMap(compression),
      throwsA(isA<FormatException>()),
    );
    final badSource = traceRecordToJsonMap(_allKinds()[1])
      ..['token_source'] = 'guessed';
    expect(
      () => decodeTraceRecordMap(badSource),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects strict type bounds bad identifiers and non-UTC timestamps', () {
    for (final patch in <Map<String, Object?>>[
      {'index': true},
      {'index': -1},
      {'timestamp': 'not-a-date'},
      {'timestamp': '2026-12-21T12:00:00+08:00'},
      {'timestamp': 123},
      {'profile_id': 'bad id'},
    ]) {
      final input = traceRecordToJsonMap(_allKinds().first)..addAll(patch);
      expect(
        () => decodeTraceRecordMap(input),
        throwsA(isA<FormatException>()),
        reason: '$patch',
      );
    }
    final wrongBoolean = traceRecordToJsonMap(_allKinds()[3])..['success'] = 1;
    expect(
      () => decodeTraceRecordMap(wrongBoolean),
      throwsA(isA<FormatException>()),
    );
  });
}
