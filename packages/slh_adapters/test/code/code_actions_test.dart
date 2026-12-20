import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root, {String? dartPath}) => {
  for (final tool in createCodingWorkspaceTools(root, dartPath: dartPath))
    tool.spec.name: tool,
};

Directory _fixture() {
  final root = Directory.systemTemp.createTempSync('slh-code-actions-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_code_actions_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'lib', 'defs.dart')).writeAsStringSync('''
class WidgetModel {
  String describe() => 'widget';
}
''');
  File(p.join(root.path, 'lib', 'use.dart')).writeAsStringSync('''
void useWidget() {
  final w = WidgetModel();
  print(w.describe());
}
''');
  File(p.join(root.path, 'lib', 'quiet.dart'))
      .writeAsStringSync('// just a comment\n');
  return root;
}

void main() {
  test(
    'code_actions returns real Dart LSP quick fixes for a diagnostic',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final result = await tools['code_actions']!.call({
        'path': 'lib/use.dart',
        'line': 2,
        'column': 13,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains('Dart code actions (LSP textDocument/codeAction'),
      );
      expect(result.text, contains('source: lib/use.dart line 2 column 13'));
      expect(result.text, contains('actions: '));
      expect(result.text, contains("Add 'import' of 'defs.dart'"));
      expect(result.text, contains('- [Command]'));
      expect(result.text, contains('command=dart.edit.codeAction.apply'));
      expect(result.text, contains('Preview only; nothing was applied.'));
      expect(result.text.length, lessThanOrEqualTo(12000));
      expect(
        File(p.join(root.path, 'lib', 'use.dart')).readAsStringSync(),
        contains('WidgetModel'),
      );
      expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('code_actions supports explicit range, empty results, bounds and edit-only exposure', () async {
    if (resolveDartExecutable() == null) return;
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    final readonly = createReadOnlyWorkspaceTools(root.path);
    expect(
      readonly.map((tool) => tool.spec.name),
      isNot(contains('code_actions')),
    );
    expect(tools.keys, contains('code_actions'));
    expect(tools['code_actions']!.spec.readOnly, isTrue);

    final explicit = await tools['code_actions']!.call({
      'path': 'lib/use.dart',
      'line': 2,
      'column': 13,
      'end_line': 2,
      'end_column': 25,
    });
    expect(explicit.isError, isFalse, reason: explicit.text);
    expect(explicit.text, contains('selection: 2:13-2:25'));

    final none = await tools['code_actions']!.call({
      'path': 'lib/quiet.dart',
      'line': 1,
      'column': 1,
    });
    expect(none.isError, isFalse, reason: none.text);
    expect(none.text, contains('No code actions returned at that position.'));

    final bounded = await tools['code_actions']!.call({
      'path': 'lib/use.dart',
      'line': 2,
      'column': 13,
      'max_items': 1,
    });
    expect(bounded.isError, isFalse, reason: bounded.text);
    expect(bounded.text, contains('Summary: 1 shown of '));
    expect(bounded.text, contains('Truncated: item budget 1 reached'));
    expect(bounded.text.length, lessThanOrEqualTo(12000));

    final missing = await tools['code_actions']!.call({
      'path': 'lib/nope.dart',
      'line': 1,
      'column': 1,
    });
    expect(missing.isError, isTrue);
    expect(missing.text, contains('does not exist'));
    final escape = await tools['code_actions']!.call({
      'path': '../outside.dart',
      'line': 1,
      'column': 1,
    });
    expect(escape.isError, isTrue);
    expect(escape.text, contains('outside the workspace'));
    final badEnd = await tools['code_actions']!.call({
      'path': 'lib/use.dart',
      'line': 2,
      'column': 13,
      'end_line': 2,
      'end_column': 5,
    });
    expect(badEnd.isError, isTrue);
    expect(badEnd.text, contains('must not precede'));
    final halfEnd = await tools['code_actions']!.call({
      'path': 'lib/use.dart',
      'line': 2,
      'column': 13,
      'end_line': 2,
    });
    expect(halfEnd.isError, isTrue);
    expect(halfEnd.text, contains('provided together'));
    final outOfRange = await tools['code_actions']!.call({
      'path': 'lib/use.dart',
      'line': 999,
      'column': 1,
    });
    expect(outOfRange.isError, isTrue);
    expect(outOfRange.text, contains('outside'));

    final noDart = _tools(
      root.path,
      dartPath: p.join(root.path, 'missing-dart.exe'),
    );
    final noDartResult = await noDart['code_actions']!.call({
      'path': 'lib/use.dart',
      'line': 2,
      'column': 13,
    });
    expect(noDartResult.isError, isTrue);
    expect(noDartResult.text, contains('Dart executable not found'));
  });

  test('code_actions stops a hung language server on timeout', () async {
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
    final timedOut = await tools['code_actions']!.call({
      'path': 'lib/use.dart',
      'line': 2,
      'column': 13,
      'timeout_ms': 1000,
    });
    stopwatch.stop();
    expect(timedOut.isError, isTrue);
    expect(timedOut.text, contains('timed out after 1000ms'));
    expect(stopwatch.elapsedMilliseconds, lessThan(6000));
  }, timeout: const Timeout(Duration(seconds: 30)));
}
