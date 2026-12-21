import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

String _validJson({String id = 'vendor.plugin.alpha', int version = 2}) =>
    jsonEncode({
      'id': id,
      'display_name': 'Stored declaration',
      'version': version,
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
          'id': 'vendor.fragment',
          'version': 1,
          'content': 'RAW_PROMPT_SENTINEL',
          'token_cost': 8,
        },
      ],
      'quality_evidence': 'RAW_EVIDENCE_SENTINEL',
      'known_limitations': ['RAW_LIMITATION_SENTINEL'],
    });

void main() {
  test('manifest install store copies validated declaration and lists metadata only', () async {
    final workspace = Directory.systemTemp.createTempSync(
      'slh-store-workspace-',
    );
    final storeRoot = Directory.systemTemp.createTempSync('slh-store-root-');
    addTearDown(() {
      workspace.deleteSync(recursive: true);
      storeRoot.deleteSync(recursive: true);
    });
    final source = File(p.join(workspace.path, 'manifest.json'))
      ..writeAsStringSync(_validJson());
    final sourceBytes = source.readAsBytesSync();
    final sourceHash = sha256.convert(sourceBytes).toString();
    final store = CapabilityManifestInstallStore(storeRoot);
    expect(store.listInstalled(), isEmpty);
    expect(store.readInstalledManifest('vendor.plugin.alpha'), isNull);

    final installed = store.installFromWorkspace(
      workspaceRoot: workspace.path,
      relativePath: 'manifest.json',
    );
    expect(installed.id, 'vendor.plugin.alpha');
    expect(installed.version, 2);
    expect(installed.kind, CapabilityKind.custom);
    expect(installed.sha256Hex, sourceHash);
    expect(installed.sourceRelativePath, 'manifest.json');
    expect(installed.storedFileName, matches(RegExp(r'^[a-f0-9]{64}\.json$')));
    final loaded = store.readInstalledManifest('vendor.plugin.alpha');
    expect(loaded, isNotNull);
    expect(loaded!.id, installed.id);
    expect(loaded.version, 2);
    expect(loaded.requiredPermissions, ['read:fixture']);
    expect(loaded.promptFragments.single.content, 'RAW_PROMPT_SENTINEL');
    expect(source.readAsBytesSync(), orderedEquals(sourceBytes));
    final storedFiles = storeRoot.listSync().whereType<File>().toList();
    expect(storedFiles, hasLength(1));
    expect(storedFiles.single.readAsBytesSync(), orderedEquals(sourceBytes));

    final listed = store.listInstalled();
    expect(listed, hasLength(1));
    expect(listed.single.id, 'vendor.plugin.alpha');
    expect(listed.single.version, 2);
    expect(listed.single.kind, CapabilityKind.custom);
    expect(listed.single.sha256Hex, sourceHash);
    expect(listed.single.storedFileName, installed.storedFileName);
    expect(() {
      store.installFromWorkspace(
        workspaceRoot: workspace.path,
        relativePath: 'manifest.json',
      );
    }, throwsA(isA<FormatException>()));
    expect(store.listInstalled(), hasLength(1));
    expect(store.uninstall('vendor.plugin.unknown'), isFalse);
    expect(store.uninstall('vendor.plugin.alpha'), isTrue);
    expect(store.listInstalled(), isEmpty);
    expect(store.readInstalledManifest('vendor.plugin.alpha'), isNull);
    expect(source.readAsBytesSync(), orderedEquals(sourceBytes));
    expect(store.uninstall('vendor.plugin.alpha'), isFalse);
    final reinstalled = store.installFromWorkspace(
      workspaceRoot: workspace.path,
      relativePath: 'manifest.json',
    );
    expect(reinstalled.id, installed.id);
    expect(store.listInstalled(), hasLength(1));
    final upgradedBytes = utf8.encode(_validJson(version: 3));
    File(p.join(workspace.path, 'manifest-v3.json'))
        .writeAsBytesSync(upgradedBytes);
    final upgraded = store.upgradeFromWorkspace(
      workspaceRoot: workspace.path,
      relativePath: 'manifest-v3.json',
    );
    expect(upgraded.version, 3);
    expect(upgraded.id, installed.id);
    expect(upgraded.sha256Hex, sha256.convert(upgradedBytes).toString());
    expect(store.listInstalled().single.version, 3);
    expect(store.readInstalledManifest('vendor.plugin.alpha')!.version, 3);
    expect(
      File(p.join(storeRoot.path, upgraded.storedFileName)).readAsBytesSync(),
      orderedEquals(upgradedBytes),
    );
    expect(
      storeRoot.listSync().whereType<File>().where(
        (file) => file.path.contains('.slh-'),
      ),
      isEmpty,
    );
    expect(() {
      store.upgradeFromWorkspace(
        workspaceRoot: workspace.path,
        relativePath: 'manifest.json',
      );
    }, throwsA(isA<FormatException>()));
    expect(store.listInstalled().single.version, 3);
  });

  test(
    'manifest install store rejects escapes invalid data and tampered records',
    () async {
      final parent = Directory.systemTemp.createTempSync('slh-store-boundary-');
      final workspace = Directory(p.join(parent.path, 'workspace'))
        ..createSync();
      final storeRoot = Directory(p.join(parent.path, 'store'));
      addTearDown(() => parent.deleteSync(recursive: true));
      File(p.join(parent.path, 'outside.json')).writeAsStringSync(_validJson());
      final store = CapabilityManifestInstallStore(storeRoot);
      expect(() {
        store.installFromWorkspace(
          workspaceRoot: workspace.path,
          relativePath: '../outside.json',
        );
      }, throwsA(isA<FormatException>()));
      expect(storeRoot.existsSync(), isFalse);

      File(p.join(workspace.path, 'bad.json'))
          .writeAsStringSync('{"unknown":1}');
      expect(() {
        store.installFromWorkspace(
          workspaceRoot: workspace.path,
          relativePath: 'bad.json',
        );
      }, throwsA(isA<FormatException>()));
      expect(storeRoot.existsSync(), isFalse);

      File(p.join(workspace.path, 'large.json')).writeAsStringSync(' ' * 65537);
      expect(() {
        store.installFromWorkspace(
          workspaceRoot: workspace.path,
          relativePath: 'large.json',
        );
      }, throwsA(isA<FormatException>()));
      expect(storeRoot.existsSync(), isFalse);

      File(p.join(workspace.path, 'valid.json'))
          .writeAsStringSync(_validJson());
      final installed = store.installFromWorkspace(
        workspaceRoot: workspace.path,
        relativePath: 'valid.json',
      );
      File(p.join(workspace.path, 'new-id.json'))
          .writeAsStringSync(_validJson(id: 'vendor.plugin.new', version: 3));
      expect(() {
        store.upgradeFromWorkspace(
          workspaceRoot: workspace.path,
          relativePath: 'new-id.json',
        );
      }, throwsA(isA<FormatException>()));
      File(p.join(storeRoot.path, installed.storedFileName))
          .writeAsStringSync('{"unknown":1}');
      expect(() => store.listInstalled(), throwsA(isA<FormatException>()));
      expect(
        () => store.readInstalledManifest('vendor.plugin.alpha'),
        throwsA(isA<FormatException>()),
      );
    },
  );
}
