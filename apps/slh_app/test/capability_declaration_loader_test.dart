import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/capability_declaration_loader.dart';

String _validJson() => jsonEncode({
  'id': 'app.loader.plugin',
  'display_name': 'Installed declaration',
  'version': 4,
  'kind': 'custom',
  'description': 'Declaration only; never executed.',
  'allowed_scopes': ['session'],
  'required_permissions': ['read:fixture'],
  'max_prompt_tokens': 100,
  'max_tool_schema_tokens': 50,
  'max_per_turn_calls': 2,
  'max_concurrent_calls': 1,
  'max_output_tokens': 200,
  'prompt_fragments': [
    {
      'id': 'app.fragment',
      'version': 1,
      'content': 'RAW_PROMPT_SENTINEL',
      'token_cost': 8,
    },
  ],
  'quality_evidence': 'RAW_EVIDENCE_SENTINEL',
  'known_limitations': ['RAW_LIMITATION_SENTINEL'],
});

void main() {
  test(
    'app capability declaration loader maps installed metadata only',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-cap-viewer-');
      addTearDown(() => root.deleteSync(recursive: true));
      final workspace = Directory(
        '${root.path}${Platform.pathSeparator}workspace',
      )..createSync();
      final storeRoot = Directory('${root.path}${Platform.pathSeparator}store');
      File('${workspace.path}${Platform.pathSeparator}manifest.json')
          .writeAsStringSync(_validJson());
      final installed = CapabilityManifestInstallStore(storeRoot)
          .installFromWorkspace(
            workspaceRoot: workspace.path,
            relativePath: 'manifest.json',
          );
      final records = await loadInstalledCapabilityDeclarations(storeRoot.path);
      expect(records, hasLength(1));
      final record = records.single;
      expect(record.id, 'app.loader.plugin');
      expect(record.version, 4);
      expect(record.kind, 'custom');
      expect(record.sha256Hex, installed.sha256Hex);
      expect(record.storedFileName, installed.storedFileName);
      expect(record.enabled, isFalse);
      expect(record.executed, isFalse);
      expect(
        await loadInstalledCapabilityDeclarations('${root.path}\\absent'),
        isEmpty,
      );
    },
  );
}
