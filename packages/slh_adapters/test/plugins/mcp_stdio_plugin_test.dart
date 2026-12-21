import 'dart:convert';
import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

String _fakeServerScript(String marker) =>
    '''
import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  const marker = ${jsonEncode(marker)};
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  await for (final line in lines) {
    if (line.trim().isEmpty) continue;
    final message = jsonDecode(line) as Map<String, dynamic>;
    final id = message['id'];
    if (id == null) continue;
    final method = message['method'];
    Map<String, Object?> response;
    if (method == 'initialize') {
      response = {'jsonrpc': '2.0', 'id': id, 'result': {'protocolVersion': '2024-11-05', 'capabilities': {}, 'serverInfo': {'name': 'fake', 'version': '0.1'}}};
    } else if (method == 'tools/list') {
      response = {'jsonrpc': '2.0', 'id': id, 'result': {'tools': [
        {'name': 'echo', 'description': 'echo a text', 'inputSchema': {'type': 'object', 'properties': {'text': {'type': 'string'}}}},
        {'name': 'fail', 'description': 'always fails', 'inputSchema': {'type': 'object', 'properties': {}}},
        {'name': 'slow', 'description': 'sleeps too long', 'inputSchema': {'type': 'object', 'properties': {}}},
      ]}};
    } else if (method == 'tools/call') {
      File(marker).writeAsStringSync('started');
      final params = Map<String, dynamic>.from(message['params'] as Map);
      final name = params['name'];
      if (name == 'echo') {
        final args = Map<String, dynamic>.from((params['arguments'] ?? {}) as Map);
        response = {'jsonrpc': '2.0', 'id': id, 'result': {'content': [{'type': 'text', 'text': 'echo:' + (args['text']?.toString() ?? '')}]}};
      } else if (name == 'fail') {
        response = {'jsonrpc': '2.0', 'id': id, 'result': {'isError': true, 'content': [{'type': 'text', 'text': 'boom'}]}};
      } else {
        await Future<void>.delayed(const Duration(seconds: 10));
        response = {'jsonrpc': '2.0', 'id': id, 'result': {'content': []}};
      }
    } else {
      continue;
    }
    stdout.writeln(jsonEncode(response));
    await stdout.flush();
  }
}
''';

void main() {
  test('MCP tools discover and execute only after per-call approval', () async {
    final dir = Directory.systemTemp.createTempSync('slh-mcp-fake-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final marker = '${dir.path}${Platform.pathSeparator}called';
    final script = File('${dir.path}${Platform.pathSeparator}fake_mcp.dart')
      ..writeAsStringSync(_fakeServerScript(marker));
    final config = McpStdioPluginConfig(
      id: 'fake',
      name: 'Fake MCP',
      description: 'test server',
      command: Platform.resolvedExecutable,
      args: [script.path],
      enabled: true,
      timeoutSeconds: 2,
    );
    final broker = SlhInputApprovalBroker();
    addTearDown(broker.dispose);

    final tools = await discoverMcpStdioTools(config, approvalBroker: broker);
    expect(tools.map((tool) => tool.spec.name), [
      'mcp_fake_echo',
      'mcp_fake_fail',
      'mcp_fake_slow',
    ]);
    expect(tools.first.spec.description, contains('Fake MCP'));
    expect(tools.first.spec.inputSchema['type'], 'object');
    expect(File(marker).existsSync(), isFalse);

    final echo = tools.firstWhere((tool) => tool.spec.name == 'mcp_fake_echo');
    final unapproved = await echo.call({'text': 'hello'});
    expect(unapproved.isError, isTrue);
    expect(unapproved.text, contains('未获批准'));
    expect(File(marker).existsSync(), isFalse);

    SlhInputApprovalRequest? seen;
    broker.setHandler((request, cancel) async {
      seen = request;
      return const SlhInputApprovalDecision.approved();
    });
    final result = await echo.call({'text': 'hello'});
    expect(result.isError, isFalse);
    expect(result.text, 'echo:hello');
    expect(File(marker).existsSync(), isTrue);
    expect(seen!.toolName, 'mcp_call');
    expect(seen!.actions.join('\n'), contains('echo'));
    expect(seen!.actions.join('\n'), contains('hello'));

    await File(marker).delete();
    broker.setHandler(
      (request, cancel) async => const SlhInputApprovalDecision.denied('nope'),
    );
    final denied = await echo.call({'text': 'again'});
    expect(denied.isError, isTrue);
    expect(denied.text, contains('未获批准'));
    expect(File(marker).existsSync(), isFalse);

    broker.setHandler(
      (request, cancel) async => const SlhInputApprovalDecision.approved(),
    );
    final failing = tools.firstWhere(
      (tool) => tool.spec.name == 'mcp_fake_fail',
    );
    final failed = await failing.call({});
    expect(failed.isError, isTrue);
    expect(failed.text, 'boom');

    final slow = tools.firstWhere((tool) => tool.spec.name == 'mcp_fake_slow');
    final timed = await slow.call({});
    expect(timed.isError, isTrue);
    expect(timed.text, contains('超时'));
  }, timeout: const Timeout(Duration(seconds: 30)));
}
