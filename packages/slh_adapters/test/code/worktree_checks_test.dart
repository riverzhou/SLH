import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

void _gitOk(String root, List<String> args) {
  final result = Process.runSync('git', args, workingDirectory: root);
  expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
}

String _createRepo() {
  final root = Directory.systemTemp.createTempSync('slh-worktree-checks-');
  _gitOk(root.path, ['init', '-q']);
  _gitOk(root.path, ['config', 'user.email', 'slh-test@example.invalid']);
  _gitOk(root.path, ['config', 'user.name', 'SLH Test']);
  _gitOk(root.path, ['config', 'commit.gpgsign', 'false']);
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_worktree_check_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'lib', 'good.dart'))
      .writeAsStringSync('int add(int a, int b) => a + b;\n');
  _gitOk(root.path, ['add', '.']);
  _gitOk(root.path, ['commit', '-q', '-m', 'init']);
  return root.path;
}

void main() {
  test('project_checks and run_check can target an isolated worktree', () async {
    if (resolveBashExecutable() == null) return;
    if (resolveDartExecutable() == null) return;
    final root = _createRepo();
    addTearDown(() {
      try {
        final wt = p.join(root, '.slh-worktrees', 'probe');
        if (Directory(wt).existsSync()) {
          Process.runSync('git', [
            'worktree',
            'remove',
            '--force',
            wt,
          ], workingDirectory: root);
        }
      } on Object {
        // Best effort test cleanup.
      }
      try {
        Directory(root).deleteSync(recursive: true);
      } on Object {
        // Best effort test cleanup.
      }
    });
    final tools = _tools(root);
    final created = await tools['worktree_create']!.call({'name': 'probe'});
    expect(created.isError, isFalse, reason: created.text);
    final worktreePath = p.join(root, '.slh-worktrees', 'probe');

    final workdirChecks = await tools['project_checks']!.call({
      'workdir': '.slh-worktrees/probe',
    });
    expect(workdirChecks.isError, isFalse, reason: workdirChecks.text);
    expect(workdirChecks.text, contains('workdir: .slh-worktrees/probe'));
    expect(workdirChecks.text, contains('dart-analyze [analyze]'));

    final defaultChecks = await tools['project_checks']!.call({});
    expect(defaultChecks.isError, isFalse, reason: defaultChecks.text);
    expect(defaultChecks.text, isNot(contains('workdir: ')));
    expect(defaultChecks.text, contains('dart-analyze [analyze]'));

    File(p.join(worktreePath, 'lib', 'good.dart'))
        .writeAsStringSync('int add( {\n');
    final failed = await tools['run_check']!.call({
      'check_id': 'dart-analyze',
      'workdir': '.slh-worktrees/probe',
      'timeout_ms': 60000,
    });
    expect(failed.isError, isTrue, reason: failed.text);
    expect(failed.text, contains('check dart-analyze [analyze] — FAIL'));
    expect(failed.text, contains('good.dart'));
    final evidenceMatch = RegExp(r'evidence: (.+)').firstMatch(failed.text);
    expect(evidenceMatch, isNotNull, reason: failed.text);
    final evidence = File(evidenceMatch!.group(1)!.trim());
    final json =
        jsonDecode(evidence.readAsStringSync()) as Map<String, Object?>;
    expect(json['passed'], isFalse);
    expect(json['cwd'], p.normalize(worktreePath));
    expect(
      File(p.join(root, 'lib', 'good.dart')).readAsStringSync(),
      'int add(int a, int b) => a + b;\n',
    );
    expect(
      '${Process.runSync('git', ['status', '--porcelain'], workingDirectory: root).stdout}'
          .trim(),
      isEmpty,
    );

    final mainPass = await tools['run_check']!.call({
      'check_id': 'dart-analyze',
      'timeout_ms': 60000,
    });
    expect(mainPass.isError, isFalse, reason: mainPass.text);
    expect(mainPass.text, contains('check dart-analyze [analyze] — PASS'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('project_checks and run_check reject bad workdir values', () async {
    final root = _createRepo();
    addTearDown(() {
      try {
        Directory(root).deleteSync(recursive: true);
      } on Object {
        // Best effort test cleanup.
      }
    });
    final tools = _tools(root);
    for (final name in ['project_checks', 'run_check']) {
      final input = <String, Object?>{'workdir': 'lib/nope'};
      if (name == 'run_check') input['check_id'] = 'dart-analyze';
      final missing = await tools[name]!.call(input);
      expect(missing.isError, isTrue, reason: name);
      expect(missing.text, contains('does not exist'));
      final input2 = <String, Object?>{'workdir': 'lib/good.dart'};
      if (name == 'run_check') input2['check_id'] = 'dart-analyze';
      final file = await tools[name]!.call(input2);
      expect(file.isError, isTrue, reason: name);
      expect(file.text, contains('not a directory'));
      final input3 = <String, Object?>{'workdir': '../outside'};
      if (name == 'run_check') input3['check_id'] = 'dart-analyze';
      final escape = await tools[name]!.call(input3);
      expect(escape.isError, isTrue, reason: name);
      expect(escape.text, contains('outside the workspace'));
      final input4 = <String, Object?>{'workdir': 42};
      if (name == 'run_check') input4['check_id'] = 'dart-analyze';
      final wrong = await tools[name]!.call(input4);
      expect(wrong.isError, isTrue, reason: name);
      expect(wrong.text, contains('non-empty workspace-relative directory'));
      final input5 = <String, Object?>{'workdir': '   '};
      if (name == 'run_check') input5['check_id'] = 'dart-analyze';
      final blank = await tools[name]!.call(input5);
      expect(blank.isError, isTrue, reason: name);
      expect(blank.text, contains('non-empty workspace-relative directory'));
    }
  });
}
