import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

Directory _fixture() {
  final root = Directory.systemTemp.createTempSync('slh-rename-apply-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_rename_apply_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'lib', 'nav.dart')).writeAsStringSync('''
class Greeter {
  final String name;
  Greeter(this.name);
  String greet(String who) => 'Hello \$who';
}

int add(int a, int b) => a + b;

void main() {
  final g = Greeter('world');
  final total = add(1, 2);
  print(g.greet('you') + '\$total');
}
''');
  File(p.join(root.path, 'lib', 'a.dart')).writeAsStringSync('''
class WidgetModel {
  String describe() => 'widget';

  void ping() {}
}
''');
  File(p.join(root.path, 'lib', 'b.dart')).writeAsStringSync('''
import 'a.dart';

void useWidget() {
  final w = WidgetModel();
  w.ping();
}
''');
  return root;
}

void main() {
  test(
    'code_rename_apply edits one file after read and updates observed hash',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final nav = File(p.join(root.path, 'lib', 'nav.dart'));
      final read = await tools['read_file']!.call({'path': 'lib/nav.dart'});
      expect(read.isError, isFalse, reason: read.text);
      final result = await tools['code_rename_apply']!.call({
        'path': 'lib/nav.dart',
        'line': 4,
        'column': 10,
        'new_name': 'welcome',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('Applied Dart LSP rename'));
      expect(result.text, contains('lib/nav.dart'));
      expect(result.text, contains('read-back verified'));
      final content = nav.readAsStringSync();
      expect(content, contains('String welcome(String who)'));
      expect(content, contains("print(g.welcome('you')"));
      expect(content, isNot(contains('String greet(')));
      expect(content, isNot(contains("g.greet('you')")));
      expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);
      expect(result.text.length, lessThanOrEqualTo(12000));

      // The rename updated the observed hash; the file can be edited without
      // a second read_file only because its post-rename hash is now observed.
      final editAfter = await tools['edit_file']!.call({
        'path': 'lib/nav.dart',
        'old_string': 'welcome',
        'new_string': 'salute',
        'replace_all': true,
      });
      expect(editAfter.isError, isFalse, reason: editAfter.text);
      expect(nav.readAsStringSync(), contains('salute'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_rename_apply edits multiple files and restore_file reverts them',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final a = File(p.join(root.path, 'lib', 'a.dart'));
      final b = File(p.join(root.path, 'lib', 'b.dart'));
      final originalA = a.readAsStringSync();
      final originalB = b.readAsStringSync();
      for (final path in ['lib/a.dart', 'lib/b.dart']) {
        final read = await tools['read_file']!.call({'path': path});
        expect(read.isError, isFalse, reason: read.text);
      }
      final result = await tools['code_rename_apply']!.call({
        'path': 'lib/a.dart',
        'line': 1,
        'column': 7,
        'new_name': 'RenamedWidget',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('2 file(s)'));
      expect(result.text, contains('lib/a.dart'));
      expect(result.text, contains('lib/b.dart'));
      expect(a.readAsStringSync(), contains('class RenamedWidget'));
      expect(b.readAsStringSync(), contains('RenamedWidget()'));
      expect(a.readAsStringSync(), isNot(contains('WidgetModel')));
      expect(b.readAsStringSync(), isNot(contains('WidgetModel')));

      for (final path in ['lib/a.dart', 'lib/b.dart']) {
        final restored = await tools['restore_file']!.call({'path': path});
        expect(restored.isError, isFalse, reason: restored.text);
      }
      expect(a.readAsStringSync(), originalA);
      expect(b.readAsStringSync(), originalB);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('code_rename_apply refuses unread, partially-read and stale files without writing', () async {
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    final nav = File(p.join(root.path, 'lib', 'nav.dart'));
    final originalNav = nav.readAsStringSync();
    final unread = await tools['code_rename_apply']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
      'new_name': 'welcome',
    });
    expect(unread.isError, isTrue);
    expect(unread.text, contains('Read the source file with read_file'));
    expect(nav.readAsStringSync(), originalNav);

    final a = File(p.join(root.path, 'lib', 'a.dart'));
    final b = File(p.join(root.path, 'lib', 'b.dart'));
    final originalA = a.readAsStringSync();
    final originalB = b.readAsStringSync();
    await tools['read_file']!.call({'path': 'lib/a.dart'});
    final partial = await tools['code_rename_apply']!.call({
      'path': 'lib/a.dart',
      'line': 1,
      'column': 7,
      'new_name': 'RenamedWidget',
    });
    expect(partial.isError, isTrue);
    expect(partial.text, contains('Read the affected file with read_file'));
    expect(partial.text, contains('lib/b.dart'));
    expect(a.readAsStringSync(), originalA);
    expect(b.readAsStringSync(), originalB);

    await tools['read_file']!.call({'path': 'lib/nav.dart'});
    nav.writeAsStringSync('$originalNav// external change\n');
    final stale = await tools['code_rename_apply']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
      'new_name': 'welcome',
    });
    expect(stale.isError, isTrue);
    expect(stale.text, contains('File changed since read_file'));
    expect(nav.readAsStringSync(), '$originalNav// external change\n');
  });

  test(
    'code_rename_apply validates names/positions and is not exposed read-only',
    () async {
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final readonly = createReadOnlyWorkspaceTools(root.path);
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_rename_apply')),
      );
      final tools = _tools(root.path);
      expect(tools.keys, contains('code_rename_apply'));
      expect(tools['code_rename_apply']!.spec.readOnly, isFalse);
      await tools['read_file']!.call({'path': 'lib/nav.dart'});
      final nav = File(p.join(root.path, 'lib', 'nav.dart'));
      final before = nav.readAsStringSync();
      final badName = await tools['code_rename_apply']!.call({
        'path': 'lib/nav.dart',
        'line': 4,
        'column': 10,
        'new_name': 'bad-name',
      });
      expect(badName.isError, isTrue);
      expect(
        badName.text,
        contains('new_name must be a valid Dart identifier'),
      );
      final noName = await tools['code_rename_apply']!.call({
        'path': 'lib/nav.dart',
        'line': 4,
        'column': 10,
      });
      expect(noName.isError, isTrue);
      expect(noName.text, contains('new_name is required'));
      final outOfRange = await tools['code_rename_apply']!.call({
        'path': 'lib/nav.dart',
        'line': 999,
        'column': 1,
        'new_name': 'welcome',
      });
      expect(outOfRange.isError, isTrue);
      expect(outOfRange.text, contains('outside'));
      final noEdits = await tools['code_rename_apply']!.call({
        'path': 'lib/nav.dart',
        'line': 5,
        'column': 1,
        'new_name': 'welcome',
      });
      expect(noEdits.isError, isTrue);
      expect(noEdits.text, contains('No rename edits returned'));
      expect(nav.readAsStringSync(), before);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );
}
