import 'dart:convert';

import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

List<TraceRecord> _records() => [
  TraceRecord.modelRequest(
    index: 0,
    profileId: 'cloud-profile',
    promptProfileId: 'code_workspace.v11',
    timestamp: DateTime.utc(2026, 12, 21, 12),
  ),
  TraceRecord.modelUsage(
    index: 1,
    inputTokens: 12,
    outputTokens: 3,
    source: TraceTokenSource.localEstimate,
    durationMs: 4,
  ),
  TraceRecord.toolStarted(index: 2, toolName: 'read_file'),
  TraceRecord.toolFinished(
    index: 3,
    toolName: 'read_file',
    success: true,
    durationMs: 2,
  ),
  TraceRecord.compressionDecision(
    index: 4,
    beforeTokens: 100,
    afterTokens: 30,
    retainedMessages: 3,
    droppedMessages: 7,
  ),
  TraceRecord.sessionClosed(index: 5, durationMs: 500),
];

void main() {
  test('all metadata kinds encode as one bounded line and round-trip', () {
    for (final record in _records()) {
      final line = encodeTraceRecordJsonLine(record);
      expect(line, isNot(contains('\n')));
      expect(utf8.encode(line).length, lessThanOrEqualTo(4096));
      final decoded = decodeTraceRecordJsonLine(line);
      expect(decoded.index, record.index);
      expect(decoded.kind, record.kind);
      expect(decoded.timestamp, record.timestamp);
      expect(decoded.inputTokens, record.inputTokens);
      expect(decoded.afterTokens, record.afterTokens);
    }
  });

  test('duplicate top-level keys and escaped aliases are rejected', () {
    final valid = encodeTraceRecordJsonLine(_records().first);
    expect(
      () => decodeTraceRecordJsonLine(
        '${valid.substring(0, valid.length - 1)},"index":9}',
      ),
      throwsA(isA<FormatException>()),
    );
    final alias = valid.replaceFirst(
      '"profile_id"',
      '"profile_id":"first","profile_i\\u0064"',
    );
    // The original profile_id remains after the inserted alias; that is also a
    // duplicate. Either way the decoder must reject without collapsing keys.
    expect(
      () => decodeTraceRecordJsonLine(alias),
      throwsA(isA<FormatException>()),
    );
  });

  test(
    'rejects oversized lines embedded newlines and multiple JSON values',
    () {
      expect(
        () => decodeTraceRecordJsonLine(' ' * 4097),
        throwsA(isA<FormatException>()),
      );
      final valid = encodeTraceRecordJsonLine(_records().first);
      expect(
        () => decodeTraceRecordJsonLine('$valid\n${_records().first.index}'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => decodeTraceRecordJsonLine('$valid {}'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => decodeTraceRecordJsonLine('$valid\n'),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test('rejects non-object malformed unknown and raw-content fields', () {
    for (final line in ['', '[]', 'null', '"x"', '{', '{"version":1}']) {
      expect(
        () => decodeTraceRecordJsonLine(line),
        throwsA(isA<FormatException>()),
        reason: line,
      );
    }
    final withRaw = traceRecordToJsonMap(_records().first)
      ..['prompt'] = 'must not be accepted';
    expect(
      () => decodeTraceRecordJsonLine(jsonEncode(withRaw)),
      throwsA(isA<FormatException>()),
    );
  });

  test('large optional metadata uses the same 4 KiB line bound', () {
    final record = TraceRecord.modelRequest(
      index: 0,
      profileId: 'p' * 128,
      promptProfileId: 'q' * 128,
    );
    final line = encodeTraceRecordJsonLine(record);
    expect(utf8.encode(line).length, lessThanOrEqualTo(4096));
    final padded = '${' ' * 4000}$line';
    expect(
      () => decodeTraceRecordJsonLine(padded),
      throwsA(isA<FormatException>()),
    );
  });
}
