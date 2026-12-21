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
      expect(
        createReadOnlyWorkspaceTools(root.path).map((tool) => tool.spec.name),
        isNot(contains('capability_manifest_catalog')),
      );
      expect(
        createCodingWorkspaceTools(root.path).map((tool) => tool.spec.name),
        isNot(contains('capability_manifest_catalog')),
      );
      for (final name in [
        'capability_manifest_stage',
        'capability_manifest_staged',
      ]) {
        expect(
          createReadOnlyWorkspaceTools(root.path).map((tool) => tool.spec.name),
          isNot(contains(name)),
        );
        expect(
          createCodingWorkspaceTools(root.path).map((tool) => tool.spec.name),
          isNot(contains(name)),
        );
      }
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

  test(
    'enabled catalog audits explicit manifests read-only without raw content',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-manifest-catalog-');
      addTearDown(() => root.deleteSync(recursive: true));
      final base = (jsonDecode(_validJson()) as Map).cast<String, Object?>();
      File(p.join(root.path, 'alpha.json'))
          .writeAsStringSync(jsonEncode({...base, 'id': 'catalog.alpha'}));
      File(p.join(root.path, 'beta.json'))
          .writeAsStringSync(jsonEncode({...base, 'id': 'catalog.beta'}));
      final alpha = File(p.join(root.path, 'alpha.json'));
      final beta = File(p.join(root.path, 'beta.json'));
      final alphaHash = sha256.convert(alpha.readAsBytesSync()).toString();
      final betaHash = sha256.convert(beta.readAsBytesSync()).toString();
      final tools = {
        for (final tool in createCodingWorkspaceTools(
          root.path,
          environment: const {},
          capabilityManifestRead: true,
        ))
          tool.spec.name: tool,
      };
      final catalog = tools['capability_manifest_catalog']!;
      expect(catalog.spec.readOnly, isTrue);
      final result = await catalog.call({
        'paths': ['beta.json', 'alpha.json'],
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('manifests: 2'));
      expect(result.text, contains('NOT installed, enabled or executed'));
      expect(result.text, contains('file: alpha.json sha256:$alphaHash'));
      expect(result.text, contains('file: beta.json sha256:$betaHash'));
      expect(
        result.text,
        contains('id: catalog.alpha version: 3 kind: custom'),
      );
      expect(result.text, contains('id: catalog.beta version: 3 kind: custom'));
      expect(
        result.text.indexOf('alpha.json'),
        lessThan(result.text.indexOf('beta.json')),
      );
      expect(result.text, isNot(contains('RAW_PROMPT_SENTINEL')));
      expect(result.text, isNot(contains('RAW_EVIDENCE_SENTINEL')));
      expect(result.text, isNot(contains('RAW_LIMITATION_SENTINEL')));
      expect(sha256.convert(alpha.readAsBytesSync()).toString(), alphaHash);
      expect(sha256.convert(beta.readAsBytesSync()).toString(), betaHash);
      expect(tools.keys, isNot(contains('install_plugin')));

      final duplicate = await catalog.call({
        'paths': ['alpha.json', 'alpha.json'],
      });
      expect(duplicate.isError, isTrue);
      expect(duplicate.text, contains('duplicate manifest files'));
      final empty = await catalog.call({'paths': <String>[]});
      expect(empty.isError, isTrue);
      final tooMany = await catalog.call({
        'paths': List<String>.filled(9, 'alpha.json'),
      });
      expect(tooMany.isError, isTrue);
      final wrongType = await catalog.call({'paths': 'alpha.json'});
      expect(wrongType.isError, isTrue);
      File(p.join(root.path, 'alpha-copy.json'))
          .writeAsStringSync(jsonEncode({...base, 'id': 'catalog.alpha'}));
      final duplicateId = await catalog.call({
        'paths': ['alpha.json', 'alpha-copy.json'],
      });
      expect(duplicateId.isError, isTrue);
      expect(duplicateId.text, contains('duplicate manifest id'));
      expect(duplicateId.text, isNot(contains('RAW_PROMPT_SENTINEL')));
    },
  );

  test(
    'capability manifest staging is session-only, disabled and fail-closed',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-manifest-stage-');
      addTearDown(() => root.deleteSync(recursive: true));
      final manifest = File(p.join(root.path, 'alpha.json'))
        ..writeAsStringSync(_validJson());
      final hash = sha256.convert(manifest.readAsBytesSync()).toString();
      final tools = {
        for (final tool in createCodingWorkspaceTools(
          root.path,
          environment: const {},
          capabilityManifestRead: true,
        ))
          tool.spec.name: tool,
      };
      final stage = tools['capability_manifest_stage']!;
      final staged = tools['capability_manifest_staged']!;
      expect(stage.spec.readOnly, isTrue);
      expect(staged.spec.readOnly, isTrue);
      expect(
        (await staged.call(<String, Object?>{})).text,
        contains('staged: 0 of 8'),
      );

      final added = await stage.call({'path': 'alpha.json'});
      expect(added.isError, isFalse, reason: added.text);
      expect(added.text, contains('staged in this session only'));
      expect(
        added.text,
        contains('NOT persistently installed, enabled or executed'),
      );
      expect(added.text, contains('sha256:$hash'));
      expect(
        added.text,
        contains('persist=false; enabled=false; injected=false'),
      );
      final listed = await staged.call(<String, Object?>{});
      expect(listed.isError, isFalse, reason: listed.text);
      expect(listed.text, contains('staged: 1 of 8'));
      expect(listed.text, contains('audit.sample@v3 kind=custom'));
      expect(listed.text, contains('file=alpha.json'));
      expect(listed.text, contains('sha256:$hash'));
      expect(listed.text, contains('enabled=false injected=false'));
      expect(listed.text, isNot(contains('RAW_PROMPT_SENTINEL')));
      expect(listed.text, isNot(contains('RAW_EVIDENCE_SENTINEL')));
      expect(listed.text, isNot(contains('RAW_LIMITATION_SENTINEL')));

      final duplicate = await stage.call({'path': 'alpha.json'});
      expect(duplicate.isError, isTrue);
      expect(duplicate.text, contains('already staged'));
      File(p.join(root.path, 'bad.json')).writeAsStringSync('{"unknown":1}');
      final rejected = await stage.call({'path': 'bad.json'});
      expect(rejected.isError, isTrue);
      expect(rejected.text, contains('Capability manifest rejected:'));

      final freshTools = {
        for (final tool in createCodingWorkspaceTools(
          root.path,
          environment: const {},
          capabilityManifestRead: true,
        ))
          tool.spec.name: tool,
      };
      expect(
        (await freshTools['capability_manifest_staged']!.call(
          <String, Object?>{},
        )).text,
        contains('staged: 0 of 8'),
      );
    },
  );
}
