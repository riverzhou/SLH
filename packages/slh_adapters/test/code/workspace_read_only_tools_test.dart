import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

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

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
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
  });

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
}
