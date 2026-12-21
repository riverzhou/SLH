import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/trace_replay_cli.dart';
import 'package:slh_domain/slh_domain.dart';

List<TraceRecord> _records() => [
  TraceRecord.modelRequest(
    index: 0,
    profileId: 'loopback-profile',
    promptProfileId: 'code_workspace.v11',
  ),
  TraceRecord.modelUsage(
    index: 1,
    inputTokens: 11,
    outputTokens: 4,
    source: TraceTokenSource.providerReported,
    durationMs: 25,
  ),
  TraceRecord.toolStarted(index: 2, toolName: 'read_file'),
  TraceRecord.toolFinished(
    index: 3,
    toolName: 'read_file',
    success: true,
    durationMs: 3,
  ),
];

List<String> _entryPaths(Directory root) =>
    root.listSync(recursive: true).map((entity) => entity.path).toList()
      ..sort();

void main() {
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('slh-trace-replay-');
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test(
    'reads an explicit trace without modifying it and prints metadata only',
    () async {
      final target = File(
        '${temp.path}${Platform.pathSeparator}session.slh-trace',
      );
      await writeNewTraceMetadataFile(target.path, _records());
      final bytesBefore = target.readAsBytesSync();
      final modifiedBefore = target.lastModifiedSync();
      final entriesBefore = _entryPaths(temp);
      final out = StringBuffer();
      final err = StringBuffer();

      final code = await runTraceReplayCli([target.path], out: out, err: err);

      expect(code, 0);
      expect(err.toString(), isEmpty);
      final rendered = out.toString();
      expect(rendered, contains('records: 4'));
      expect(rendered, contains('model_usage=1'));
      expect(rendered, contains('tool_finished_ok=1'));
      expect(
        rendered,
        contains(
          '[1] timestamp=unknown model_usage input_tokens=11 '
          'output_tokens=4 source=provider_reported duration_ms=25',
        ),
      );
      expect(rendered, contains('partial traces are not complete sessions'));
      expect(target.readAsBytesSync(), orderedEquals(bytesBefore));
      expect(target.lastModifiedSync(), modifiedBefore);
      expect(_entryPaths(temp), entriesBefore);
    },
  );

  test(
    'rejects malformed trace without echoing raw content or writing',
    () async {
      final target = File('${temp.path}${Platform.pathSeparator}bad.slh-trace');
      const raw =
          'RAW_SECRET_SENTINEL<script>alert(1)</script>\n'
          '{"raw":"RAW_SECRET_SENTINEL"}\n';
      target.writeAsStringSync(raw);
      final entriesBefore = _entryPaths(temp);
      final out = StringBuffer();
      final err = StringBuffer();

      final code = await runTraceReplayCli([target.path], out: out, err: err);

      expect(code, 65);
      expect(out.toString(), isEmpty);
      expect(err.toString(), contains('Trace metadata rejected:'));
      expect(err.toString(), isNot(contains('RAW_SECRET_SENTINEL')));
      expect(err.toString(), isNot(contains('<script>')));
      expect(target.readAsStringSync(), raw);
      expect(_entryPaths(temp), entriesBefore);
    },
  );

  test('usage errors and help never touch a file', () async {
    final out = StringBuffer();
    final err = StringBuffer();

    expect(await runTraceReplayCli(['--help'], out: out, err: err), 0);
    expect(out.toString(), contains('只读 trace 元数据回放'));
    expect(out.toString(), contains('--help'));
    expect(err.toString(), isEmpty);

    for (final arguments in [
      <String>[],
      ['one', 'two'],
      ['--unknown'],
      [''],
    ]) {
      final badOut = StringBuffer();
      final badErr = StringBuffer();
      expect(await runTraceReplayCli(arguments, out: badOut, err: badErr), 64);
      expect(badOut.toString(), isEmpty);
      expect(
        badErr.toString(),
        contains('Expected exactly one local trace file path.'),
      );
    }
  });

  test(
    'missing and non-file inputs return distinct errors without artifacts',
    () async {
      final entriesBefore = _entryPaths(temp);
      final missingOut = StringBuffer();
      final missingErr = StringBuffer();
      final missing = await runTraceReplayCli(
        ['${temp.path}${Platform.pathSeparator}missing.slh-trace'],
        out: missingOut,
        err: missingErr,
      );
      expect(missing, 66);
      expect(missingOut.toString(), isEmpty);
      expect(missingErr.toString(), contains('unavailable'));
      expect(_entryPaths(temp), entriesBefore);

      final dirOut = StringBuffer();
      final dirErr = StringBuffer();
      final directory = await runTraceReplayCli(
        [temp.path],
        out: dirOut,
        err: dirErr,
      );
      expect(directory, 65);
      expect(dirOut.toString(), isEmpty);
      expect(dirErr.toString(), contains('not a regular file'));
      expect(_entryPaths(temp), entriesBefore);
    },
  );

  test(
    '--summary-only omits timeline but validates and summarizes every record',
    () async {
      final target = File(
        '${temp.path}${Platform.pathSeparator}summary.slh-trace',
      );
      await writeNewTraceMetadataFile(target.path, _records());
      final bytesBefore = target.readAsBytesSync();
      final modifiedBefore = target.lastModifiedSync();
      final entriesBefore = _entryPaths(temp);
      for (final arguments in [
        ['--summary-only', target.path],
        [target.path, '--summary-only'],
      ]) {
        final out = StringBuffer();
        final err = StringBuffer();
        expect(
          await runTraceReplayCli(arguments, out: out, err: err),
          0,
          reason: err.toString(),
        );
        expect(err.toString(), isEmpty);
        final rendered = out.toString();
        expect(rendered, contains('records: 4'));
        expect(rendered, contains('model_usage=1'));
        expect(rendered, contains('tool_finished_ok=1'));
        expect(
          rendered,
          contains('tokens: provider_reported input=11 output=4;'),
        );
        expect(rendered, contains('timeline_omitted: true'));
        expect(rendered, isNot(contains('timeline:')));
        expect(rendered, isNot(contains('[1] timestamp=')));
      }
      expect(target.readAsBytesSync(), orderedEquals(bytesBefore));
      expect(target.lastModifiedSync(), modifiedBefore);
      expect(_entryPaths(temp), entriesBefore);

      final bad = File('${temp.path}${Platform.pathSeparator}bad.slh-trace')
        ..writeAsStringSync(
          'RAW_SECRET_SENTINEL\n{"raw":"RAW_SECRET_SENTINEL"}\n',
        );
      final badOut = StringBuffer();
      final badErr = StringBuffer();
      final badCode = await runTraceReplayCli(
        ['--summary-only', bad.path],
        out: badOut,
        err: badErr,
      );
      expect(badCode, 65);
      expect(badOut.toString(), isEmpty);
      expect(badErr.toString(), contains('Trace metadata rejected:'));
      expect(badErr.toString(), isNot(contains('RAW_SECRET_SENTINEL')));
    },
  );

  test(
    '--json emits only fixed-schema metadata aggregates from a validated trace',
    () async {
      final target = File(
        '${temp.path}${Platform.pathSeparator}json.slh-trace',
      );
      await writeNewTraceMetadataFile(target.path, _records());
      final bytesBefore = target.readAsBytesSync();
      final modifiedBefore = target.lastModifiedSync();
      for (final arguments in [
        ['--json', target.path],
        ['--summary-only', target.path, '--json'],
      ]) {
        final out = StringBuffer();
        final err = StringBuffer();
        expect(
          await runTraceReplayCli(arguments, out: out, err: err),
          0,
          reason: err.toString(),
        );
        expect(err.toString(), isEmpty);
        final rendered = out.toString();
        expect(rendered.endsWith('\n'), isTrue);
        expect(rendered, isNot(contains('timeline')));
        expect(rendered, isNot(contains('loopback-profile')));
        expect(rendered, isNot(contains('code_workspace.v11')));
        expect(rendered, isNot(contains('read_file')));
        final decoded = jsonDecode(rendered) as Map<String, Object?>;
        expect(decoded['schema'], 'slh.trace.metadata_summary.v1');
        expect(decoded['scope'], 'loaded_records');
        expect(decoded['record_count'], 4);
        expect(decoded['counts'], {
          'model_request': 1,
          'model_usage': 1,
          'tool_started': 1,
          'tool_finished_ok': 1,
          'tool_finished_failed': 0,
          'compression_decision': 0,
          'session_closed': 0,
        });
        expect(decoded['tokens'], {
          'provider_reported': {'input': 11, 'output': 4},
          'local_estimate': {'input': 0, 'output': 0},
        });
      }
      expect(target.readAsBytesSync(), orderedEquals(bytesBefore));
      expect(target.lastModifiedSync(), modifiedBefore);

      final bad = File(
        '${temp.path}${Platform.pathSeparator}bad-json.slh-trace',
      )..writeAsStringSync('RAW_SECRET_SENTINEL\n');
      final badOut = StringBuffer();
      final badErr = StringBuffer();
      expect(
        await runTraceReplayCli(['--json', bad.path], out: badOut, err: badErr),
        65,
      );
      expect(badOut.toString(), isEmpty);
      expect(badErr.toString(), contains('Trace metadata rejected:'));
      expect(badErr.toString(), isNot(contains('RAW_SECRET_SENTINEL')));
    },
  );

  test(
    '--kind filters timeline only while JSON-incompatible uses exit 64',
    () async {
      final target = File(
        '${temp.path}${Platform.pathSeparator}filter.slh-trace',
      );
      await writeNewTraceMetadataFile(target.path, _records());
      final before = target.readAsBytesSync();
      final out = StringBuffer();
      final err = StringBuffer();
      expect(
        await runTraceReplayCli(
          ['--kind', 'model_usage,tool_finished', target.path],
          out: out,
          err: err,
        ),
        0,
        reason: err.toString(),
      );
      expect(err.toString(), isEmpty);
      expect(out.toString(), contains('records: 4'));
      expect(
        out.toString(),
        contains(
          'timeline_filter: kinds=model_usage,tool_finished '
          '(summary counts still cover all 4 loaded records)',
        ),
      );
      final indexes = RegExp(r'^\[(\d+)\] ', multiLine: true)
          .allMatches(out.toString())
          .map((match) => int.parse(match.group(1)!))
          .toList();
      expect(indexes, [1, 3]);
      expect(out.toString(), isNot(contains('[0] ')));
      expect(out.toString(), isNot(contains('[2] ')));
      expect(out.toString(), isNot(contains('loopback-profile')));

      final emptyOut = StringBuffer();
      final emptyErr = StringBuffer();
      expect(
        await runTraceReplayCli(
          [target.path, '--kind', 'session_closed'],
          out: emptyOut,
          err: emptyErr,
        ),
        0,
        reason: emptyErr.toString(),
      );
      expect(emptyOut.toString(), contains('records: 4'));
      expect(
        emptyOut.toString(),
        contains(
          'timeline_empty_filtered: true (0 matching of 4 loaded metadata records)',
        ),
      );
      expect(
        RegExp(r'^\[[0-9]+\] ', multiLine: true).hasMatch(emptyOut.toString()),
        isFalse,
      );

      for (final args in [
        ['--kind', 'unknown', target.path],
        ['--kind', '', target.path],
        ['--kind', 'model_usage', '--summary-only', target.path],
        ['--kind', 'model_usage', '--json', target.path],
        ['--kind'],
      ]) {
        final badOut = StringBuffer();
        final badErr = StringBuffer();
        expect(await runTraceReplayCli(args, out: badOut, err: badErr), 64);
        expect(badOut.toString(), isEmpty);
        expect(badErr.toString(), isNotEmpty);
      }
      expect(target.readAsBytesSync(), orderedEquals(before));
    },
  );
}
