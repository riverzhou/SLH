import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

List<TraceRecord> _records() => [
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
  TraceRecord.sessionClosed(index: 2, durationMs: 100),
];

void main() {
  test(
    'writes a new metadata-only trace file that the reader round-trips',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-trace-writer-');
      addTearDown(() => root.deleteSync(recursive: true));
      final target = p.join(root.path, 'session.slh-trace');
      await writeNewTraceMetadataFile(target, _records());
      final loaded = await readTraceMetadataFile(target);
      expect(loaded.map((record) => record.index), [0, 1, 2]);
      expect(
        loaded.map((record) => record.kind),
        _records().map((r) => r.kind),
      );
      expect(root.listSync().map((entity) => p.basename(entity.path)), [
        'session.slh-trace',
      ], reason: 'No sibling temp file should remain after success.');
      final text = File(target).readAsStringSync();
      expect(text, isNot(contains('RAW_')));
      expect(text, isNot(contains('prompt_content')));
      expect(text.endsWith('\n'), isTrue);
    },
  );

  test('empty export creates a zero-byte metadata file', () async {
    final root = Directory.systemTemp.createTempSync('slh-trace-empty-write-');
    addTearDown(() => root.deleteSync(recursive: true));
    final target = p.join(root.path, 'empty.slh-trace');
    await writeNewTraceMetadataFile(target, const []);
    expect(File(target).lengthSync(), 0);
    expect(await readTraceMetadataFile(target), isEmpty);
  });

  test(
    'never overwrites an existing destination and leaves it unchanged',
    () async {
      final root = Directory.systemTemp.createTempSync(
        'slh-trace-no-overwrite-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final target = File(p.join(root.path, 'existing.slh-trace'));
      await target.writeAsString('USER DATA');
      await expectLater(
        writeNewTraceMetadataFile(target.path, _records()),
        throwsA(isA<FormatException>()),
      );
      expect(target.readAsStringSync(), 'USER DATA');
      expect(root.listSync().map((entity) => p.basename(entity.path)), [
        'existing.slh-trace',
      ]);
    },
  );

  test('rejects missing parents, directories and too many records without leftovers', () async {
    final root = Directory.systemTemp.createTempSync('slh-trace-writer-bad-');
    addTearDown(() => root.deleteSync(recursive: true));
    final missingParent = p.join(root.path, 'missing', 'trace.jsonl');
    await expectLater(
      writeNewTraceMetadataFile(missingParent, _records()),
      throwsA(isA<FileSystemException>()),
    );
    final directoryTarget = Directory(p.join(root.path, 'directory'))
      ..createSync();
    await expectLater(
      writeNewTraceMetadataFile(directoryTarget.path, _records()),
      throwsA(isA<FormatException>()),
    );
    final tooMany = [
      for (var i = 0; i <= maxTraceRecordCount; i++)
        TraceRecord.sessionClosed(index: i),
    ];
    final target = p.join(root.path, 'too-many.jsonl');
    await expectLater(
      writeNewTraceMetadataFile(target, tooMany),
      throwsA(isA<FormatException>()),
    );
    expect(File(target).existsSync(), isFalse);
    expect(root.listSync().map((entity) => p.basename(entity.path)), [
      'directory',
    ]);
  });
}
