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

  test(
    'export refuses an existing destination without replacing its data',
    () async {
      final root = Directory.systemTemp.createTempSync(
        'slh-app-trace-existing-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final exportPath =
          '${root.path}${Platform.pathSeparator}existing.slh-trace';
      File(exportPath).writeAsStringSync('USER DATA');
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
}
