import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/chat_bootstrap.dart';
import 'package:slh_app/src/trace_capture.dart';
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
  test(
    'trace capture is absent by default and requires an explicit new path',
    () {
      expect(
        OptInTraceCapture.maybeCreate(
          enabled: false,
          exportPath: null,
          profileId: 'profile',
          promptProfileId: 'prompt',
        ),
        isNull,
      );
      expect(
        () => OptInTraceCapture.maybeCreate(
          enabled: true,
          exportPath: '   ',
          profileId: 'profile',
          promptProfileId: 'prompt',
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'explicit capture forwards events and exports only metadata on close',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-app-trace-');
      addTearDown(() => root.deleteSync(recursive: true));
      final exportPath = '${root.path}${Platform.pathSeparator}ui.slh-trace';
      final events = <ModelEvent>[
        ModelToolCallStarted(
          toolCallId: 'call-1',
          name: 'read_file',
          label: 'RAW_LABEL_SENTINEL',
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
      final capture = OptInTraceCapture.maybeCreate(
        enabled: true,
        exportPath: exportPath,
        profileId: 'cloud-profile',
        promptProfileId: 'code_workspace.v11',
      )!;
      final inner = _FakeGateway(events);
      final wrapped = capture.wrap(inner);
      expect(wrapped.countTokens('abc').value, 3);
      final forwarded = await wrapped.stream(_prompt(), null).toList();
      expect(forwarded, events);
      expect(File(exportPath).existsSync(), isFalse);
      await capture.exportOnClose();
      final loaded = await readTraceMetadataFile(exportPath);
      expect(loaded.map((record) => record.kind), [
        TraceEventKind.modelRequest,
        TraceEventKind.toolStarted,
        TraceEventKind.toolFinished,
        TraceEventKind.modelUsage,
        TraceEventKind.sessionClosed,
      ]);
      expect(loaded[3].inputTokens, 12);
      expect(loaded[3].tokenSource, TraceTokenSource.providerReported);
      expect(capture.droppedRecords, 0);
      final text = File(exportPath).readAsStringSync();
      for (final raw in [
        'RAW_LABEL_SENTINEL',
        'RAW_ARGUMENT_SENTINEL',
        'RAW_OUTPUT_SENTINEL',
      ]) {
        expect(text, isNot(contains(raw)));
      }
    },
  );

  test('capture creation preflights absent target and existing parent', () {
    final root = Directory.systemTemp.createTempSync(
      'slh-app-trace-preflight-',
    );
    addTearDown(() => root.deleteSync(recursive: true));
    final existing = File(
      '${root.path}${Platform.pathSeparator}existing.slh-trace',
    )..writeAsStringSync('USER DATA');
    expect(
      () => OptInTraceCapture.maybeCreate(
        enabled: true,
        exportPath: existing.path,
        profileId: 'profile',
        promptProfileId: 'prompt',
      ),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('must not already exist'),
        ),
      ),
    );
    expect(existing.readAsStringSync(), 'USER DATA');

    final missingParent =
        '${root.path}${Platform.pathSeparator}missing'
        '${Platform.pathSeparator}new.slh-trace';
    expect(
      () => OptInTraceCapture.maybeCreate(
        enabled: true,
        exportPath: missingParent,
        profileId: 'profile',
        promptProfileId: 'prompt',
      ),
      throwsArgumentError,
    );
    expect(
      Directory('${root.path}${Platform.pathSeparator}missing').existsSync(),
      isFalse,
    );

    final directory = Directory(
      '${root.path}${Platform.pathSeparator}directory.slh-trace',
    )..createSync();
    expect(
      () => OptInTraceCapture.maybeCreate(
        enabled: true,
        exportPath: directory.path,
        profileId: 'profile',
        promptProfileId: 'prompt',
      ),
      throwsArgumentError,
    );
  });

  test(
    'export still refuses a destination that appears after capture preflight',
    () async {
      final root = Directory.systemTemp.createTempSync(
        'slh-app-trace-existing-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final exportPath =
          '${root.path}${Platform.pathSeparator}existing.slh-trace';
      final capture = OptInTraceCapture.maybeCreate(
        enabled: true,
        exportPath: exportPath,
        profileId: 'profile',
        promptProfileId: 'prompt',
      )!;
      await capture
          .wrap(_FakeGateway(const []))
          .stream(_prompt(), null)
          .toList();
      File(exportPath).writeAsStringSync('USER DATA');
      await expectLater(
        capture.exportOnClose(),
        throwsA(isA<FormatException>()),
      );
      expect(File(exportPath).readAsStringSync(), 'USER DATA');
      expect(
        root.listSync().map(
          (entity) =>
              entity.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
        ),
        ['existing.slh-trace'],
      );
    },
  );

  test(
    'chat bootstrap wraps only when trace capture is explicitly enabled',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-bootstrap-trace-');
      addTearDown(() => root.deleteSync(recursive: true));
      final exportPath = '${root.path}${Platform.pathSeparator}chat.slh-trace';
      final env = <String, String>{
        'SLH_PROVIDER': 'openai',
        'SLH_MODEL': 'test-model',
        'SLH_BASE_URL': 'http://127.0.0.1:8080/v1',
      };
      final baseline = chatConnectionFromEnvironment(env);
      expect(baseline, isNotNull);
      final baselineType = baseline!.gateway.runtimeType;
      await baseline.close();
      final captured = chatConnectionFromEnvironment({
        ...env,
        'SLH_TRACE_CAPTURE': '1',
        'SLH_TRACE_EXPORT_PATH': exportPath,
      });
      expect(captured, isNotNull);
      expect(captured!.gateway.runtimeType, isNot(baselineType));
      expect(File(exportPath).existsSync(), isFalse);
      await captured.close();
      expect(File(exportPath).existsSync(), isTrue);
      expect(File(exportPath).readAsStringSync(), isEmpty);
    },
  );

  test('chat bootstrap returns null without a wrapped connection on invalid trace config', () {
    final env = <String, String>{
      'SLH_PROVIDER': 'openai',
      'SLH_MODEL': 'test-model',
      'SLH_BASE_URL': 'http://127.0.0.1:8080/v1',
      'SLH_TRACE_CAPTURE': '1',
    };
    expect(chatConnectionFromEnvironment(env), isNull);
  });

  test(
    'chat bootstrap returns null when a trace destination already exists',
    () async {
      final root = Directory.systemTemp.createTempSync(
        'slh-bootstrap-trace-exists-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final existing = File(
        '${root.path}${Platform.pathSeparator}existing.slh-trace',
      )..writeAsStringSync('USER DATA');
      final env = <String, String>{
        'SLH_PROVIDER': 'openai',
        'SLH_MODEL': 'test-model',
        'SLH_BASE_URL': 'http://127.0.0.1:8080/v1',
        'SLH_TRACE_CAPTURE': '1',
        'SLH_TRACE_EXPORT_PATH': existing.path,
      };
      expect(chatConnectionFromEnvironment(env), isNull);
      expect(existing.readAsStringSync(), 'USER DATA');
      expect(root.listSync().map((entity) => entity.path).toList(), [
        existing.path,
      ]);
    },
  );

  test(
    'a real local Responses stream is exported as metadata only on close',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-trace-e2e-');
      addTearDown(() => root.deleteSync(recursive: true));
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final requestedPaths = <String>[];
      server.listen((request) async {
        requestedPaths.add(request.uri.path);
        await request.drain<void>();
        request.response.headers.set(
          HttpHeaders.contentTypeHeader,
          'text/event-stream',
        );
        for (final event in _openAiTextEvents()) {
          request.response.write(event);
        }
        await request.response.close();
      });
      final exportPath = '${root.path}${Platform.pathSeparator}model.slh-trace';
      final connection = chatConnectionFromEnvironment({
        'SLH_PROVIDER': 'openai',
        'SLH_MODEL': 'test-model',
        'SLH_BASE_URL': 'http://127.0.0.1:${server.port}/v1',
        'SLH_TRACE_CAPTURE': '1',
        'SLH_TRACE_EXPORT_PATH': exportPath,
      });
      expect(connection, isNotNull);
      final events = await connection!.gateway.stream(_prompt(), null).toList();
      expect(events.whereType<ModelCompleted>(), hasLength(1));
      final completed = events.whereType<ModelCompleted>().single;
      expect(completed.usage?.promptTokens.value, 11);
      expect(completed.usage?.completionTokens.value, 4);
      expect(requestedPaths, ['/v1/responses']);
      await connection.close();
      final records = await readTraceMetadataFile(exportPath);
      expect(records.map((record) => record.kind), [
        TraceEventKind.modelRequest,
        TraceEventKind.modelUsage,
        TraceEventKind.sessionClosed,
      ]);
      expect(records[1].inputTokens, 11);
      expect(records[1].outputTokens, 4);
      expect(records[1].tokenSource, TraceTokenSource.providerReported);
      final text = File(exportPath).readAsStringSync();
      expect(text, isNot(contains('Hello trace e2e')));
    },
  );

  test(
    'explicit capture includes compression metadata without raw history',
    () async {
      final root = Directory.systemTemp.createTempSync(
        'slh-app-trace-compact-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final exportPath =
          '${root.path}${Platform.pathSeparator}compressed.slh-trace';
      final capture = OptInTraceCapture.maybeCreate(
        enabled: true,
        exportPath: exportPath,
        profileId: 'cloud-profile',
        promptProfileId: 'code_workspace.v11',
      )!;
      final history = [
        Message(
          id: 'u1',
          role: MessageRole.user,
          content: 'RAW_HISTORY_SENTINEL',
        ),
        Message(
          id: 'a1',
          role: MessageRole.assistant,
          content: 'RAW_ASSISTANT_SENTINEL',
        ),
        Message(id: 'u2', role: MessageRole.user, content: 'latest'),
      ];
      final result = CompressionResult(
        messages: [
          Message(
            id: 'summary',
            role: MessageRole.user,
            content:
                '[Summary of the earlier conversation]\nRAW_SUMMARY_SENTINEL',
          ),
          history.last,
        ],
        wasCompressed: true,
        beforeTokens: TokenCount.localEstimate(200),
        afterTokens: TokenCount.localEstimate(45),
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
      await capture
          .wrap(_FakeGateway([ModelTextDelta('RAW_DELTA_SENTINEL')]))
          .stream(_prompt(), null)
          .toList();
      await capture.exportOnClose();

      expect(identical(returned, result), isTrue);
      expect(manager.calls, 1);
      final records = await readTraceMetadataFile(exportPath);
      expect(records.map((record) => record.kind), [
        TraceEventKind.compressionDecision,
        TraceEventKind.modelRequest,
        TraceEventKind.sessionClosed,
      ]);
      expect(records.first.beforeTokens, 200);
      expect(records.first.afterTokens, 45);
      expect(records.first.retainedMessages, 2);
      expect(records.first.droppedMessages, 1);
      expect(records.first.tokenSource, TraceTokenSource.localEstimate);
      final text = File(exportPath).readAsStringSync();
      for (final raw in [
        'RAW_HISTORY_SENTINEL',
        'RAW_ASSISTANT_SENTINEL',
        'RAW_SUMMARY_SENTINEL',
        'RAW_DELTA_SENTINEL',
      ]) {
        expect(text, isNot(contains(raw)));
      }
    },
  );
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

List<String> _openAiTextEvents() {
  final events = <Map<String, Object?>>[
    {
      'type': 'response.created',
      'response': {'id': 'resp_trace_test'},
    },
    {
      'type': 'response.output_item.added',
      'output_index': 0,
      'item': {'type': 'message', 'role': 'assistant', 'content': <Object?>[]},
    },
    {
      'type': 'response.output_text.delta',
      'output_index': 0,
      'delta': 'Hello trace e2e',
    },
    {
      'type': 'response.output_item.done',
      'output_index': 0,
      'item': {
        'type': 'message',
        'role': 'assistant',
        'content': [
          {'type': 'output_text', 'text': 'Hello trace e2e'},
        ],
      },
    },
    {
      'type': 'response.completed',
      'response': {
        'id': 'resp_trace_test',
        'status': 'completed',
        'usage': {
          'input_tokens': 11,
          'output_tokens': 4,
          'input_tokens_details': {'cached_tokens': 3},
        },
      },
    },
  ];
  return [
    for (final event in events)
      'event: ${event['type']}\ndata: ${jsonEncode(event)}\n\n',
  ];
}
