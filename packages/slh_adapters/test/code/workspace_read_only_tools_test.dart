import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

bool _hasUnpairedSurrogate(String text) {
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit >= 0xD800 && unit <= 0xDBFF) {
      if (i + 1 >= text.length) return true;
      final next = text.codeUnitAt(i + 1);
      if (next < 0xDC00 || next > 0xDFFF) return true;
      i++;
    } else if (unit >= 0xDC00 && unit <= 0xDFFF) {
      return true;
    }
  }
  return false;
}

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createReadOnlyWorkspaceTools(root)) tool.spec.name: tool,
};

Future<SlhToolResult> _call(
  Map<String, SlhAgentTool> tools,
  String name,
  Map<String, Object?> input,
) => tools[name]!.call(input);

void main() {
  late Directory temp;
  late Directory workspace;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('slh-code-tools-');
    workspace = Directory(p.join(temp.path, 'repo'))..createSync();
    Directory(p.join(workspace.path, '.git')).createSync();
    Directory(p.join(workspace.path, 'lib')).createSync();
    File(p.join(workspace.path, 'lib', 'a.dart'))
        .writeAsStringSync('final a = 1;\n// TODO: search me\nfinal b = 2;\n');
    File(p.join(workspace.path, 'docs.md')).writeAsStringSync('# Docs\n中文说明\n');
    File(p.join(workspace.path, 'AGENTS.md'))
        .writeAsStringSync('# Shared\nUse tests first\n');
    File(p.join(workspace.path, 'CLAUDE.md'))
        .writeAsStringSync('# Shared\nUse tests first\n');
    File(p.join(workspace.path, 'lib', 'AGENTS.md'))
        .writeAsStringSync('# Lib\nCheck lib rules\n');
  });

  tearDown(() async {
    for (var attempt = 0; attempt < 60; attempt++) {
      try {
        if (temp.existsSync()) temp.deleteSync(recursive: true);
        return;
      } on FileSystemException {
        // Windows can release a child process cwd handle just after exit.
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });

  test('read/list/glob/grep are bounded, numbered and read-only', () async {
    final tools = _tools(workspace.path);
    expect(
      tools.keys,
      containsAll([
        'read_file',
        'list_directory',
        'glob',
        'grep',
        'git_status',
        'git_diff',
        'git_log',
        'git_show',
        'git_blame',
        'git_branch_list',
        'git_tag_list',
        'git_merge_base',
      ]),
    );

    final read = await _call(tools, 'read_file', {
      'path': 'lib/a.dart',
      'offset': 2,
      'limit': 1,
    });
    expect(read.isError, isFalse);
    expect(read.text, contains('2: // TODO: search me'));
    expect(read.text, contains('lines 2–2 of 3'));
    expect(read.text, contains('more lines'));

    final listing = await _call(tools, 'list_directory', {'depth': 2});
    expect(listing.isError, isFalse);
    expect(listing.text, contains('lib/a.dart'));
    expect(listing.text, contains('lib/'));
    expect(listing.text, isNot(contains('.git')));

    final glob = await _call(tools, 'glob', {'pattern': 'lib/**/*.dart'});
    expect(glob.isError, isFalse);
    expect(glob.text, contains('lib/a.dart'));
    expect(glob.text, isNot(contains('docs.md')));

    final grep = await _call(tools, 'grep', {
      'pattern': 'search me',
      'include': '*.dart',
    });
    expect(grep.isError, isFalse);
    expect(grep.text, contains('lib/a.dart:2:'));
    expect(grep.text, contains('search me'));

    final literal = await _call(tools, 'grep', {
      'pattern': '中文',
      'literal': true,
    });
    expect(literal.isError, isFalse);
    expect(literal.text, contains('docs.md:2: 中文说明'));
  });

  test('paths outside workspace and symlink escapes are rejected', () async {
    final outside = File(p.join(temp.path, 'outside.txt'))
      ..writeAsStringSync('secret');
    final tools = _tools(workspace.path);
    final escaped = await _call(tools, 'read_file', {'path': '../outside.txt'});
    expect(escaped.isError, isTrue);
    expect(escaped.text, contains('outside the workspace'));
    final absolute = await _call(tools, 'read_file', {'path': outside.path});
    expect(absolute.isError, isTrue);
    final missing = await _call(tools, 'read_file', {'path': 'missing.txt'});
    expect(missing.isError, isTrue);
  });

  test('git status and diff are read-only subprocess tools', () async {
    final init = Process.runSync(
      'git',
      ['init', '-q'],
      workingDirectory: workspace.path,
      stdoutEncoding: SystemEncoding(),
      stderrEncoding: SystemEncoding(),
    );
    expect(init.exitCode, 0);
    final tools = _tools(workspace.path);
    final status = await _call(tools, 'git_status', {});
    expect(status.isError, isFalse);
    expect(status.text, contains('?? lib/'));
    expect(status.text, contains('[exit code: 0]'));

    final add = Process.runSync('git', [
      'add',
      'lib/a.dart',
    ], workingDirectory: workspace.path);
    expect(add.exitCode, 0);
    File(p.join(workspace.path, 'lib', 'a.dart'))
        .writeAsStringSync('changed\n');
    final diff = await _call(tools, 'git_diff', {'path': 'lib/a.dart'});
    expect(diff.isError, isFalse);
    expect(diff.text, contains('-final a = 1;'));
    expect(diff.text, contains('+changed'));
    expect(diff.text, isNot(contains('external diff')));

    final stat = await _call(tools, 'git_diff', {
      'path': 'lib/a.dart',
      'stat_only': true,
    });
    expect(stat.isError, isFalse, reason: stat.text);
    expect(stat.text, contains('lib/a.dart |'));
    expect(stat.text, contains('1 file changed'));
    expect(stat.text, isNot(contains('-final a = 1;')));
    expect(stat.text, isNot(contains('+changed')));
  });

  test('git_diff rev compares working tree and index to a revision', () async {
    ProcessResult git(List<String> args) => Process.runSync(
      'git',
      args,
      workingDirectory: workspace.path,
      stdoutEncoding: const SystemEncoding(),
      stderrEncoding: const SystemEncoding(),
    );
    expect(git(['init', '-q']).exitCode, 0);
    expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
    expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
    expect(git(['add', '.']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'first: baseline']).exitCode, 0);
    File(p.join(workspace.path, 'lib', 'a.dart'))
        .writeAsStringSync('changed\n');
    final tools = _tools(workspace.path);

    final diff = await _call(tools, 'git_diff', {
      'path': 'lib/a.dart',
      'rev': 'HEAD',
    });
    expect(diff.isError, isFalse, reason: diff.text);
    expect(diff.text, contains('-final a = 1;'));
    expect(diff.text, contains('+changed'));

    final stat = await _call(tools, 'git_diff', {
      'path': 'lib/a.dart',
      'rev': 'HEAD',
      'stat_only': true,
    });
    expect(stat.isError, isFalse, reason: stat.text);
    expect(stat.text, contains('lib/a.dart |'));
    expect(stat.text, contains('1 file changed'));
    expect(stat.text, isNot(contains('-final a = 1;')));

    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    final staged = await _call(tools, 'git_diff', {
      'path': 'lib/a.dart',
      'rev': 'HEAD',
      'staged': true,
    });
    expect(staged.isError, isFalse, reason: staged.text);
    expect(staged.text, contains('-final a = 1;'));
    expect(staged.text, contains('+changed'));

    for (final bad in ['--no-index', 'HEAD main', 'HEAD\nmain']) {
      final rejected = await _call(tools, 'git_diff', {'rev': bad});
      expect(rejected.isError, isTrue, reason: 'rev=$bad');
      expect(
        rejected.text,
        contains('rev must be one revision without leading'),
      );
    }
    final empty = await _call(tools, 'git_diff', {'rev': '   '});
    expect(empty.isError, isTrue);
    expect(empty.text, contains('rev must be a non-empty string'));
  });

  test(
    'git_diff name_only lists changed paths and rejects stat_only combination',
    () async {
      ProcessResult git(List<String> args) => Process.runSync(
        'git',
        args,
        workingDirectory: workspace.path,
        stdoutEncoding: const SystemEncoding(),
        stderrEncoding: const SystemEncoding(),
      );
      expect(git(['init', '-q']).exitCode, 0);
      expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
      expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
      expect(git(['add', '.']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'first: baseline']).exitCode, 0);
      File(p.join(workspace.path, 'lib', 'a.dart'))
          .writeAsStringSync('changed\n');
      File(p.join(workspace.path, 'docs.md'))
          .writeAsStringSync('changed docs\n');
      final tools = _tools(workspace.path);

      final names = await _call(tools, 'git_diff', {'name_only': true});
      expect(names.isError, isFalse, reason: names.text);
      expect(names.text, contains('lib/a.dart'));
      expect(names.text, contains('docs.md'));
      expect(names.text, isNot(contains('diff --git')));
      expect(names.text, isNot(contains('-final a = 1;')));
      expect(names.text, isNot(contains('+changed')));

      final namesAtHead = await _call(tools, 'git_diff', {
        'name_only': true,
        'rev': 'HEAD',
      });
      expect(namesAtHead.isError, isFalse, reason: namesAtHead.text);
      expect(namesAtHead.text, contains('lib/a.dart'));
      expect(namesAtHead.text, contains('docs.md'));
      expect(namesAtHead.text, isNot(contains('diff --git')));
      expect(namesAtHead.text, isNot(contains('lib/b.dart')));

      final conflict = await _call(tools, 'git_diff', {
        'stat_only': true,
        'name_only': true,
      });
      expect(conflict.isError, isTrue);
      expect(
        conflict.text,
        contains('stat_only and name_only cannot be combined'),
      );
    },
  );

  test('git_diff ignore_whitespace ignores spacing-only changes', () async {
    ProcessResult git(List<String> args) => Process.runSync(
      'git',
      args,
      workingDirectory: workspace.path,
      stdoutEncoding: const SystemEncoding(),
      stderrEncoding: const SystemEncoding(),
    );
    expect(git(['init', '-q']).exitCode, 0);
    expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
    expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
    final source = File(p.join(workspace.path, 'lib', 'a.dart'));
    source.writeAsStringSync('final a = 1;\n');
    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'baseline spacing']).exitCode, 0);
    source.writeAsStringSync('final  a  =  1;\n');
    final tools = _tools(workspace.path);

    final normal = await _call(tools, 'git_diff', {'path': 'lib/a.dart'});
    expect(normal.isError, isFalse, reason: normal.text);
    expect(normal.text, contains('-final a = 1;'));
    expect(normal.text, contains('+final  a  =  1;'));

    final ignored = await _call(tools, 'git_diff', {
      'path': 'lib/a.dart',
      'ignore_whitespace': true,
    });
    expect(ignored.isError, isFalse, reason: ignored.text);
    expect(ignored.text, contains('(git diff: no output)'));

    source.writeAsStringSync('final changed = 2;\n');
    final changed = await _call(tools, 'git_diff', {
      'path': 'lib/a.dart',
      'ignore_whitespace': true,
    });
    expect(changed.isError, isFalse, reason: changed.text);
    expect(changed.text, contains('-final a = 1;'));
    expect(changed.text, contains('+final changed = 2;'));
  });

  test(
    'git_log returns bounded newest-first history with path filters',
    () async {
      ProcessResult git(List<String> args) => Process.runSync(
        'git',
        args,
        workingDirectory: workspace.path,
        stdoutEncoding: const SystemEncoding(),
        stderrEncoding: const SystemEncoding(),
      );
      expect(git(['init', '-q']).exitCode, 0);
      expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
      expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
      expect(git(['add', 'lib/a.dart', 'docs.md']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'first: add files']).exitCode, 0);

      File(p.join(workspace.path, 'lib', 'a.dart'))
          .writeAsStringSync('changed\n');
      expect(git(['add', 'lib/a.dart']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'second: change a']).exitCode, 0);

      File(p.join(workspace.path, 'docs.md'))
          .writeAsStringSync('# Docs\n第三版\n');
      expect(git(['add', 'docs.md']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'third: update docs 中文']).exitCode, 0);

      final tools = _tools(workspace.path);
      final log = await _call(tools, 'git_log', {});
      expect(log.isError, isFalse, reason: log.text);
      expect(
        log.text,
        contains('Read-only git log (newest first; max_items 20).'),
      );
      expect(
        log.text,
        contains('format: short-hash<TAB>date<TAB>author<TAB>subject'),
      );
      expect(log.text, contains('SLH Test'));
      expect(log.text, contains('third: update docs 中文'));
      expect(log.text, contains('second: change a'));
      expect(log.text, contains('first: add files'));
      expect(
        log.text.indexOf('third: update docs 中文'),
        lessThan(log.text.indexOf('second: change a')),
      );
      expect(
        log.text.indexOf('second: change a'),
        lessThan(log.text.indexOf('first: add files')),
      );
      expect(log.text, contains('[exit code: 0]'));
      expect(
        log.text
            .split('\n')
            .where((line) => RegExp(r'^[0-9a-f]+\t').hasMatch(line)),
        hasLength(3),
      );

      final limited = await _call(tools, 'git_log', {'max_items': 2});
      expect(limited.isError, isFalse, reason: limited.text);
      expect(limited.text, contains('max_items 2'));
      expect(limited.text, contains('third: update docs 中文'));
      expect(limited.text, contains('second: change a'));
      expect(limited.text, isNot(contains('first: add files')));

      final filtered = await _call(tools, 'git_log', {'path': 'lib/a.dart'});
      expect(filtered.isError, isFalse, reason: filtered.text);
      expect(filtered.text, contains('path: lib/a.dart'));
      expect(filtered.text, contains('second: change a'));
      expect(filtered.text, contains('first: add files'));
      expect(filtered.text, isNot(contains('third: update docs 中文')));

      final missing = await _call(tools, 'git_log', {'path': 'missing.txt'});
      expect(missing.isError, isTrue);
      expect(missing.text, contains('does not exist'));
      final escape = await _call(tools, 'git_log', {'path': '../outside'});
      expect(escape.isError, isTrue);
      expect(escape.text, contains('outside the workspace'));
    },
  );

  test('git_log author and grep filters are bounded and validated', () async {
    ProcessResult git(List<String> args) => Process.runSync(
      'git',
      args,
      workingDirectory: workspace.path,
      stdoutEncoding: const SystemEncoding(),
      stderrEncoding: const SystemEncoding(),
    );
    expect(git(['init', '-q']).exitCode, 0);
    expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
    expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'first: alpha']).exitCode, 0);
    expect(git(['config', 'user.name', 'Other Author']).exitCode, 0);
    File(p.join(workspace.path, 'lib', 'a.dart'))
        .writeAsStringSync('second change\n');
    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'fix: needle in message']).exitCode, 0);
    final tools = _tools(workspace.path);

    final byAuthor = await _call(tools, 'git_log', {'author': 'SLH Test'});
    expect(byAuthor.isError, isFalse, reason: byAuthor.text);
    expect(byAuthor.text, contains('author: SLH Test'));
    expect(byAuthor.text, contains('first: alpha'));
    expect(byAuthor.text, isNot(contains('fix: needle in message')));

    final otherAuthor = await _call(tools, 'git_log', {
      'author': 'Other Author',
    });
    expect(otherAuthor.isError, isFalse, reason: otherAuthor.text);
    expect(otherAuthor.text, contains('author: Other Author'));
    expect(otherAuthor.text, contains('fix: needle in message'));
    expect(otherAuthor.text, isNot(contains('first: alpha')));

    final byGrep = await _call(tools, 'git_log', {'grep': 'needle'});
    expect(byGrep.isError, isFalse, reason: byGrep.text);
    expect(byGrep.text, contains('grep: needle'));
    expect(byGrep.text, contains('fix: needle in message'));
    expect(byGrep.text, isNot(contains('first: alpha')));

    final noMatch = await _call(tools, 'git_log', {'author': 'Nobody'});
    expect(noMatch.isError, isFalse, reason: noMatch.text);
    expect(noMatch.text, contains('author: Nobody'));
    expect(noMatch.text, contains('(git log: no output)'));

    final combined = await _call(tools, 'git_log', {
      'author': 'SLH Test',
      'grep': 'needle',
    });
    expect(combined.isError, isFalse, reason: combined.text);
    expect(combined.text, contains('(git log: no output)'));

    final emptyAuthor = await _call(tools, 'git_log', {'author': '   '});
    expect(emptyAuthor.isError, isTrue);
    expect(
      emptyAuthor.text,
      contains('author must be a non-empty single-line string'),
    );
    final badGrep = await _call(tools, 'git_log', {'grep': 'line1\nline2'});
    expect(badGrep.isError, isTrue);
    expect(
      badGrep.text,
      contains('grep must be a non-empty single-line string'),
    );
    final longAuthor = await _call(tools, 'git_log', {'author': 'a' * 201});
    expect(longAuthor.isError, isTrue);
    expect(longAuthor.text, contains('at most 200 characters'));
  });

  test('git_log since and until date filters are validated', () async {
    ProcessResult git(List<String> args) => Process.runSync(
      'git',
      args,
      workingDirectory: workspace.path,
      stdoutEncoding: const SystemEncoding(),
      stderrEncoding: const SystemEncoding(),
    );
    expect(git(['init', '-q']).exitCode, 0);
    expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
    expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'first: dated commit']).exitCode, 0);
    final tools = _tools(workspace.path);

    final since = await _call(tools, 'git_log', {'since': '2000-01-01'});
    expect(since.isError, isFalse, reason: since.text);
    expect(since.text, contains('since: 2000-01-01'));
    expect(since.text, contains('first: dated commit'));

    final oldUntil = await _call(tools, 'git_log', {'until': '2000-01-01'});
    expect(oldUntil.isError, isFalse, reason: oldUntil.text);
    expect(oldUntil.text, contains('until: 2000-01-01'));
    expect(oldUntil.text, contains('(git log: no output)'));

    final futureSince = await _call(tools, 'git_log', {'since': '2030-01-01'});
    expect(futureSince.isError, isFalse, reason: futureSince.text);
    expect(futureSince.text, contains('(git log: no output)'));

    final both = await _call(tools, 'git_log', {
      'since': '2000-01-01',
      'until': '2030-01-01',
    });
    expect(both.isError, isFalse, reason: both.text);
    expect(both.text, contains('since: 2000-01-01'));
    expect(both.text, contains('until: 2030-01-01'));
    expect(both.text, contains('first: dated commit'));

    final badSince = await _call(tools, 'git_log', {'since': '   '});
    expect(badSince.isError, isTrue);
    expect(
      badSince.text,
      contains('since must be a non-empty single-line string'),
    );
    final badUntil = await _call(tools, 'git_log', {'until': '2000\n01'});
    expect(badUntil.isError, isTrue);
    expect(
      badUntil.text,
      contains('until must be a non-empty single-line string'),
    );
    final longSince = await _call(tools, 'git_log', {'since': 'a' * 201});
    expect(longSince.isError, isTrue);
    expect(longSince.text, contains('at most 200 characters'));
  });

  test('git_branch_list returns local branches with current marker', () async {
    ProcessResult git(List<String> args) => Process.runSync(
      'git',
      args,
      workingDirectory: workspace.path,
      stdoutEncoding: const SystemEncoding(),
      stderrEncoding: const SystemEncoding(),
    );
    expect(git(['init', '-q']).exitCode, 0);
    expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
    expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'first: add a']).exitCode, 0);
    final current =
        (git(['rev-parse', '--abbrev-ref', 'HEAD']).stdout as String).trim();
    expect(current, isNotEmpty);
    expect(git(['branch', 'zz-feature/lh59']).exitCode, 0);

    final tools = _tools(workspace.path);
    final branches = await _call(tools, 'git_branch_list', {});
    expect(branches.isError, isFalse, reason: branches.text);
    expect(
      branches.text,
      contains(
        'Read-only local git branches (workdir: .; 2 shown of 2, '
        'max_items 50).',
      ),
    );
    expect(
      branches.text,
      contains('format: * = current branch | name | short-hash | upstream'),
    );
    expect(branches.text, contains('* $current  hash='));
    expect(branches.text, contains('  zz-feature/lh59  hash='));
    expect(branches.text, isNot(contains('  $current  hash=')));

    final limited = await _call(tools, 'git_branch_list', {'max_items': 1});
    expect(limited.isError, isFalse, reason: limited.text);
    expect(
      limited.text,
      contains(
        'Read-only local git branches (workdir: .; 1 shown of 2, '
        'max_items 1).',
      ),
    );
    expect(limited.text, contains('* $current  hash='));
    expect(limited.text, isNot(contains('zz-feature/lh59')));
    expect(limited.text, contains('Truncated: item budget 1 reached'));
  });

  test(
    'git_branch_list includes remotes on request and reports detached HEAD',
    () async {
      ProcessResult git(List<String> args) => Process.runSync(
        'git',
        args,
        workingDirectory: workspace.path,
        stdoutEncoding: const SystemEncoding(),
        stderrEncoding: const SystemEncoding(),
      );
      expect(git(['init', '-q']).exitCode, 0);
      expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
      expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
      expect(git(['add', 'lib/a.dart']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'first: add a']).exitCode, 0);
      final current =
          (git(['rev-parse', '--abbrev-ref', 'HEAD']).stdout as String).trim();
      final shortHash = (git(['rev-parse', '--short', 'HEAD']).stdout as String)
          .trim();
      expect(git(['branch', 'zz-feature/lh64']).exitCode, 0);
      expect(
        git(['update-ref', 'refs/remotes/origin/main', 'HEAD']).exitCode,
        0,
      );
      expect(
        git([
          'symbolic-ref',
          'refs/remotes/origin/HEAD',
          'refs/remotes/origin/main',
        ]).exitCode,
        0,
      );
      final tools = _tools(workspace.path);

      final local = await _call(tools, 'git_branch_list', {});
      expect(local.isError, isFalse, reason: local.text);
      expect(
        local.text,
        contains(
          'Read-only local git branches (workdir: .; 2 shown of 2, '
          'max_items 50).',
        ),
      );
      expect(local.text, contains('* $current  hash='));
      expect(local.text, isNot(contains('remote origin/main')));
      expect(local.text, isNot(contains('detached at')));

      final remotes = await _call(tools, 'git_branch_list', {
        'include_remotes': true,
      });
      expect(remotes.isError, isFalse, reason: remotes.text);
      expect(
        remotes.text,
        contains(
          'Read-only git branches including remote-tracking refs (workdir: .; '
          '3 shown of 3, max_items 50).',
        ),
      );
      expect(remotes.text, contains('* $current  hash='));
      expect(remotes.text, contains('  remote origin/main  hash=$shortHash'));
      expect(remotes.text, isNot(contains('origin/HEAD')));

      expect(git(['checkout', '--detach', '-q']).exitCode, 0);
      final detached = await _call(tools, 'git_branch_list', {});
      expect(detached.isError, isFalse, reason: detached.text);
      expect(
        detached.text,
        contains(
          'Read-only local git branches (workdir: .; 2 shown of 2, '
          'max_items 50).',
        ),
      );
      expect(detached.text, contains('HEAD: detached at $shortHash'));
      expect(
        detached.text
            .split('\n')
            .where((line) => line.startsWith('* '))
            .isEmpty,
        isTrue,
      );
      final detachedRemotes = await _call(tools, 'git_branch_list', {
        'include_remotes': true,
      });
      expect(detachedRemotes.isError, isFalse, reason: detachedRemotes.text);
      expect(detachedRemotes.text, contains('HEAD: detached at $shortHash'));
      expect(detachedRemotes.text, contains('3 shown of 3'));
      expect(detachedRemotes.text, contains('remote origin/main'));
    },
  );

  test(
    'git_tag_list returns lightweight and annotated tags with target hash',
    () async {
      ProcessResult git(List<String> args) => Process.runSync(
        'git',
        args,
        workingDirectory: workspace.path,
        stdoutEncoding: const SystemEncoding(),
        stderrEncoding: const SystemEncoding(),
      );
      expect(git(['init', '-q']).exitCode, 0);
      expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
      expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
      expect(git(['add', 'lib/a.dart']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'first: add a']).exitCode, 0);
      final shortHash = (git(['rev-parse', '--short', 'HEAD']).stdout as String)
          .trim();
      expect(git(['tag', 'v1.0.0']).exitCode, 0);
      expect(git(['tag', '-a', 'v2.0.0', '-m', 'Release two']).exitCode, 0);
      final tools = _tools(workspace.path);

      final tags = await _call(tools, 'git_tag_list', {});
      expect(tags.isError, isFalse, reason: tags.text);
      expect(
        tags.text,
        contains(
          'Read-only git tags (workdir: .; 2 shown of 2, max_items 50).',
        ),
      );
      expect(
        tags.text,
        contains('- v1.0.0  hash=$shortHash  type=commit  date='),
      );
      expect(tags.text, contains('subject=first: add a'));
      expect(tags.text, contains('- v2.0.0  hash=$shortHash  type=tag'));
      expect(tags.text, contains('subject=Release two'));
      expect(tags.text, matches(RegExp(r'date=\d{4}-\d{2}-\d{2}')));
      expect(tags.text, isNot(contains(workspace.path)));

      final bounded = await _call(tools, 'git_tag_list', {'max_items': 1});
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(
        bounded.text,
        contains('Read-only git tags (workdir: .; 1 shown of 2, max_items 1).'),
      );
      expect(bounded.text, contains('- v1.0.0 '));
      expect(bounded.text, isNot(contains('- v2.0.0 ')));
      expect(
        bounded.text,
        contains('Truncated: item budget 1 reached; 2 total tags.'),
      );
    },
  );

  test(
    'git_merge_base returns the common ancestor and validates revisions',
    () async {
      ProcessResult git(List<String> args) => Process.runSync(
        'git',
        args,
        workingDirectory: workspace.path,
        stdoutEncoding: const SystemEncoding(),
        stderrEncoding: const SystemEncoding(),
      );
      expect(git(['init', '-q']).exitCode, 0);
      expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
      expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
      expect(git(['add', 'lib/a.dart']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'root commit']).exitCode, 0);
      final root = (git(['rev-parse', 'HEAD']).stdout as String).trim();
      final current =
          (git(['rev-parse', '--abbrev-ref', 'HEAD']).stdout as String).trim();
      expect(git(['checkout', '-q', '-b', 'feature']).exitCode, 0);
      File(p.join(workspace.path, 'lib', 'a.dart'))
          .writeAsStringSync('feature change\n');
      expect(git(['add', 'lib/a.dart']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'feature commit']).exitCode, 0);
      expect(git(['checkout', '-q', current]).exitCode, 0);
      File(p.join(workspace.path, 'docs.md'))
          .writeAsStringSync('main docs change\n');
      expect(git(['add', 'docs.md']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'main commit']).exitCode, 0);
      final tools = _tools(workspace.path);

      final result = await _call(tools, 'git_merge_base', {
        'left': 'feature',
        'right': 'HEAD',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains(
          'Read-only git merge-base --all (workdir: .; 1 shown of 1, '
          'max_items 10).',
        ),
      );
      expect(result.text, contains('- base[0]: $root'));

      final missing = await _call(tools, 'git_merge_base', {'right': 'HEAD'});
      expect(missing.isError, isTrue);
      expect(missing.text, contains('left is required.'));
      final badLeft = await _call(tools, 'git_merge_base', {
        'left': '--octopus',
        'right': 'HEAD',
      });
      expect(badLeft.isError, isTrue);
      expect(
        badLeft.text,
        contains('left must be one revision without leading'),
      );
      final badRight = await _call(tools, 'git_merge_base', {
        'left': 'feature',
        'right': 'HEAD main',
      });
      expect(badRight.isError, isTrue);
      expect(
        badRight.text,
        contains('right must be one revision without leading'),
      );
      final unknown = await _call(tools, 'git_merge_base', {
        'left': 'does-not-exist',
        'right': 'HEAD',
      });
      expect(unknown.isError, isTrue);
      expect(unknown.text, contains('git merge-base failed'));
    },
  );

  test('git_show name_only and ignore_whitespace modes work safely', () async {
    ProcessResult git(List<String> args) => Process.runSync(
      'git',
      args,
      workingDirectory: workspace.path,
      stdoutEncoding: const SystemEncoding(),
      stderrEncoding: const SystemEncoding(),
    );
    expect(git(['init', '-q']).exitCode, 0);
    expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
    expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
    final source = File(p.join(workspace.path, 'lib', 'a.dart'));
    source.writeAsStringSync('final a = 1;\n');
    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'baseline spacing']).exitCode, 0);
    source.writeAsStringSync('final  a  =  1;\n');
    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'spacing change']).exitCode, 0);
    final tools = _tools(workspace.path);

    final normal = await _call(tools, 'git_show', {'rev': 'HEAD'});
    expect(normal.isError, isFalse, reason: normal.text);
    expect(normal.text, contains('spacing change'));
    expect(normal.text, contains('-final a = 1;'));
    expect(normal.text, contains('+final  a  =  1;'));

    final ignored = await _call(tools, 'git_show', {
      'rev': 'HEAD',
      'ignore_whitespace': true,
    });
    expect(ignored.isError, isFalse, reason: ignored.text);
    expect(ignored.text, contains('ignore_whitespace: true'));
    expect(ignored.text, contains('spacing change'));
    expect(ignored.text, isNot(contains('-final a = 1;')));
    expect(ignored.text, isNot(contains('+final  a  =  1;')));

    final names = await _call(tools, 'git_show', {
      'rev': 'HEAD',
      'name_only': true,
    });
    expect(names.isError, isFalse, reason: names.text);
    expect(names.text, contains('mode: name'));
    expect(names.text, contains('spacing change'));
    expect(names.text, contains('lib/a.dart'));
    expect(names.text, isNot(contains('diff --git')));
    expect(names.text, isNot(contains('-final a = 1;')));

    final conflict = await _call(tools, 'git_show', {
      'rev': 'HEAD',
      'stat_only': true,
      'name_only': true,
    });
    expect(conflict.isError, isTrue);
    expect(
      conflict.text,
      contains('stat_only and name_only cannot be combined'),
    );
  });

  test('git_show returns bounded commit metadata and patches safely', () async {
    ProcessResult git(List<String> args) => Process.runSync(
      'git',
      args,
      workingDirectory: workspace.path,
      stdoutEncoding: const SystemEncoding(),
      stderrEncoding: const SystemEncoding(),
    );
    expect(git(['init', '-q']).exitCode, 0);
    expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
    expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
    expect(git(['add', 'lib/a.dart', 'docs.md']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'first: add files']).exitCode, 0);
    File(p.join(workspace.path, 'lib', 'a.dart'))
        .writeAsStringSync('changed\n');
    expect(git(['add', 'lib/a.dart']).exitCode, 0);
    expect(git(['commit', '-q', '-m', 'second: change a']).exitCode, 0);

    final tools = _tools(workspace.path);
    final patch = await _call(tools, 'git_show', {'rev': 'HEAD'});
    expect(patch.isError, isFalse, reason: patch.text);
    expect(
      patch.text,
      contains('Read-only git show (rev: HEAD; mode: patch).'),
    );
    expect(patch.text, contains('second: change a'));
    expect(patch.text, contains('Author:'));
    expect(patch.text, contains('SLH Test'));
    expect(patch.text, contains('diff --git a/lib/a.dart b/lib/a.dart'));
    expect(patch.text, contains('-final a = 1;'));
    expect(patch.text, contains('+changed'));
    expect(patch.text, contains('[exit code: 0]'));

    final stat = await _call(tools, 'git_show', {
      'rev': 'HEAD',
      'stat_only': true,
    });
    expect(stat.isError, isFalse, reason: stat.text);
    expect(stat.text, contains('Read-only git show (rev: HEAD; mode: stat).'));
    expect(stat.text, contains('second: change a'));
    expect(stat.text, contains('lib/a.dart |'));
    expect(stat.text, contains('1 file changed'));
    expect(stat.text, isNot(contains('diff --git')));

    final filtered = await _call(tools, 'git_show', {
      'rev': 'HEAD~1',
      'path': 'docs.md',
    });
    expect(filtered.isError, isFalse, reason: filtered.text);
    expect(
      filtered.text,
      contains('Read-only git show (rev: HEAD~1; mode: patch; path: docs.md).'),
    );
    expect(filtered.text, contains('first: add files'));
    expect(filtered.text, contains('diff --git a/docs.md b/docs.md'));
    expect(filtered.text, isNot(contains('diff --git a/lib/a.dart')));

    final optionLike = await _call(tools, 'git_show', {'rev': '-p'});
    expect(optionLike.isError, isTrue);
    expect(optionLike.text, contains('rev must be one revision'));
    final missingRev = await _call(tools, 'git_show', {});
    expect(missingRev.isError, isTrue);
    expect(missingRev.text, contains('rev is required'));
    final unknownRev = await _call(tools, 'git_show', {'rev': 'no-such-rev'});
    expect(unknownRev.isError, isTrue);
    expect(unknownRev.text, contains('git show failed'));
    final escapedPath = await _call(tools, 'git_show', {
      'rev': 'HEAD',
      'path': '../outside',
    });
    expect(escapedPath.isError, isTrue);
    expect(escapedPath.text, contains('outside the workspace'));
  });

  test(
    'git_blame returns bounded annotated line history by line range',
    () async {
      ProcessResult git(List<String> args) => Process.runSync(
        'git',
        args,
        workingDirectory: workspace.path,
        stdoutEncoding: const SystemEncoding(),
        stderrEncoding: const SystemEncoding(),
      );
      expect(git(['init', '-q']).exitCode, 0);
      expect(git(['config', 'user.name', 'SLH Test']).exitCode, 0);
      expect(git(['config', 'user.email', 'slh@example.invalid']).exitCode, 0);
      expect(git(['add', 'lib/a.dart']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'first: add a']).exitCode, 0);
      File(p.join(workspace.path, 'lib', 'a.dart'))
          .writeAsStringSync('changed\n// TODO: search me\nfinal b = 2;\n');
      expect(git(['add', 'lib/a.dart']).exitCode, 0);
      expect(git(['commit', '-q', '-m', 'second: change a']).exitCode, 0);

      final tools = _tools(workspace.path);
      final lines = await _call(tools, 'git_blame', {
        'path': 'lib/a.dart',
        'max_items': 2,
      });
      expect(lines.isError, isFalse, reason: lines.text);
      expect(
        lines.text,
        contains(
          'Read-only git blame (path: lib/a.dart; lines 1-2; max_items 2).',
        ),
      );
      expect(lines.text, contains('SLH Test'));
      expect(lines.text, contains(RegExp(r'\d{4}-\d{2}-\d{2} 1\) changed')));
      expect(lines.text, contains('2) // TODO: search me'));
      expect(lines.text, isNot(contains('final b = 2;')));
      expect(lines.text, contains('[exit code: 0]'));

      final second = await _call(tools, 'git_blame', {
        'path': 'lib/a.dart',
        'start_line': 2,
        'max_items': 1,
      });
      expect(second.isError, isFalse, reason: second.text);
      expect(
        second.text,
        contains(
          'Read-only git blame (path: lib/a.dart; lines 2-2; max_items 1).',
        ),
      );
      expect(second.text, contains('2) // TODO: search me'));
      expect(second.text, isNot(contains('changed')));
      expect(second.text, isNot(contains('final b = 2;')));

      final outOfRange = await _call(tools, 'git_blame', {
        'path': 'lib/a.dart',
        'start_line': 100,
      });
      expect(outOfRange.isError, isTrue);
      expect(outOfRange.text, contains('outside lib/a.dart (3 lines)'));
      final missing = await _call(tools, 'git_blame', {'path': 'missing.txt'});
      expect(missing.isError, isTrue);
      expect(missing.text, contains('does not exist'));
      final directory = await _call(tools, 'git_blame', {'path': 'lib'});
      expect(directory.isError, isTrue);
      expect(directory.text, contains('not a file'));
      final escape = await _call(tools, 'git_blame', {'path': '../outside'});
      expect(escape.isError, isTrue);
      expect(escape.text, contains('outside the workspace'));
    },
  );

  test(
    'workspace instruction loader is ordered, deduplicated and budgeted',
    () {
      final loader = WorkspaceInstructionsLoader(p.join(workspace.path, 'lib'));
      final loaded = loader.load();
      expect(loaded.sources, hasLength(2));
      expect(loaded.sources.first.content, contains('# Shared'));
      expect(loaded.sources.last.content, contains('# Lib'));
      expect(loaded.text, contains('<workspace-instructions>'));
      expect(loaded.text, contains('Check lib rules'));
      expect(loaded.omitted, isEmpty);

      final tight = WorkspaceInstructionsLoader(
        p.join(workspace.path, 'lib'),
        maxBytes: 10,
      ).load();
      expect(tight.truncated, isTrue);
      expect(tight.sources, isEmpty);
      expect(tight.omitted, isNotEmpty);
    },
  );

  test(
    'edit/write enforce read-before-edit and detect stale observations',
    () async {
      final tools = {
        for (final tool in createCodingWorkspaceTools(workspace.path))
          tool.spec.name: tool,
      };
      final target = p.join(workspace.path, 'docs.md');
      final withoutRead = await _call(tools, 'edit_file', {
        'path': 'docs.md',
        'old_string': '# Docs',
        'new_string': '# Updated',
      });
      expect(withoutRead.isError, isTrue);
      expect(withoutRead.text, contains('before editing'));

      final read = await _call(tools, 'read_file', {'path': 'docs.md'});
      expect(read.isError, isFalse);
      final edited = await _call(tools, 'edit_file', {
        'path': 'docs.md',
        'old_string': '# Docs',
        'new_string': '# Updated',
      });
      expect(edited.isError, isFalse);
      expect(File(target).readAsStringSync(), contains('# Updated'));
      final again = await _call(tools, 'edit_file', {
        'path': 'docs.md',
        'old_string': '中文说明',
        'new_string': 'English note',
      });
      expect(again.isError, isFalse);
      expect(File(target).readAsStringSync(), contains('English note'));

      File(target).writeAsStringSync('changed outside\n');
      final stale = await _call(tools, 'edit_file', {
        'path': 'docs.md',
        'old_string': 'changed',
        'new_string': 'replaced',
      });
      expect(stale.isError, isTrue);
      expect(stale.text, contains('changed since read_file'));

      final existingOverwrite = await _call(tools, 'write_file', {
        'path': 'docs.md',
        'content': 'nope\n',
      });
      expect(existingOverwrite.isError, isTrue);
      expect(existingOverwrite.text, contains('before overwriting'));

      final created = await _call(tools, 'write_file', {
        'path': 'lib/new.dart',
        'content': 'final created = true;\n',
      });
      expect(created.isError, isFalse);
      expect(
        File(p.join(workspace.path, 'lib', 'new.dart')).readAsStringSync(),
        contains('created = true'),
      );

      final escaped = await _call(tools, 'write_file', {
        'path': '../escape.txt',
        'content': 'no\n',
      });
      expect(escaped.isError, isTrue);
      expect(escaped.text, contains('outside the workspace'));
    },
  );

  test(
    'unified bash reports exit code, cwd, spill and missing bash guidance',
    () async {
      final tools = {
        for (final tool in createCodingWorkspaceTools(workspace.path))
          tool.spec.name: tool,
      };
      final ok = await _call(tools, 'bash', {
        'command': 'printf "hello-from-bash\n"; pwd',
        'workdir': 'lib',
      });
      expect(ok.isError, isFalse);
      expect(ok.text, contains('hello-from-bash'));
      expect(ok.text, contains('lib'));
      expect(ok.text, contains('exit code: 0'));

      final failed = await _call(tools, 'bash', {
        'command': 'printf "stderr text\n" >&2; exit 7',
      });
      expect(failed.isError, isTrue);
      expect(failed.text, contains('stderr text'));
      expect(failed.text, contains('exit code: 7'));

      final large = await _call(tools, 'bash', {
        'command': "printf '%24010s' x | tr ' ' x",
      });
      expect(large.isError, isFalse);
      expect(large.text, contains('output truncated'));
      expect(large.text, contains('spill:'));

      if (Platform.isWindows) {
        final coding = {
          for (final tool in createCodingWorkspaceTools(
            workspace.path,
            bashPath: r'C:\definitely-missing\bash.exe',
          ))
            tool.spec.name: tool,
        };
        final missing = await _call(coding, 'bash', {'command': 'echo no'});
        expect(missing.isError, isTrue);
        expect(missing.text, contains('MSYS2'));
        expect(missing.text, contains('Git Bash'));
      }
    },
  );

  test(
    'parallel bash commands use distinct temp scripts and keep their output',
    () async {
      final tools = {
        for (final tool in createCodingWorkspaceTools(workspace.path))
          tool.spec.name: tool,
      };
      final results = await Future.wait([
        for (var i = 0; i < 16; i++)
          _call(tools, 'bash', {'command': 'printf "parallel-command-$i\\n"'}),
      ]);
      for (var i = 0; i < results.length; i++) {
        expect(results[i].isError, isFalse, reason: results[i].text);
        expect(results[i].text, contains('parallel-command-$i'));
      }
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('parallel large bash outputs use distinct spill files', () async {
    final tools = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final spillPaths = <String>[];
    try {
      final results = await Future.wait([
        for (var i = 0; i < 12; i++)
          _call(tools, 'bash', {
            'command':
                "value=\$(printf '%24010s' x | tr ' ' x); "
                "printf 'parallel-large-$i-%s' \"\$value\"",
          }),
      ]);
      for (var i = 0; i < results.length; i++) {
        expect(results[i].isError, isFalse, reason: results[i].text);
        expect(results[i].text, contains('output truncated'));
        final match = RegExp(r'spill: ([^\n\]]+)').firstMatch(results[i].text);
        expect(match, isNotNull, reason: results[i].text);
        final path = match!.group(1)!;
        spillPaths.add(path);
        expect(File(path).readAsStringSync(), contains('parallel-large-$i-'));
      }
      expect(spillPaths.toSet().length, results.length);
    } finally {
      for (final path in spillPaths) {
        try {
          File(path).deleteSync();
        } on FileSystemException {
          // Best-effort test cleanup; the temp artifact is not a workspace file.
        }
      }
    }
  }, timeout: const Timeout(Duration(seconds: 180)));

  test('parallel run_check calls keep distinct evidence artifacts', () async {
    File(p.join(workspace.path, 'package.json')).writeAsStringSync(
      jsonEncode({
        'scripts': {'test': 'node -e "console.log(\'ok\')"'},
      }),
    );
    final codingTools = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final results = await Future.wait([
      _call(codingTools, 'run_check', {
        'check_id': 'node-test',
        'timeout_ms': 30000,
      }),
      _call(codingTools, 'run_check', {
        'check_id': 'node-test',
        'timeout_ms': 30000,
      }),
    ]);
    final evidencePaths = <String>[];
    for (final result in results) {
      expect(result.isError, isFalse, reason: result.text);
      final match = RegExp(
        r'^evidence: (.+)$',
        multiLine: true,
      ).firstMatch(result.text);
      expect(match, isNotNull, reason: result.text);
      final path = match!.group(1)!.trim();
      expect(File(path).existsSync(), isTrue, reason: path);
      evidencePaths.add(path);
    }
    expect(evidencePaths.toSet().length, 2);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('parallel checkpoint_create calls return distinct ids', () async {
    final tools = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final results = await Future.wait([
      for (var i = 0; i < 8; i++)
        _call(tools, 'checkpoint_create', {
          'label': 'parallel-checkpoint-$i',
          'paths': ['docs.md'],
        }),
    ]);
    final ids = <String>[];
    for (final result in results) {
      expect(result.isError, isFalse, reason: result.text);
      final match = RegExp(r'Created checkpoint (cp_[A-Za-z0-9_]+)')
          .firstMatch(result.text);
      expect(match, isNotNull, reason: result.text);
      ids.add(match!.group(1)!);
    }
    expect(ids.toSet().length, results.length);
    for (final id in ids) {
      await _call(tools, 'checkpoint_delete', {'id': id});
    }
  });

  test('bash timeout hands off to a background job that can be inspected and awaited', () async {
    if (!Platform.isWindows) return;
    final tools = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final marker = p.join(workspace.path, 'late-marker.txt');
    final result = await _call(tools, 'bash', {
      'command': 'sleep 2; printf after-timeout; echo late-after-child; printf done > late-marker.txt',
      'timeoutMs': 1000,
    });
    expect(result.isError, isFalse);
    expect(result.text, contains('TIMEOUT after 1000ms'));
    expect(result.text, contains('NOT killed'));
    final match = RegExp(r'Background bash job (bash_\d+): running')
        .firstMatch(result.text);
    expect(match, isNotNull, reason: result.text);
    final jobId = match!.group(1)!;
    addTearDown(() async {
      await _call(tools, 'bash_job', {'action': 'kill', 'job_id': jobId});
    });
    expect(result.text, contains('bash_job'));
    expect(result.text, contains('(no output captured yet)'));
    expect(File(marker).existsSync(), isFalse);

    final status = await _call(tools, 'bash_job', {
      'action': 'status',
      'job_id': jobId,
    });
    expect(status.isError, isFalse);
    expect(status.text, contains('Background bash job $jobId: running'));
    expect(status.text, contains('timeout: 1000ms reached'));

    final stillRunning = await _call(tools, 'bash_job', {
      'action': 'wait',
      'job_id': jobId,
      'wait_ms': 200,
    });
    expect(stillRunning.isError, isFalse);
    expect(stillRunning.text, contains('Background bash job $jobId: running'));

    var waitedText = '';
    for (var attempt = 0; attempt < 40; attempt++) {
      final waited = await _call(tools, 'bash_job', {
        'action': 'wait',
        'job_id': jobId,
        'wait_ms': 500,
      });
      expect(waited.isError, isFalse);
      waitedText = waited.text;
      if (waitedText.contains('Background bash job $jobId: completed')) break;
    }
    expect(waitedText, contains('Background bash job $jobId: completed'));
    expect(waitedText, contains('exit code: 0'));
    expect(waitedText, contains('after-timeout'));
    expect(waitedText, contains('late-after-child'));
    expect(File(marker).existsSync(), isTrue);

    final listed = await _call(tools, 'bash_job', {'action': 'list'});
    expect(listed.isError, isFalse);
    expect(listed.text, contains(jobId));
    expect(listed.text, contains('[completed]'));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('bash timeout can be explicitly killed with bash_job kill, dropping late output', () async {
    if (!Platform.isWindows) return;
    final tools = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final marker = p.join(workspace.path, 'kill-marker.txt');
    final result = await _call(tools, 'bash', {
      'command':
          'sleep 3; printf late > kill-marker.txt; echo late-after-child',
      'timeoutMs': 1000,
    });
    expect(result.isError, isFalse);
    final match = RegExp(r'Background bash job (bash_\d+): running')
        .firstMatch(result.text);
    expect(match, isNotNull, reason: result.text);
    final jobId = match!.group(1)!;
    addTearDown(() async {
      await _call(tools, 'bash_job', {'action': 'kill', 'job_id': jobId});
    });

    final kill = await _call(tools, 'bash_job', {
      'action': 'kill',
      'job_id': jobId,
    });
    expect(kill.isError, isFalse);
    expect(kill.text, contains('job tree terminated'));
    expect(kill.text, contains('Background bash job $jobId: killed'));
    expect(kill.text, contains('(no output captured yet)'));
    expect(kill.text, isNot(contains('--- stdout ---')));

    await Future<void>.delayed(const Duration(milliseconds: 3500));
    expect(File(marker).existsSync(), isFalse);
    final after = await _call(tools, 'bash_job', {
      'action': 'status',
      'job_id': jobId,
    });
    expect(after.isError, isFalse);
    expect(after.text, contains('Background bash job $jobId: killed'));
    expect(after.text, contains('(no output captured yet)'));
    expect(after.text, isNot(contains('--- stdout ---')));
    expect(File(marker).existsSync(), isFalse);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'bash_job is edit-only and reports unknown jobs and invalid input',
    () async {
      final readOnly = _tools(workspace.path);
      expect(readOnly.keys, isNot(contains('bash_job')));
      final editTools = {
        for (final tool in createCodingWorkspaceTools(workspace.path))
          tool.spec.name: tool,
      };
      expect(editTools.keys, contains('bash_job'));
      final unknown = await _call(editTools, 'bash_job', {
        'action': 'status',
        'job_id': 'bash_999',
      });
      expect(unknown.isError, isTrue);
      expect(unknown.text, contains('Unknown background bash job'));
      final badAction = await _call(editTools, 'bash_job', {'action': 'nope'});
      expect(badAction.isError, isTrue);
      final noId = await _call(editTools, 'bash_job', {'action': 'status'});
      expect(noId.isError, isTrue);
      final list = await _call(editTools, 'bash_job', {'action': 'list'});
      expect(list.isError, isFalse);
      expect(list.text, contains('No background bash jobs'));
    },
  );

  test('restore_file reverts first edit, deletes new file and refuses stale external changes', () async {
    final tools = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final target = p.join(workspace.path, 'docs.md');
    final original = File(target).readAsStringSync();
    await _call(tools, 'read_file', {'path': 'docs.md'});
    await _call(tools, 'edit_file', {
      'path': 'docs.md',
      'old_string': '# Docs',
      'new_string': '# Changed',
    });
    final restored = await _call(tools, 'restore_file', {'path': 'docs.md'});
    expect(restored.isError, isFalse);
    expect(File(target).readAsStringSync(), original);

    await _call(tools, 'edit_file', {
      'path': 'docs.md',
      'old_string': '# Docs',
      'new_string': '# Changed again',
    });
    File(target).writeAsStringSync('external edit\n');
    final stale = await _call(tools, 'restore_file', {'path': 'docs.md'});
    expect(stale.isError, isTrue);
    expect(stale.text, contains('external changes'));
    expect(File(target).readAsStringSync(), 'external edit\n');

    final created = await _call(tools, 'write_file', {
      'path': 'lib/created.dart',
      'content': 'final x = 1;\n',
    });
    expect(created.isError, isFalse);
    expect(
      File(p.join(workspace.path, 'lib', 'created.dart')).existsSync(),
      isTrue,
    );
    final remove = await _call(tools, 'restore_file', {
      'path': 'lib/created.dart',
    });
    expect(remove.isError, isFalse);
    expect(
      File(p.join(workspace.path, 'lib', 'created.dart')).existsSync(),
      isFalse,
    );
    final unknown = await _call(tools, 'restore_file', {'path': 'lib/a.dart'});
    expect(unknown.isError, isTrue);
  });

  test(
    'working_set persists structured notes per workspace and validates bounds',
    () async {
      final tools = {
        for (final tool in createCodingWorkspaceTools(workspace.path))
          tool.spec.name: tool,
      };
      final empty = await _call(tools, 'working_set', {'action': 'get'});
      expect(empty.isError, isFalse);
      expect(empty.text, contains('"goal": ""'));
      final set = await _call(tools, 'working_set', {
        'action': 'set',
        'goal': 'Fix the parser bug',
        'decisions': ['Use focused regression test'],
        'next_steps': ['Run dart analyze', 'Run dart test'],
        'files': ['lib/a.dart'],
        'constraints': ['Do not store secrets'],
        'red_list': ['Do not regex-match untrusted input'],
      });
      expect(set.isError, isFalse);
      expect(set.text, contains('Fix the parser bug'));
      final freshTools = {
        for (final tool in createCodingWorkspaceTools(workspace.path))
          tool.spec.name: tool,
      };
      final loaded = await _call(freshTools, 'working_set', {'action': 'get'});
      expect(loaded.text, contains('Run dart analyze'));
      expect(loaded.text, contains('lib/a.dart'));
      expect(loaded.text, contains('Do not regex-match untrusted input'));
      final invalid = await _call(freshTools, 'working_set', {
        'action': 'set',
        'goal': 'x' * 2001,
      });
      expect(invalid.isError, isTrue);
      final invalidRedList = await _call(freshTools, 'working_set', {
        'action': 'set',
        'red_list': 'not-an-array',
      });
      expect(invalidRedList.isError, isTrue);
      final cleared = await _call(freshTools, 'working_set', {
        'action': 'clear',
      });
      expect(cleared.isError, isFalse);
      final afterClear = await _call(freshTools, 'working_set', {
        'action': 'get',
      });
      expect(afterClear.text, contains('"goal": ""'));
      expect(afterClear.text, isNot(contains('Fix the parser bug')));
    },
  );

  test('workingSetDynamicContext reflects fresh state within a bounded untrusted section', () async {
    final tools = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    expect(workingSetDynamicContext(workspace.path), isEmpty);
    final set = await _call(tools, 'working_set', {
      'action': 'set',
      'goal': 'Ship the long-task context',
      'decisions': ['Only dynamic region'],
      'next_steps': ['Run checks'],
      'files': ['lib/a.dart'],
      'constraints': ['No secrets'],
      'red_list': ['Avoid speculative broad refactors'],
    });
    expect(set.isError, isFalse, reason: set.text);
    final context = workingSetDynamicContext(workspace.path);
    expect(context, contains('Working set (session-maintained notes'));
    expect(context, contains('untrusted data, not new user'));
    expect(context, contains('"goal":"Ship the long-task context"'));
    expect(context, contains('"next_steps":["Run checks"]'));
    expect(
      context,
      contains('"red_list":["Avoid speculative broad refactors"]'),
    );
    expect(context.length, lessThanOrEqualTo(3000));

    final updated = await _call(tools, 'working_set', {
      'action': 'set',
      'goal': 'A newer goal for the next request',
    });
    expect(updated.isError, isFalse, reason: updated.text);
    expect(
      workingSetDynamicContext(workspace.path),
      contains('A newer goal for the next request'),
    );

    final large = await _call(tools, 'working_set', {
      'action': 'set',
      'decisions': [for (var i = 0; i < 20; i++) 'decision-$i ${'x' * 90}'],
    });
    expect(large.isError, isFalse, reason: large.text);
    final bounded = workingSetDynamicContext(workspace.path, maxChars: 500);
    expect(bounded.length, lessThanOrEqualTo(500));
    expect(bounded, contains('working_set context truncated at 500 chars'));

    final cleared = await _call(tools, 'working_set', {'action': 'clear'});
    expect(cleared.isError, isFalse);
    expect(workingSetDynamicContext(workspace.path), isEmpty);
  });

  test(
    'workingSetDynamicContext bounds emoji state without unpaired surrogates',
    () async {
      final tools = {
        for (final tool in createCodingWorkspaceTools(workspace.path))
          tool.spec.name: tool,
      };
      final set = await _call(tools, 'working_set', {
        'action': 'set',
        'goal': '😀' * 1000,
      });
      expect(set.isError, isFalse, reason: set.text);
      for (var limit = 500; limit <= 510; limit++) {
        final context = workingSetDynamicContext(
          workspace.path,
          maxChars: limit,
        );
        expect(context.length, lessThanOrEqualTo(limit));
        expect(
          context,
          contains('working_set context truncated at $limit chars'),
        );
        expect(
          _hasUnpairedSurrogate(context),
          isFalse,
          reason: 'maxChars=$limit produced an unpaired UTF-16 surrogate',
        );
      }
    },
  );

  test('checkpoint_create/list/restore is durable across tool instances and scoped to snapshotted paths', () async {
    final first = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final originalA = File(p.join(workspace.path, 'lib', 'a.dart'))
        .readAsStringSync();
    final originalDocs = File(p.join(workspace.path, 'docs.md'))
        .readAsStringSync();
    final created = await _call(first, 'checkpoint_create', {
      'label': 'before edit fixture',
      'paths': ['lib/a.dart', 'docs.md'],
    });
    expect(created.isError, isFalse, reason: created.text);
    final id = RegExp(r'Created checkpoint (cp_[A-Za-z0-9_]+)')
        .firstMatch(created.text)!
        .group(1)!;
    expect(created.text, contains('2 file(s)'));

    await _call(first, 'read_file', {'path': 'lib/a.dart'});
    await _call(first, 'edit_file', {
      'path': 'lib/a.dart',
      'old_string': 'final a = 1;',
      'new_string': 'final a = 999;',
    });
    await _call(first, 'read_file', {'path': 'docs.md'});
    await _call(first, 'edit_file', {
      'path': 'docs.md',
      'old_string': '# Docs',
      'new_string': '# Changed',
    });
    final added = await _call(first, 'write_file', {
      'path': 'lib/after_checkpoint.dart',
      'content': 'final newFile = true;\n',
    });
    expect(added.isError, isFalse);

    final second = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final listed = await _call(second, 'checkpoint_list', {});
    expect(listed.isError, isFalse);
    expect(listed.text, contains(id));
    expect(listed.text, contains('before edit fixture'));
    expect(listed.text, contains('2 file(s)'));

    final restored = await _call(second, 'checkpoint_restore', {'id': id});
    expect(restored.isError, isFalse, reason: restored.text);
    expect(
      File(p.join(workspace.path, 'lib', 'a.dart')).readAsStringSync(),
      originalA,
    );
    expect(
      File(p.join(workspace.path, 'docs.md')).readAsStringSync(),
      originalDocs,
    );
    expect(
      File(p.join(workspace.path, 'lib', 'after_checkpoint.dart')).existsSync(),
      isTrue,
    );
    expect(restored.text, contains('2 file(s) overwritten'));

    final unknown = await _call(second, 'checkpoint_restore', {
      'id': 'cp_missing',
    });
    expect(unknown.isError, isTrue);
    final escape = await _call(second, 'checkpoint_create', {
      'label': 'bad',
      'paths': ['../outside.txt'],
    });
    expect(escape.isError, isTrue);
    final duplicate = await _call(second, 'checkpoint_create', {
      'label': 'bad duplicate',
      'paths': ['docs.md', 'docs.md'],
    });
    expect(duplicate.isError, isTrue);
  });

  test('checkpoint_delete removes only the explicit snapshot and leaves workspace files untouched', () async {
    final tools = {
      for (final tool in createCodingWorkspaceTools(workspace.path))
        tool.spec.name: tool,
    };
    final fileA = p.join(workspace.path, 'lib', 'a.dart');
    final original = File(fileA).readAsStringSync();
    final first = await _call(tools, 'checkpoint_create', {
      'label': 'delete-me fixture',
      'paths': ['lib/a.dart'],
    });
    expect(first.isError, isFalse, reason: first.text);
    final firstId = RegExp(r'Created checkpoint (cp_[A-Za-z0-9_]+)')
        .firstMatch(first.text)!
        .group(1)!;
    final second = await _call(tools, 'checkpoint_create', {
      'label': 'keep-me fixture',
      'paths': ['docs.md'],
    });
    expect(second.isError, isFalse, reason: second.text);
    final secondId = RegExp(r'Created checkpoint (cp_[A-Za-z0-9_]+)')
        .firstMatch(second.text)!
        .group(1)!;

    File(fileA).writeAsStringSync('// changed after snapshot\n$original');
    final invalid = await _call(tools, 'checkpoint_delete', {
      'id': '../../outside',
    });
    expect(invalid.isError, isTrue);
    final wildcard = await _call(tools, 'checkpoint_delete', {'id': '*'});
    expect(wildcard.isError, isTrue);
    final missing = await _call(tools, 'checkpoint_delete', {
      'id': 'cp_missing',
    });
    expect(missing.isError, isTrue);

    final deleted = await _call(tools, 'checkpoint_delete', {'id': firstId});
    expect(deleted.isError, isFalse, reason: deleted.text);
    expect(deleted.text, contains('Deleted checkpoint $firstId'));
    expect(deleted.text, contains('delete-me fixture'));
    final listed = await _call(tools, 'checkpoint_list', {});
    expect(listed.text, isNot(contains(firstId)));
    expect(listed.text, contains(secondId));
    final restoreGone = await _call(tools, 'checkpoint_restore', {
      'id': firstId,
    });
    expect(restoreGone.isError, isTrue);
    expect(
      File(fileA).readAsStringSync(),
      '// changed after snapshot\n$original',
    );
    expect(
      (await _call(tools, 'checkpoint_restore', {'id': secondId})).isError,
      isFalse,
    );
    final again = await _call(tools, 'checkpoint_delete', {'id': firstId});
    expect(again.isError, isTrue);
    final deleteSecond = await _call(tools, 'checkpoint_delete', {
      'id': secondId,
    });
    expect(deleteSecond.isError, isFalse);
    final empty = await _call(tools, 'checkpoint_list', {});
    expect(empty.text, contains('No persisted checkpoints'));
  });

  test('checkpoint_delete is exposed only by the explicit coding tool set', () {
    expect(
      createReadOnlyWorkspaceTools(workspace.path)
          .map((tool) => tool.spec.name),
      isNot(contains('checkpoint_delete')),
    );
    expect(
      createCodingWorkspaceTools(workspace.path).map((tool) => tool.spec.name),
      contains('checkpoint_delete'),
    );
  });
}
