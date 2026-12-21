import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/cli_trace_capture.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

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
  TokenCount countTokens(String text) => TokenCount.localEstimate(text.length);
}

AssembledPrompt _prompt() => AssembledPrompt(
  stablePrefix: 'stable prefix',
  messages: [
    Message(id: 'user-1', role: MessageRole.user, content: 'Say hello'),
  ],
  budget: Budget(contextWindow: 100, maxOutputTokens: 10),
  promptTokens: TokenCount.localEstimate(5),
);

void main() {
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('slh-cli-trace-');
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('CLI trace capture is absent unless explicitly enabled', () {
    final path = '${temp.path}${Platform.pathSeparator}default.slh-trace';
    expect(
      CliTraceCapture.fromEnvironment({
        'SLH_TRACE_EXPORT_PATH': path,
      }, promptProfileId: 'code_readonly.v1'),
      isNull,
    );
    expect(File(path).existsSync(), isFalse);
  });

  test('enabled CLI capture requires an export path before gateway work', () {
    expect(
      () => CliTraceCapture.fromEnvironment({
        'SLH_TRACE_CAPTURE': '1',
      }, promptProfileId: 'code_readonly.v1'),
      throwsArgumentError,
    );
    expect(
      CliTraceCapture.fromEnvironment({
        'SLH_TRACE_CAPTURE': '0',
        'SLH_TRACE_EXPORT_PATH': 'unused',
      }, promptProfileId: 'code_readonly.v1'),
      isNull,
    );
  });

  test(
    'CLI wrapper forwards events and exports only metadata on close',
    () async {
      final path = '${temp.path}${Platform.pathSeparator}cli.slh-trace';
      final events = <ModelEvent>[
        ModelToolCallStarted(
          toolCallId: 'call-1',
          name: 'read_file',
          label: 'RAW_CLI_LABEL_SENTINEL',
          detail: 'RAW_CLI_ARGUMENT_SENTINEL',
        ),
        ModelToolCallFinished(
          toolCallId: 'call-1',
          failed: true,
          output: 'RAW_CLI_OUTPUT_SENTINEL',
        ),
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: Usage(
            promptTokens: TokenCount.providerReported(21),
            completionTokens: TokenCount.providerReported(8),
          ),
        ),
      ];
      final capture = CliTraceCapture.fromEnvironment({
        'SLH_TRACE_CAPTURE': 'yes',
        'SLH_TRACE_EXPORT_PATH': path,
      }, promptProfileId: 'code_workspace.v11')!;
      final inner = _FakeGateway(events);
      final wrapped = capture.wrap(inner);

      expect(wrapped, isNot(same(inner)));
      expect(wrapped.countTokens('abc').value, 3);
      expect(await wrapped.stream(_prompt(), null).toList(), events);
      expect(File(path).existsSync(), isFalse);

      await capture.closeAndExport(inner);

      final records = await readTraceMetadataFile(path);
      expect(records.map((record) => record.kind), [
        TraceEventKind.modelRequest,
        TraceEventKind.toolStarted,
        TraceEventKind.toolFinished,
        TraceEventKind.modelUsage,
        TraceEventKind.sessionClosed,
      ]);
      expect(records[0].profileId, 'cli-legacy-profile');
      expect(records[0].promptProfileId, 'code_workspace.v11');
      expect(records[2].toolName, 'read_file');
      expect(records[2].success, isFalse);
      expect(records[3].inputTokens, 21);
      expect(records[3].outputTokens, 8);
      expect(records[3].tokenSource, TraceTokenSource.providerReported);
      final text = File(path).readAsStringSync();
      for (final raw in [
        'RAW_CLI_LABEL_SENTINEL',
        'RAW_CLI_ARGUMENT_SENTINEL',
        'RAW_CLI_OUTPUT_SENTINEL',
      ]) {
        expect(text, isNot(contains(raw)));
      }
    },
  );

  test('CLI capture preflights an existing target before wrapping', () {
    final path = '${temp.path}${Platform.pathSeparator}existing.slh-trace';
    File(path).writeAsStringSync('USER DATA');
    expect(
      () => CliTraceCapture.fromEnvironment({
        'SLH_TRACE_CAPTURE': 'true',
        'SLH_TRACE_EXPORT_PATH': path,
      }, promptProfileId: 'legacy-prompt'),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('must not already exist'),
        ),
      ),
    );
    expect(File(path).readAsStringSync(), 'USER DATA');
    expect(temp.listSync().map((entity) => entity.path).toList(), [path]);
  });

  test(
    'CLI close still refuses a target that appears after capture preflight',
    () async {
      final path = '${temp.path}${Platform.pathSeparator}appeared.slh-trace';
      final capture = CliTraceCapture.fromEnvironment({
        'SLH_TRACE_CAPTURE': 'true',
        'SLH_TRACE_EXPORT_PATH': path,
      }, promptProfileId: 'legacy-prompt')!;
      final inner = _FakeGateway(const []);
      await capture.wrap(inner).stream(_prompt(), null).toList();
      File(path).writeAsStringSync('USER DATA');

      await expectLater(
        capture.closeAndExport(inner),
        throwsA(isA<FormatException>()),
      );
      expect(File(path).readAsStringSync(), 'USER DATA');
      expect(temp.listSync().map((entity) => entity.path).toList(), [path]);
    },
  );

  test('CLI trace wrapper records actual compression decisions only', () async {
    final path = '${temp.path}${Platform.pathSeparator}compressed.slh-trace';
    final capture = CliTraceCapture.fromEnvironment({
      'SLH_TRACE_CAPTURE': 'true',
      'SLH_TRACE_EXPORT_PATH': path,
    }, promptProfileId: 'code_workspace.v11')!;
    final history = [
      Message(
        id: 'u1',
        role: MessageRole.user,
        content: 'RAW_CLI_HISTORY_SENTINEL',
      ),
      Message(
        id: 'a1',
        role: MessageRole.assistant,
        content: 'RAW_CLI_ASSISTANT_SENTINEL',
      ),
      Message(id: 'u2', role: MessageRole.user, content: 'latest'),
    ];
    final result = CompressionResult(
      messages: [
        Message(
          id: 'summary',
          role: MessageRole.user,
          content:
              '[Summary of the earlier conversation]\nRAW_CLI_SUMMARY_SENTINEL',
        ),
        history.last,
      ],
      wasCompressed: true,
      beforeTokens: TokenCount.localEstimate(180),
      afterTokens: TokenCount.localEstimate(42),
    );
    final manager = _FakeCompressionManager(result);

    final returned = await capture
        .wrapContextManager(manager)
        .maybeCompress(
          history,
          Usage(
            promptTokens: TokenCount.zero,
            completionTokens: TokenCount.zero,
          ),
        );
    await capture.closeAndExport(_FakeGateway(const []));

    expect(identical(returned, result), isTrue);
    final records = await readTraceMetadataFile(path);
    expect(records.map((record) => record.kind), [
      TraceEventKind.compressionDecision,
    ]);
    expect(records.single.beforeTokens, 180);
    expect(records.single.afterTokens, 42);
    expect(records.single.retainedMessages, 2);
    expect(records.single.droppedMessages, 1);
    expect(records.single.tokenSource, TraceTokenSource.localEstimate);
    final text = File(path).readAsStringSync();
    for (final raw in [
      'RAW_CLI_HISTORY_SENTINEL',
      'RAW_CLI_ASSISTANT_SENTINEL',
      'RAW_CLI_SUMMARY_SENTINEL',
    ]) {
      expect(text, isNot(contains(raw)));
    }
  });
}

final class _FakeCompressionManager implements ContextManager {
  _FakeCompressionManager(this.result);

  final CompressionResult result;
  int calls = 0;

  @override
  Future<CompressionResult> maybeCompress(
    List<Message> history,
    Usage usage,
  ) async {
    calls++;
    return result;
  }
}
