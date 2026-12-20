import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

ProcessResult _git(String root, List<String> args) =>
    Process.runSync('git', args, workingDirectory: root);

void _expectGitOk(String root, List<String> args) {
  final result = _git(root, args);
  expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
}

String _createRepo() {
  final root = Directory.systemTemp.createTempSync('slh-worktree-');
  _expectGitOk(root.path, ['init', '-q']);
  _expectGitOk(root.path, ['config', 'user.email', 'slh-test@example.invalid']);
  _expectGitOk(root.path, ['config', 'user.name', 'SLH Test']);
  _expectGitOk(root.path, ['config', 'commit.gpgsign', 'false']);
  File(p.join(root.path, 'README.md')).writeAsStringSync('hello\n');
  _expectGitOk(root.path, ['add', 'README.md']);
  _expectGitOk(root.path, ['commit', '-q', '-m', 'init']);
  return root.path;
}

void main() {
  test(
    'worktree_create/list/remove uses real git and keeps the main tree clean',
    () async {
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
      expect(
        created.text,
        contains('Created git worktree .slh-worktrees/probe'),
      );
      expect(created.text, contains('branch: slh/probe'));
      expect(created.text, contains('base: '));
      expect(created.text, contains('no merge, commit or push'));
      final worktreePath = p.join(root, '.slh-worktrees', 'probe');
      expect(Directory(worktreePath).existsSync(), isTrue);
      expect(File(p.join(worktreePath, 'README.md')).existsSync(), isTrue);
      expect(
        File(p.join(root, '.git', 'info', 'exclude')).readAsStringSync(),
        contains('.slh-worktrees/'),
      );

      final status = _git(root, ['status', '--porcelain']);
      expect(status.exitCode, 0);
      expect('${status.stdout}'.trim(), isEmpty);

      // Isolation: edits in the worktree do not touch the main workspace.
      File(p.join(worktreePath, 'README.md'))
          .writeAsStringSync('changed in worktree\n');
      File(p.join(worktreePath, 'only-in-worktree.txt'))
          .writeAsStringSync('x\n');
      expect(File(p.join(root, 'README.md')).readAsStringSync(), 'hello\n');
      expect(File(p.join(root, 'only-in-worktree.txt')).existsSync(), isFalse);
      final branch = _git(root, [
        'show-ref',
        '--verify',
        'refs/heads/slh/probe',
      ]);
      expect(branch.exitCode, 0);

      final listed = await tools['worktree_list']!.call({});
      expect(listed.isError, isFalse, reason: listed.text);
      expect(listed.text, contains('.slh-worktrees/probe'));
      expect(listed.text, contains('branch refs/heads/slh/probe'));

      // Clean the probe edits so the no-force removal can succeed.
      _expectGitOk(worktreePath, ['checkout', '--', 'README.md']);
      File(p.join(worktreePath, 'only-in-worktree.txt')).deleteSync();

      final removed = await tools['worktree_remove']!.call({'name': 'probe'});
      expect(removed.isError, isFalse, reason: removed.text);
      expect(
        removed.text,
        contains('Removed git worktree .slh-worktrees/probe'),
      );
      expect(removed.text, contains('Branch slh/probe was kept'));
      expect(Directory(worktreePath).existsSync(), isFalse);
      expect(
        _git(root, ['show-ref', '--verify', 'refs/heads/slh/probe']).exitCode,
        0,
      );
      expect('${_git(root, ['status', '--porcelain']).stdout}'.trim(), isEmpty);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test('worktree_remove refuses a dirty worktree without --force', () async {
    final root = _createRepo();
    addTearDown(() {
      try {
        final wt = p.join(root, '.slh-worktrees', 'dirty');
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
    final created = await tools['worktree_create']!.call({'name': 'dirty'});
    expect(created.isError, isFalse, reason: created.text);
    final worktreePath = p.join(root, '.slh-worktrees', 'dirty');
    File(p.join(worktreePath, 'README.md')).writeAsStringSync('uncommitted\n');

    final removed = await tools['worktree_remove']!.call({'name': 'dirty'});
    expect(removed.isError, isTrue);
    expect(removed.text, contains('git worktree remove refused'));
    expect(Directory(worktreePath).existsSync(), isTrue);
    expect(
      File(p.join(worktreePath, 'README.md')).readAsStringSync(),
      'uncommitted\n',
    );
    expect(
      _git(root, ['show-ref', '--verify', 'refs/heads/slh/dirty']).exitCode,
      0,
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  test(
    'worktree tools validate repo/name/base/path and stay edit-only',
    () async {
      final nonRepo = Directory.systemTemp.createTempSync('slh-not-repo-');
      addTearDown(() => nonRepo.deleteSync(recursive: true));
      final nonRepoTools = _tools(nonRepo.path);
      final noGit = await nonRepoTools['worktree_list']!.call({});
      expect(noGit.isError, isTrue);
      expect(noGit.text, contains('require a git repository workspace'));

      final root = _createRepo();
      addTearDown(() {
        try {
          Directory(root).deleteSync(recursive: true);
        } on Object {
          // Best effort test cleanup.
        }
      });
      final tools = _tools(root);
      final readonly = createReadOnlyWorkspaceTools(root);
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('worktree_create')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('worktree_remove')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('worktree_list')),
      );
      for (final name in [
        'worktree_list',
        'worktree_create',
        'worktree_remove',
      ]) {
        expect(tools.keys, contains(name));
      }
      expect(tools['worktree_list']!.spec.readOnly, isTrue);
      expect(tools['worktree_create']!.spec.readOnly, isFalse);
      expect(tools['worktree_remove']!.spec.readOnly, isFalse);

      for (final bad in [
        '',
        '../outside',
        'a/b',
        '-dash',
        '_under',
        'x' * 40,
      ]) {
        final result = await tools['worktree_create']!.call({'name': bad});
        expect(result.isError, isTrue, reason: bad);
        expect(
          result.text,
          anyOf(contains('safe slug'), contains('name is required')),
        );
      }
      final badBase = await tools['worktree_create']!.call({
        'name': 'badbase',
        'base': 'no-such-revision-xyz',
      });
      expect(badBase.isError, isTrue);
      expect(badBase.text, contains('Invalid base ref'));
      expect(
        Directory(p.join(root, '.slh-worktrees', 'badbase')).existsSync(),
        isFalse,
      );
      final dashBase = await tools['worktree_create']!.call({
        'name': 'dashbase',
        'base': '--orphan',
      });
      expect(dashBase.isError, isTrue);
      expect(dashBase.text, contains('without leading -'));

      final created = await tools['worktree_create']!.call({'name': 'dup'});
      expect(created.isError, isFalse, reason: created.text);
      addTearDown(() {
        final wt = p.join(root, '.slh-worktrees', 'dup');
        if (Directory(wt).existsSync()) {
          Process.runSync('git', [
            'worktree',
            'remove',
            '--force',
            wt,
          ], workingDirectory: root);
        }
      });
      final duplicate = await tools['worktree_create']!.call({'name': 'dup'});
      expect(duplicate.isError, isTrue);
      expect(duplicate.text, contains('already exists'));

      final unregisteredPath = Directory(
        p.join(root, '.slh-worktrees', 'unregistered'),
      )..createSync(recursive: true);
      File(p.join(unregisteredPath.path, 'x.txt')).writeAsStringSync('x');
      final unregistered = await tools['worktree_remove']!.call({
        'name': 'unregistered',
      });
      expect(unregistered.isError, isTrue);
      expect(unregistered.text, contains('not a registered git worktree'));
      expect(unregisteredPath.existsSync(), isTrue);
      final missing = await tools['worktree_remove']!.call({'name': 'missing'});
      expect(missing.isError, isTrue);
      expect(missing.text, contains('Worktree not found'));

      final sub = Directory(p.join(root, 'sub'))..createSync();
      final subTools = _tools(sub.path);
      final subResult = await subTools['worktree_list']!.call({});
      expect(subResult.isError, isTrue);
      expect(
        subResult.text,
        contains('workspace root to be the git repository top level'),
      );
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
