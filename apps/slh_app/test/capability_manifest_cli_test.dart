import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/capability_manifest_cli.dart';
import 'package:slh_app/src/cli_version.dart';

String _cliDartExecutable() {
  final sep = Platform.pathSeparator;
  final name = Platform.isWindows ? 'dart.exe' : 'dart';
  final cacheDir = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .parent;
  final candidates = <File>[
    File(
      '${cacheDir.path}$sep'
      'dart-sdk$sep'
      'bin$sep$name',
    ),
  ];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    candidates.add(
      File(
        '$flutterRoot$sep'
        'bin$sep'
        'cache$sep'
        'dart-sdk$sep'
        'bin$sep$name',
      ),
    );
  }
  for (final candidate in candidates) {
    if (candidate.existsSync()) return candidate.path;
  }
  return 'dart';
}

String _validJson({String id = 'cli.plugin.alpha', int version = 2}) =>
    jsonEncode({
      'id': id,
      'display_name': 'CLI declaration',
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
          'id': 'cli.fragment',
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
    'capability manifest CLI manages declaration store with safe exits',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-cli-capabilities-');
      addTearDown(() => root.deleteSync(recursive: true));
      final workspace = Directory('${root.path}${Platform.pathSeparator}ws')
        ..createSync();
      final store = '${root.path}${Platform.pathSeparator}store';
      final manifest = File(
        '${workspace.path}${Platform.pathSeparator}manifest.json',
      )..writeAsStringSync(_validJson());
      final sourceBytes = manifest.readAsBytesSync();
      final out = StringBuffer();
      final err = StringBuffer();

      expect(
        await runCapabilityManifestCli(
          [
            '--store',
            store,
            'install',
            workspace.path,
            'manifest.json',
            '--json',
          ],
          out: out,
          err: err,
        ),
        0,
      );
      final installedPayload = (jsonDecode(out.toString()) as Map)
          .cast<String, Object?>();
      expect(installedPayload['schema'], 'slh.capabilities.v1');
      expect(installedPayload['operation'], 'install');
      final installedDeclaration = (installedPayload['declaration']! as Map)
          .cast<String, Object?>();
      expect(installedDeclaration['id'], 'cli.plugin.alpha');
      expect(installedDeclaration['version'], 2);
      expect(installedDeclaration['enabled'], isFalse);
      expect(installedDeclaration['executed'], isFalse);
      expect(out.toString(), isNot(contains('RAW_PROMPT_SENTINEL')));
      out.clear();
      expect(
        await runCapabilityManifestCli(
          ['--store', store, 'list'],
          out: out,
          err: err,
        ),
        0,
      );
      expect(out.toString(), contains('cli.plugin.alpha version=2'));
      out.clear();
      expect(
        await runCapabilityManifestCli(
          ['--store', store, '--json', 'list'],
          out: out,
          err: err,
        ),
        0,
      );
      final payload = (jsonDecode(out.toString()) as Map)
          .cast<String, Object?>();
      expect(payload['schema'], 'slh.capabilities.v1');
      final declarations = [
        for (final item in payload['declarations']! as List)
          (item as Map<Object?, Object?>).cast<String, Object?>(),
      ];
      expect(declarations, hasLength(1));
      expect(declarations.single['id'], 'cli.plugin.alpha');
      expect(declarations.single['version'], 2);
      expect(declarations.single['enabled'], isFalse);
      expect(declarations.single['executed'], isFalse);
      expect(out.toString(), isNot(contains('RAW_PROMPT_SENTINEL')));
      out.clear();
      File('${workspace.path}${Platform.pathSeparator}manifest-v3.json')
          .writeAsStringSync(_validJson(version: 3));
      expect(
        await runCapabilityManifestCli(
          [
            '--store',
            store,
            'upgrade',
            workspace.path,
            'manifest-v3.json',
            '--json',
          ],
          out: out,
          err: err,
        ),
        0,
      );
      final upgradedPayload = (jsonDecode(out.toString()) as Map)
          .cast<String, Object?>();
      expect(upgradedPayload['operation'], 'upgrade');
      expect(
        ((upgradedPayload['declaration']! as Map)
            .cast<String, Object?>())['version'],
        3,
      );
      out.clear();
      expect(
        await runCapabilityManifestCli(
          ['--store', store, 'uninstall', 'cli.plugin.alpha', '--json'],
          out: out,
          err: err,
        ),
        0,
      );
      final uninstallPayload = (jsonDecode(out.toString()) as Map)
          .cast<String, Object?>();
      expect(uninstallPayload['operation'], 'uninstall');
      expect(uninstallPayload['id'], 'cli.plugin.alpha');
      expect(uninstallPayload['removed'], isTrue);
      expect(manifest.readAsBytesSync(), orderedEquals(sourceBytes));
      expect(
        await runCapabilityManifestCli(
          ['--store', store, 'uninstall', 'cli.plugin.alpha'],
          out: out,
          err: err,
        ),
        66,
      );
      expect(await runCapabilityManifestCli(['list'], out: out, err: err), 64);
      File('${workspace.path}${Platform.pathSeparator}bad.json')
          .writeAsStringSync('{"unknown":1}');
      expect(
        await runCapabilityManifestCli(
          ['--store', store, 'install', workspace.path, 'bad.json'],
          out: out,
          err: err,
        ),
        65,
      );
      expect(err.toString(), contains('Capability manifest rejected:'));
      final versionOut = StringBuffer();
      expect(
        await runCapabilityManifestCli(
          ['--version'],
          out: versionOut,
          err: err,
        ),
        0,
      );
      expect(versionOut.toString().trim(), 'slh_capabilities $slhCliVersion');
    },
  );

  test('bundled capability CLI installs and lists a declaration', () async {
    final root = Directory.systemTemp.createTempSync('slh-cli-process-');
    addTearDown(() => root.deleteSync(recursive: true));
    final workspace = Directory('${root.path}${Platform.pathSeparator}ws')
      ..createSync();
    final store = '${root.path}${Platform.pathSeparator}store';
    final source = File(
      '${workspace.path}${Platform.pathSeparator}manifest.json',
    )..writeAsStringSync(_validJson());
    final bytes = source.readAsBytesSync();
    final installed = await Process.run(
      _cliDartExecutable(),
      [
        'run',
        'bin/slh_capabilities.dart',
        '--store',
        store,
        'install',
        workspace.path,
        'manifest.json',
      ],
      workingDirectory: Directory.current.path,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    expect(
      installed.exitCode,
      0,
      reason: '${installed.stdout}\n${installed.stderr}',
    );
    expect(installed.stdout as String, contains('cli.plugin.alpha version=2'));
    expect(installed.stderr as String, isEmpty);
    expect(installed.stdout as String, isNot(contains('RAW_PROMPT_SENTINEL')));
    final listed = await Process.run(
      _cliDartExecutable(),
      ['run', 'bin/slh_capabilities.dart', '--store', store, 'list'],
      workingDirectory: Directory.current.path,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    expect(listed.exitCode, 0, reason: '${listed.stdout}\n${listed.stderr}');
    expect(listed.stdout as String, contains('cli.plugin.alpha version=2'));
    expect(listed.stdout as String, contains('enabled=false executed=false'));
    expect(source.readAsBytesSync(), orderedEquals(bytes));
  });
}
