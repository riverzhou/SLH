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
}
