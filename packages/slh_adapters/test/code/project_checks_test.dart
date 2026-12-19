import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

void main() {
  test('discovers checks only from real manifests with source labels', () async {
    final root = Directory.systemTemp.createTempSync('slh-checks-');
    addTearDown(() => root.deleteSync(recursive: true));
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
      'name: fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
    );
    File(p.join(root.path, 'package.json')).writeAsStringSync(
      jsonEncode({
        'scripts': {'test': 'bun test', 'lint': 'eslint .', 'deploy': 'no'},
      }),
    );
    File(p.join(root.path, 'pnpm-lock.yaml'))
        .writeAsStringSync('lockfileVersion: 9\n');
    File(p.join(root.path, 'pytest.ini')).writeAsStringSync('[pytest]\n');
    File(p.join(root.path, 'Cargo.toml'))
        .writeAsStringSync('[package]\nname="x"\n');
    File(p.join(root.path, 'go.mod'))
        .writeAsStringSync('module example.invalid/x\n');
    final tools = _tools(root.path);
    final result = await tools['project_checks']!.call({});
    expect(result.isError, isFalse);
    expect(
      result.text,
      contains('dart-analyze [analyze]: `dart analyze` (source: pubspec.yaml)'),
    );
    expect(result.text, contains('dart-test [test]: `dart test`'));
    expect(
      result.text,
      contains(
        'node-test [test]: `pnpm run test` (source: package.json#scripts.test)',
      ),
    );
    expect(result.text, contains('node-lint [lint]: `pnpm run lint`'));
    expect(result.text, isNot(contains('deploy')));
    expect(result.text, contains('python-pytest'));
    expect(result.text, contains('rust-test'));
    expect(result.text, contains('go-test'));
  });

  test('run_check records real pass/fail evidence, hints, exit code and bounded retry', () async {
    final root = Directory.systemTemp.createTempSync('slh-run-check-');
    addTearDown(() => root.deleteSync(recursive: true));
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
      'name: slh_check_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
    );
    Directory(p.join(root.path, 'lib')).createSync();
    File(p.join(root.path, 'lib', 'ok.dart'))
        .writeAsStringSync('int add(int a, int b) => a + b;\n');
    final tools = _tools(root.path);
    final pass = await tools['run_check']!.call({'check_id': 'dart-analyze'});
    expect(pass.isError, isFalse);
    expect(pass.text, contains('check dart-analyze [analyze] — PASS'));
    expect(pass.text, contains('exit code: 0'));
    expect(pass.text, contains('evidence: '));
    final passEvidence = File(
      RegExp(r'evidence: (.+)').firstMatch(pass.text)!.group(1)!.trim(),
    );
    expect(passEvidence.existsSync(), isTrue);
    final passJson =
        jsonDecode(passEvidence.readAsStringSync()) as Map<String, Object?>;
    expect(passJson['passed'], isTrue);
    expect(passJson['exit_code'], 0);
    expect(passJson['attempts'], hasLength(1));
    expect(File(passJson['stdout_log']! as String).existsSync(), isTrue);

    File(p.join(root.path, 'lib', 'bad.dart'))
        .writeAsStringSync('int broken( {\n');
    final fail = await tools['run_check']!.call({
      'check_id': 'dart-analyze',
      'attempts': 2,
      'timeout_ms': 60000,
    });
    expect(fail.isError, isTrue);
    expect(fail.text, contains('check dart-analyze [analyze] — FAIL'));
    expect(fail.text, contains('attempts: 1: exit='));
    expect(fail.text, contains('2: exit='));
    expect(fail.text, contains('failure_hints:'));
    final failEvidence = File(
      RegExp(r'evidence: (.+)').firstMatch(fail.text)!.group(1)!.trim(),
    );
    expect(failEvidence.existsSync(), isTrue);
    final failJson =
        jsonDecode(failEvidence.readAsStringSync()) as Map<String, Object?>;
    expect(failJson['passed'], isFalse);
    expect(failJson['attempts'], hasLength(2));
    expect(failJson['failure_hints'], isNotEmpty);

    final unknown = await tools['run_check']!.call({'check_id': 'nope'});
    expect(unknown.isError, isTrue);
    expect(unknown.text, contains('Unknown check_id'));
  });
}
