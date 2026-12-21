import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/chat_bootstrap.dart';
import 'package:slh_app/src/mcp_plugin_loader.dart';
import 'package:slh_domain/slh_domain.dart';

final class _FakeTool implements SlhAgentTool {
  @override
  SlhToolSpec get spec => const SlhToolSpec(
    name: 'mcp_fake_echo',
    description: 'fake plugin tool',
    inputSchema: {'type': 'object', 'properties': <String, Object?>{}},
  );

  @override
  Future<SlhToolResult> call(Map<String, Object?> input) async =>
      const SlhToolResult(text: 'not called');
}

void main() {
  test('loads only enabled valid MCP configs and skips bad files safely', () {
    final dir = Directory.systemTemp.createTempSync('slh-mcp-config-');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/a-enabled.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.mcp.v1',
        'id': 'fake',
        'name': 'Fake MCP',
        'description': 'local test server',
        'command': 'node',
        'args': ['fake.js'],
        'enabled': true,
        'timeout_seconds': 9,
        'max_tools': 8,
      }),
    );
    File('${dir.path}/b-disabled.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.mcp.v1',
        'id': 'disabled',
        'name': 'Disabled',
        'description': 'not enabled',
        'command': 'node',
      }),
    );
    File('${dir.path}/c-bad.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.mcp.v1',
        'id': 'bad',
        'name': 'Bad',
        'description': 'SECRET_RAW_FIELD',
        'command': 'node',
        'enabled': 'not-bool',
      }),
    );
    File('${dir.path}/d-extra.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.mcp.v1',
        'id': 'extra',
        'name': 'Extra',
        'description': 'SECRET_UNKNOWN_FIELD',
        'command': 'node',
        'enabled': true,
        'unexpected': true,
      }),
    );
    final catalog = loadMcpPlugins(dir);
    expect(catalog.configs.map((config) => config.id), ['fake', 'disabled']);
    expect(catalog.configs.first.enabled, true);
    expect(catalog.configs.first.timeoutSeconds, 9);
    expect(catalog.configs.first.maxTools, 8);
    expect(catalog.configs.last.enabled, false);
    expect(catalog.errors, hasLength(2));
    expect(catalog.errors.join('\n'), isNot(contains('SECRET_')));
  });

  test(
    'extra tools and broker attach without workspace controlled-input tools',
    () {
      final broker = SlhInputApprovalBroker();
      addTearDown(broker.dispose);
      final connection = chatConnectionFromEnvironment(
        const {
          'SLH_PROVIDER': 'openai',
          'SLH_MODEL': 'fake-model',
          'SLH_BASE_URL': 'http://127.0.0.1:9/v1',
          'SLH_API_KEY': 'test-only-key',
        },
        extraTools: [_FakeTool()],
        extraApprovalBroker: broker,
      );
      expect(connection, isNotNull);
      expect(connection!.inputApprovalBroker, same(broker));
      expect(connection.pluginToolNames, ['mcp_fake_echo']);
      expect(connection.codeEditEnabled, false);
      expect(connection.promptProfileId, isNull);
      expect(connection.codeReadOnlyEnabled, false);
    },
  );
}
