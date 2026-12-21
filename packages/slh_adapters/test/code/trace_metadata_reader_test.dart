import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  test(
    'reads explicit metadata-only trace file including CRLF without writing',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-trace-reader-');
      addTearDown(() => root.deleteSync(recursive: true));
      final file = File(p.join(root.path, 'session.slh-trace'));
      final records = [
        TraceRecord.modelRequest(
          index: 0,
          profileId: 'profile',
          promptProfileId: 'code_workspace.v11',
        ),
        TraceRecord.modelUsage(
          index: 1,
          inputTokens: 12,
          outputTokens: 3,
          source: TraceTokenSource.localEstimate,
          durationMs: 20,
        ),
        TraceRecord.compressionDecision(
          index: 2,
          beforeTokens: 100,
          afterTokens: 30,
          retainedMessages: 3,
          droppedMessages: 7,
        ),
      ];
      await file.writeAsString(
        '${records.map(encodeTraceRecordJsonLine).join('\r\n')}\r\n',
      );
      final before = sha256.convert(file.readAsBytesSync()).toString();
      final loaded = await readTraceMetadataFile(file.path);
      expect(loaded, hasLength(3));
      expect(loaded.map((record) => record.index), [0, 1, 2]);
      expect(loaded[2].beforeTokens, 100);
      expect(sha256.convert(file.readAsBytesSync()).toString(), before);
      expect(root.listSync().map((entity) => p.basename(entity.path)), [
        'session.slh-trace',
      ]);
    },
  );

  test('empty trace file is valid', () async {
    final root = Directory.systemTemp.createTempSync('slh-trace-empty-');
    addTearDown(() => root.deleteSync(recursive: true));
    final file = File(p.join(root.path, 'empty.trace'));
    await file.writeAsString('');
    expect(await readTraceMetadataFile(file.path), isEmpty);
  });

  test(
    'rejects missing directories invalid UTF-8 and oversized files',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-trace-bads-');
      addTearDown(() => root.deleteSync(recursive: true));
      await expectLater(
        readTraceMetadataFile(p.join(root.path, 'missing.trace')),
        throwsA(isA<FileSystemException>()),
      );
      await expectLater(
        readTraceMetadataFile(root.path),
        throwsA(isA<FormatException>()),
      );
      final invalid = File(p.join(root.path, 'invalid.trace'));
      await invalid.writeAsBytes([0x7B, 0xFF, 0x7D]);
      await expectLater(
        readTraceMetadataFile(invalid.path),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('not valid UTF-8'),
          ),
        ),
      );
      final large = File(p.join(root.path, 'large.trace'))
        ..writeAsBytesSync(List.filled(maxTraceRecordTotalBytes + 1, 0x20));
      await expectLater(
        readTraceMetadataFile(large.path),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('1 MiB byte bound'),
          ),
        ),
      );
    },
  );

  test(
    'malformed records duplicate indexes and line overflow are rejected',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-trace-badlines-');
      addTearDown(() => root.deleteSync(recursive: true));
      final missingIndex = File(p.join(root.path, 'missing-index.trace'));
      await missingIndex.writeAsString(
        '{"version":"slh.trace.v1","kind":"session_closed"}\n',
      );
      await expectLater(
        readTraceMetadataFile(missingIndex.path),
        throwsA(isA<FormatException>()),
      );
      final duplicate = File(p.join(root.path, 'duplicate.trace'));
      final line = encodeTraceRecordJsonLine(
        TraceRecord.sessionClosed(index: 1),
      );
      await duplicate.writeAsString('$line\n$line\n');
      await expectLater(
        readTraceMetadataFile(duplicate.path),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('non-increasing index'),
          ),
        ),
      );
      final longLine = File(p.join(root.path, 'long-line.trace'));
      await longLine.writeAsString(' ' * 4097);
      await expectLater(
        readTraceMetadataFile(longLine.path),
        throwsA(isA<FormatException>()),
      );
    },
  );
}
