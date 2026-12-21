import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root, {String? dartPath}) => {
  for (final tool in createCodingWorkspaceTools(root, dartPath: dartPath))
    tool.spec.name: tool,
};

Directory _fixture() {
  final root = Directory.systemTemp.createTempSync('slh-completion-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_completion_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'notes.unknown')).writeAsStringSync('plain text\n');
  File(p.join(root.path, 'lib', 'complete.dart')).writeAsStringSync('''
class Greeter {
  String greet(String who) => 'Hello \$who';
  final String name = 'x';
}

void main() {
  final g = Greeter();
  g.
}
''');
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
  return root;
}

void main() {
  test(
    'code_completion returns real Dart LSP suggestions with bounds',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final source = File(p.join(root.path, 'lib', 'complete.dart'));
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final result = await tools['code_completion']!.call({
        'path': 'lib/complete.dart',
        'line': 8,
        'column': 5,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains('Dart completions (LSP textDocument/completion'),
      );
      expect(
        result.text,
        contains('source: lib/complete.dart line 8 column 5'),
      );
      expect(result.text, contains('source sha256: $hash'));
      expect(result.text, contains('is_incomplete='));
      expect(result.text, contains('greet'));
      expect(result.text, contains('name'));
      expect(result.text, isNot(contains(root.path)));
      expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);

      final bounded = await tools['code_completion']!.call({
        'path': 'lib/complete.dart',
        'line': 8,
        'column': 5,
        'max_items': 1,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(bounded.text, contains('Summary: 1 shown of '));
      expect(bounded.text, contains('Truncated: item budget 1 reached'));
      expect(
        bounded.text.split('\n').where((line) => line.startsWith('- ')).length,
        1,
      );
      expect(bounded.text.length, lessThanOrEqualTo(12000));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('code_rename_preview returns real WorkspaceEdit preview without modifying files', () async {
    if (resolveDartExecutable() == null) return;
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    final nav = File(p.join(root.path, 'lib', 'nav.dart'));
    final before = nav.readAsStringSync();
    final hash = sha256.convert(nav.readAsBytesSync()).toString();
    final result = await tools['code_rename_preview']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
      'new_name': 'welcome',
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('Dart rename preview'));
    expect(result.text, contains('preview only'));
    expect(result.text, contains('new_name: welcome'));
    expect(result.text, contains('source sha256: $hash'));
    expect(result.text, contains('range=4:10-4:15 new=welcome'));
    expect(result.text, contains('range=12:11-12:16 new=welcome'));
    expect(result.text, contains('- lib/nav.dart sha256:$hash'));
    expect(result.text, isNot(contains(root.path)));
    expect(nav.readAsStringSync(), before);
    expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);

    final bounded = await tools['code_rename_preview']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
      'new_name': 'welcome',
      'max_items': 1,
    });
    expect(bounded.isError, isFalse, reason: bounded.text);
    expect(bounded.text, contains('1 shown of '));
    expect(bounded.text, contains('Truncated: item budget 1 reached'));
    expect(bounded.text.length, lessThanOrEqualTo(12000));

    final unreadEdit = await tools['edit_file']!.call({
      'path': 'lib/nav.dart',
      'old_string': 'String greet',
      'new_string': 'String welcome',
    });
    expect(unreadEdit.isError, isTrue);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('completion and rename preview validate input/availability and stay edit-only', () async {
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final readonly = createReadOnlyWorkspaceTools(root.path);
    expect(
      readonly.map((tool) => tool.spec.name),
      isNot(contains('code_completion')),
    );
    expect(
      readonly.map((tool) => tool.spec.name),
      isNot(contains('code_rename_preview')),
    );
    final tools = _tools(root.path);
    expect(tools.keys, contains('code_completion'));
    expect(tools.keys, contains('code_rename_preview'));

    for (final name in ['code_completion', 'code_rename_preview']) {
      final missing = await tools[name]!.call({
        'path': 'lib/nope.dart',
        'line': 1,
        'column': 1,
      });
      expect(missing.isError, isTrue);
      expect(missing.text, contains('does not exist'));
      final escape = await tools[name]!.call({
        'path': '../outside.dart',
        'line': 1,
        'column': 1,
      });
      expect(escape.isError, isTrue);
      expect(escape.text, contains('outside the workspace'));
      final dir = await tools[name]!.call({
        'path': 'lib',
        'line': 1,
        'column': 1,
      });
      expect(dir.isError, isTrue);
      expect(dir.text, contains('Not a file'));
      final nonDart = await tools[name]!.call({
        'path': 'notes.unknown',
        'line': 1,
        'column': 1,
        if (name == 'code_rename_preview') 'new_name': 'renamed',
      });
      expect(nonDart.isError, isTrue);
      expect(
        nonDart.text,
        contains('No language server is configured for ".unknown" files'),
      );
      final noLine = await tools[name]!.call({
        'path': 'lib/complete.dart',
        'line': 0,
        'column': 1,
      });
      expect(noLine.isError, isTrue);
      expect(noLine.text, contains('line must be a positive'));
      final outOfLine = await tools[name]!.call({
        'path': 'lib/complete.dart',
        'line': 999,
        'column': 1,
      });
      expect(outOfLine.isError, isTrue);
      expect(outOfLine.text, contains('outside'));
    }
    final noName = await tools['code_rename_preview']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
    });
    expect(noName.isError, isTrue);
    expect(noName.text, contains('new_name is required'));
    final badName = await tools['code_rename_preview']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
      'new_name': 'bad-name',
    });
    expect(badName.isError, isTrue);
    expect(badName.text, contains('new_name must be a valid Dart identifier'));
    final noDart = _tools(
      root.path,
      dartPath: p.join(root.path, 'missing-dart.exe'),
    );
    final noDartResult = await noDart['code_completion']!.call({
      'path': 'lib/complete.dart',
      'line': 8,
      'column': 5,
    });
    expect(noDartResult.isError, isTrue);
    expect(noDartResult.text, contains('Dart executable not found'));
  });

  test('completion stops a hung language server on timeout', () async {
    if (!Platform.isWindows) return;
    final root = _fixture();
    addTearDown(() async {
      for (var attempt = 0; attempt < 20; attempt++) {
        try {
          if (root.existsSync()) root.deleteSync(recursive: true);
          return;
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
    });
    final slow = File(p.join(root.path, 'slow-dart.bat'));
    slow.writeAsStringSync('@ping -n 4 127.0.0.1 >nul\r\n@exit /b 0\r\n');
    final tools = _tools(root.path, dartPath: slow.path);
    final stopwatch = Stopwatch()..start();
    final timedOut = await tools['code_completion']!.call({
      'path': 'lib/complete.dart',
      'line': 8,
      'column': 5,
      'timeout_ms': 1000,
    });
    stopwatch.stop();
    expect(timedOut.isError, isTrue);
    expect(timedOut.text, contains('timed out after 1000ms'));
    expect(stopwatch.elapsedMilliseconds, lessThan(6000));
  }, timeout: const Timeout(Duration(seconds: 30)));
}
