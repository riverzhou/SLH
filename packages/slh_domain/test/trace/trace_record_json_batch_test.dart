import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  test('empty batch is valid and a monotonic metadata batch round-trips', () {
    expect(decodeTraceRecordJsonLines(const []), isEmpty);
    final records = [
      TraceRecord.modelRequest(
        index: 0,
        profileId: 'profile',
        promptProfileId: 'code_workspace.v11',
      ),
      TraceRecord.toolStarted(index: 1, toolName: 'read_file'),
      TraceRecord.toolFinished(
        index: 2,
        toolName: 'read_file',
        success: true,
        durationMs: 3,
      ),
      TraceRecord.sessionClosed(index: 3, durationMs: 10),
    ];
    final decoded = decodeTraceRecordJsonLines(
      records.map(encodeTraceRecordJsonLine),
    );
    expect(decoded.map((record) => record.index), [0, 1, 2, 3]);
    expect(decoded.map((record) => record.kind), records.map((r) => r.kind));
  });

  test('rejects duplicate or decreasing event indexes', () {
    final line = encodeTraceRecordJsonLine(
      TraceRecord.toolStarted(index: 4, toolName: 'read_file'),
    );
    expect(
      () => decodeTraceRecordJsonLines([line, line]),
      throwsA(isA<FormatException>()),
    );
    final earlier = encodeTraceRecordJsonLine(
      TraceRecord.toolFinished(index: 3, toolName: 'read_file', success: true),
    );
    expect(
      () => decodeTraceRecordJsonLines([line, earlier]),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects more than two thousand records', () {
    final lines = [
      for (var i = 0; i <= maxTraceRecordCount; i++)
        encodeTraceRecordJsonLine(TraceRecord.sessionClosed(index: i)),
    ];
    expect(
      () => decodeTraceRecordJsonLines(lines),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('record count bound'),
        ),
      ),
    );
    final max = lines.take(maxTraceRecordCount);
    expect(decodeTraceRecordJsonLines(max), hasLength(2000));
  });

  test('rejects a batch over one MiB before decoding oversized padding', () {
    final lines = <String>[];
    for (var i = 0; i < 260; i++) {
      final valid = encodeTraceRecordJsonLine(
        TraceRecord.sessionClosed(index: i),
      );
      expect(utf8ByteLength(valid), lessThan(4096));
      lines.add(valid.padRight(4090));
    }
    expect(
      () => decodeTraceRecordJsonLines(lines),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('1 MiB byte bound'),
        ),
      ),
    );
  });

  test('rejects malformed lines with a line number but no record echo', () {
    final good = encodeTraceRecordJsonLine(TraceRecord.sessionClosed(index: 0));
    for (final bad in [
      '',
      'RAW_BAD_SENTINEL',
      '{"version":"slh.trace.v1"}',
      '{"version":"slh.trace.v1","index":1,"kind":"session_closed",'
          '"prompt":"RAW_BAD_SENTINEL"}',
    ]) {
      try {
        decodeTraceRecordJsonLines([good, bad]);
        fail('expected rejection');
      } on FormatException catch (error) {
        expect(error.message, contains('record 2 rejected'));
        expect(error.message, isNot(contains('RAW_BAD_SENTINEL')));
      }
    }
  });
}

int utf8ByteLength(String value) =>
    value.codeUnits.fold<int>(0, (sum, unit) => sum + (unit < 0x80 ? 1 : 2));
