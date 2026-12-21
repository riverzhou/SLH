import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Directory _fixture(String manifest) {
  final root = Directory.systemTemp.createTempSync('slh-manifest-audit-');
  File(p.join(root.path, 'manifest.json')).writeAsStringSync(manifest);
  return root;
}

String _validJson() => jsonEncode({
  'id': 'audit.sample',
  'display_name': 'Audit sample',
  'version': 3,
  'kind': 'custom',
  'description': 'Declaration only; not a plugin.',
  'allowed_scopes': ['session', 'task'],
  'required_permissions': ['read:fixture'],
  'max_prompt_tokens': 100,
  'max_tool_schema_tokens': 50,
  'max_per_turn_calls': 2,
  'max_concurrent_calls': 1,
  'max_output_tokens': 200,
  'prompt_fragments': [
    {
      'id': 'audit.fragment',
      'version': 2,
      'content': 'RAW_PROMPT_SENTINEL',
      'token_cost': 12,
    },
  ],
  'quality_evidence': 'RAW_EVIDENCE_SENTINEL',
  'known_limitations': ['RAW_LIMITATION_SENTINEL'],
});

void main() {
  test(
    'manifest audit is absent by default in both read-only and edit sets',
    () {
      final root = Directory.systemTemp.createTempSync('slh-manifest-gate-');
      addTearDown(() => root.deleteSync(recursive: true));
      expect(
        createReadOnlyWorkspaceTools(root.path).map((tool) => tool.spec.name),
        isNot(contains('capability_manifest_audit')),
      );
      expect(
        createCodingWorkspaceTools(root.path).map((tool) => tool.spec.name),
        isNot(contains('capability_manifest_audit')),
      );
    },
  );

  test(
    'enabled audit returns bounded declaration summary without raw content',
    () async {
      final root = _fixture(_validJson());
      addTearDown(() => root.deleteSync(recursive: true));
      final source = File(p.join(root.path, 'manifest.json'));
      final before = sha256.convert(source.readAsBytesSync()).toString();
      final tools = {
        for (final tool in createCodingWorkspaceTools(
          root.path,
          environment: const {},
          capabilityManifestRead: true,
        ))
          tool.spec.name: tool,
      };
      final tool = tools['capability_manifest_audit']!;
      expect(tool.spec.readOnly, isTrue);
      final result = await tool.call({'path': 'manifest.json'});
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('NOT installed, enabled or executed'));
      expect(result.text, contains('file: manifest.json sha256:$before'));
      expect(result.text, contains('id: audit.sample version: 3 kind: custom'));
      expect(result.text, contains('allowed_scopes: session, task'));
      expect(result.text, contains('required_permissions: read:fixture'));
      expect(
        result.text,
        contains(
          'budget: prompt<=100 tool_schema<=50 per_turn_calls<=2 '
          'concurrent<=1 output<=200',
        ),
      );
      expect(
        result.text,
        contains('prompt_fragments: 1 (audit.fragment@v2) declared_tokens=12'),
      );
      expect(result.text, contains('quality_evidence_chars: 21'));
      expect(result.text, contains('known_limitations_count: 1'));
      expect(result.text, contains('default_enabled: false'));
      expect(result.text, isNot(contains('RAW_PROMPT_SENTINEL')));
      expect(result.text, isNot(contains('RAW_EVIDENCE_SENTINEL')));
      expect(result.text, isNot(contains('RAW_LIMITATION_SENTINEL')));
      expect(source.readAsBytesSync(), isNotEmpty);
      expect(sha256.convert(source.readAsBytesSync()).toString(), before);
      expect(
        tools.keys,
        isNot(contains('install_plugin')),
        reason: 'Audit must not add install/enable/execute tools.',
      );
    },
  );

  test(
    'rejects duplicate JSON keys and malformed declarations without echo',
    () async {
      final valid = _validJson();
      final duplicate =
          '${valid.substring(0, valid.length - 1)}, "id":"other"}';
      final root = _fixture(duplicate);
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = {
        for (final tool in createCodingWorkspaceTools(
          root.path,
          environment: const {},
          capabilityManifestRead: true,
        ))
          tool.spec.name: tool,
      };
      final rejected = await tools['capability_manifest_audit']!.call({
        'path': 'manifest.json',
      });
      expect(rejected.isError, isTrue);
      expect(rejected.text, contains('Capability manifest rejected:'));
      expect(rejected.text, contains('duplicate key'));
      expect(rejected.text, isNot(contains('audit.sample')));
      File(p.join(root.path, 'bad.json')).writeAsStringSync('{"unknown":1}');
      final unknown = await tools['capability_manifest_audit']!.call({
        'path': 'bad.json',
      });
      expect(unknown.isError, isTrue);
      expect(unknown.text, contains('unknown field'));
      expect(unknown.text, isNot(contains('"unknown"')));
    },
  );

  test(
    'rejects escapes directories missing files invalid UTF-8 and oversize',
    () async {
      final root = _fixture(_validJson());
      final parent = Directory.systemTemp.createTempSync(
        'slh-manifest-parent-',
      );
      addTearDown(() {
        root.deleteSync(recursive: true);
        parent.deleteSync(recursive: true);
      });
      File(p.join(parent.path, 'outside.json')).writeAsStringSync(_validJson());
      final tools = {
        for (final tool in createCodingWorkspaceTools(
          root.path,
          environment: const {},
          capabilityManifestRead: true,
        ))
          tool.spec.name: tool,
      };
      final tool = tools['capability_manifest_audit']!;
      for (final path in ['../outside.json', 'missing.json', '.']) {
        final result = await tool.call({'path': path});
        expect(result.isError, isTrue, reason: '$path: ${result.text}');
      }
      File(p.join(root.path, 'invalid.json'))
          .writeAsBytesSync([0x7B, 0xFF, 0x7D]);
      final invalidUtf8 = await tool.call({'path': 'invalid.json'});
      expect(invalidUtf8.isError, isTrue);
      expect(invalidUtf8.text, contains('not valid UTF-8'));
      File(p.join(root.path, 'large.json')).writeAsStringSync(' ' * 65537);
      final large = await tool.call({'path': 'large.json'});
      expect(large.isError, isTrue);
      expect(large.text, contains('exceeds the 64 KiB bound'));
    },
  );
}
