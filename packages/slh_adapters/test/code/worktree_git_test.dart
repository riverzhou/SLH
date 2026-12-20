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
  final root = Directory.systemTemp.createTempSync('slh-worktree-git-');
  _gitOk(root.path, ['init', '-q']);
  _gitOk(root.path, ['config', 'user.email', 'slh-test@example.invalid']);
  _gitOk(root.path, ['config', 'user.name', 'SLH Test']);
  _gitOk(root.path, ['config', 'commit.gpgsign', 'false']);
  File(p.join(root.path, 'README.md')).writeAsStringSync('hello\n');
  _gitOk(root.path, ['add', 'README.md']);
  _gitOk(root.path, ['commit', '-q', '-m', 'init']);
  return root.path;
}

void main() {
  test('git_status and git_diff can observe an isolated worktree', () async {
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
    File(p.join(worktreePath, 'README.md'))
        .writeAsStringSync('changed in worktree\n');

    final status = await tools['git_status']!.call({
      'workdir': '.slh-worktrees/probe',
    });
    expect(status.isError, isFalse, reason: status.text);
    expect(status.text, contains('slh/probe'));
    expect(status.text, contains('README.md'));
    final mainStatus = await tools['git_status']!.call({});
    expect(mainStatus.isError, isFalse, reason: mainStatus.text);
    expect(mainStatus.text, isNot(contains('README.md')));

    final diff = await tools['git_diff']!.call({
      'workdir': '.slh-worktrees/probe',
    });
    expect(diff.isError, isFalse, reason: diff.text);
    expect(diff.text, contains('-hello'));
    expect(diff.text, contains('+changed in worktree'));
    final pathDiff = await tools['git_diff']!.call({
      'workdir': '.slh-worktrees/probe',
      'path': 'README.md',
    });
    expect(pathDiff.isError, isFalse, reason: pathDiff.text);
    expect(pathDiff.text, contains('+changed in worktree'));

    _gitOk(worktreePath, ['add', 'README.md']);
    final staged = await tools['git_diff']!.call({
      'workdir': '.slh-worktrees/probe',
      'staged': true,
    });
    expect(staged.isError, isFalse, reason: staged.text);
    expect(staged.text, contains('+changed in worktree'));

    final missing = await tools['git_diff']!.call({
      'workdir': '.slh-worktrees/probe',
      'path': 'nope.txt',
    });
    expect(missing.isError, isTrue);
    expect(missing.text, contains('does not exist'));
    final outsideWorkdir = await tools['git_diff']!.call({
      'workdir': '.slh-worktrees/probe',
      'path': '../../README.md',
    });
    expect(outsideWorkdir.isError, isTrue);
    expect(outsideWorkdir.text, contains('outside workdir'));

    // Default git_diff still works relative to the main workspace root.
    File(p.join(root, 'README.md')).writeAsStringSync('main change\n');
    final mainDiff = await tools['git_diff']!.call({'path': 'README.md'});
    expect(mainDiff.isError, isFalse, reason: mainDiff.text);
    expect(mainDiff.text, contains('+main change'));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('git_status and git_diff reject bad workdir values', () async {
    final root = _createRepo();
    addTearDown(() {
      try {
        Directory(root).deleteSync(recursive: true);
      } on Object {
        // Best effort test cleanup.
      }
    });
    final tools = _tools(root);
    for (final name in [
      'git_status',
      'git_diff',
      'git_log',
      'git_show',
      'git_blame',
      'git_branch_list',
      'git_tag_list',
      'git_merge_base',
    ]) {
      final missing = await tools[name]!.call({'workdir': 'lib/nope'});
      expect(missing.isError, isTrue, reason: name);
      expect(missing.text, contains('does not exist'));
      final file = await tools[name]!.call({'workdir': 'README.md'});
      expect(file.isError, isTrue, reason: name);
      expect(file.text, contains('not a directory'));
      final escape = await tools[name]!.call({'workdir': '../outside'});
      expect(escape.isError, isTrue, reason: name);
      expect(escape.text, contains('outside the workspace'));
      final wrong = await tools[name]!.call({'workdir': 42});
      expect(wrong.isError, isTrue, reason: name);
      expect(wrong.text, contains('non-empty workspace-relative directory'));
    }
  });
}
