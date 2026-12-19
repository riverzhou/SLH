import 'dart:io';

import 'package:agentic_harness/testing.dart';
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_adapters/src/harness/harness_model_gateway.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  test('read-only code tools run a real multi-step fake-model tool loop', () async {
    final dir = Directory.systemTemp.createTempSync('slh-tool-loop-');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(p.join(dir.path, 'answer.txt')).writeAsStringSync('fact=7\n');
    final tools = createReadOnlyWorkspaceTools(dir.path);
    final client = FakeModelClient([
      FakeTurn.tools([
        const FakeToolCall('call-read-1', 'read_file', {
          'path': 'answer.txt',
          'limit': 10,
        }),
      ]),
      FakeTurn.text('The file contains fact=7.'),
    ]);
    final gateway = HarnessModelGateway(modelClient: client, codeTools: tools);
    final budget = Budget(contextWindow: 4096, maxOutputTokens: 512);
    final prompt = AssembledPrompt(
      stablePrefix: 'Read-only code test.',
      messages: [
        Message(id: 'm-1', role: MessageRole.user, content: 'Read answer.txt'),
      ],
      budget: budget,
      promptTokens: TokenCount.localEstimate(20),
    );

    final events = await gateway.stream(prompt, null).toList();

    expect(client.requests, hasLength(2));
    expect(
      client.requests.first.tools.map((tool) => tool.name),
      containsAll(['read_file', 'grep', 'glob', 'git_status']),
    );
    final started = events.whereType<ModelToolCallStarted>().single;
    expect(started.name, 'read_file');
    expect(started.label, '读取文件');
    final finished = events.whereType<ModelToolCallFinished>().single;
    expect(finished.failed, isFalse);
    expect(finished.output, contains('fact=7'));
    expect(finished.output, contains('answer.txt'));
    expect(
      events.whereType<ModelTextDelta>().map((e) => e.text).join(),
      contains('fact=7'),
    );
    expect(events.last, isA<ModelCompleted>());
    // The second request is the continuation after the real tool result.
    expect(client.requests.last.tools, isNotEmpty);
    // Code tools are annotation read-only; no approval path is needed in the
    // standard policy, and no subagent becomes available merely by adding them.
    expect(events.whereType<ModelSubagentStarted>(), isEmpty);
  });

  test('edit and bash tools complete a real multi-step coding loop', () async {
    final dir = Directory.systemTemp.createTempSync('slh-edit-loop-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File(p.join(dir.path, 'value.txt'));
    file.writeAsStringSync('value=2\n');
    final tools = createCodingWorkspaceTools(dir.path);
    final client = FakeModelClient([
      FakeTurn.tools([
        const FakeToolCall('call-read', 'read_file', {'path': 'value.txt'}),
      ]),
      FakeTurn.tools([
        const FakeToolCall('call-edit', 'edit_file', {
          'path': 'value.txt',
          'old_string': 'value=2',
          'new_string': 'value=3',
        }),
      ]),
      FakeTurn.tools([
        const FakeToolCall('call-bash', 'bash', {
          'command': r'cat value.txt; test "$(cat value.txt)" = "value=3"',
        }),
      ]),
      FakeTurn.text('Changed value.txt to value=3 and verified it.'),
    ]);
    final gateway = HarnessModelGateway(modelClient: client, codeTools: tools);
    final prompt = AssembledPrompt(
      stablePrefix: 'C2 code loop test.',
      messages: [
        Message(id: 'm-1', role: MessageRole.user, content: 'Make value=3'),
      ],
      budget: Budget(contextWindow: 4096, maxOutputTokens: 512),
      promptTokens: TokenCount.localEstimate(20),
    );

    final events = await gateway.stream(prompt, null).toList();

    expect(file.readAsStringSync(), 'value=3\n');
    expect(client.requests, hasLength(4));
    expect(events.whereType<ModelToolCallStarted>().map((e) => e.name), [
      'read_file',
      'edit_file',
      'bash',
    ]);
    final finished = events.whereType<ModelToolCallFinished>().toList();
    expect(finished, hasLength(3));
    expect(finished.every((event) => !event.failed), isTrue);
    expect(finished.last.output, contains('exit code: 0'));
    expect(
      events.whereType<ModelTextDelta>().map((e) => e.text).join(),
      contains('verified'),
    );
    expect(events.last, isA<ModelCompleted>());
  });
}
