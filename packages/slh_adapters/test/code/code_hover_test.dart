import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root, {String? dartPath}) => {
  for (final tool in createCodingWorkspaceTools(root, dartPath: dartPath))
    tool.spec.name: tool,
};

Directory _fixture() {
  final root = Directory.systemTemp.createTempSync('slh-hover-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_hover_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'notes.unknown')).writeAsStringSync('plain text\n');
  File(p.join(root.path, 'lib', 'model.dart')).writeAsStringSync('''
/// A widget model used for tests.
class WidgetModel {
  /// Describes the widget.
  String describe() => 'widget';
}
''');
  File(p.join(root.path, 'lib', 'use.dart')).writeAsStringSync('''
import 'model.dart';
void useWidget() {
  final w = WidgetModel();
  print(w.describe());
}
''');
  File(p.join(root.path, 'lib', 'blank.dart')).writeAsStringSync('''
void blank() {}

''');
  return root;
}

void main() {
  test(
    'code_hover returns real Dart LSP hover for classes and methods',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final use = File(p.join(root.path, 'lib', 'use.dart'));
      final original = use.readAsStringSync();

      final classHover = await tools['code_hover']!.call({
        'path': 'lib/use.dart',
        'line': 3,
        'column': 13,
      });
      expect(classHover.isError, isFalse, reason: classHover.text);
      expect(classHover.text, contains('Dart hover (LSP textDocument/hover'));
      expect(
        classHover.text,
        contains('source: lib/use.dart line 3 column 13'),
      );
      expect(classHover.text, contains('source sha256:'));
      expect(classHover.text, contains('WidgetModel'));
      expect(classHover.text, contains('WidgetModel()'));
      expect(classHover.text, contains('Declared in'));
      expect(classHover.text, contains('```dart'));
      expect(classHover.text.length, lessThanOrEqualTo(12000));

      final methodHover = await tools['code_hover']!.call({
        'path': 'lib/use.dart',
        'line': 4,
        'column': 12,
      });
      expect(methodHover.isError, isFalse, reason: methodHover.text);
      expect(methodHover.text, contains('describe'));
      expect(methodHover.text, contains('String'));

      final blank = await tools['code_hover']!.call({
        'path': 'lib/blank.dart',
        'line': 2,
        'column': 1,
      });
      expect(blank.isError, isFalse, reason: blank.text);
      expect(blank.text, contains('No hover information at that position.'));

      // Hover is read-only: it never grants edit permission.
      final unreadEdit = await tools['edit_file']!.call({
        'path': 'lib/use.dart',
        'old_string': 'WidgetModel',
        'new_string': 'OtherModel',
      });
      expect(unreadEdit.isError, isTrue);
      expect(use.readAsStringSync(), original);
      expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('code_hover validates inputs and stays edit-only', () async {
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final readonly = createReadOnlyWorkspaceTools(root.path);
    expect(
      readonly.map((tool) => tool.spec.name),
      isNot(contains('code_hover')),
    );
    final tools = _tools(root.path);
    expect(tools.keys, contains('code_hover'));
    expect(tools['code_hover']!.spec.readOnly, isTrue);

    Future<void> expectError(Map<String, Object?> input, String needle) async {
      final result = await tools['code_hover']!.call(input);
      expect(result.isError, isTrue, reason: result.text);
      expect(result.text, contains(needle));
    }

    await expectError({
      'path': 'lib/use.dart',
      'line': 0,
      'column': 1,
    }, 'line must be a positive');
    await expectError({
      'path': 'lib/use.dart',
      'line': 1,
      'column': 0,
    }, 'column must be a positive');
    await expectError({
      'path': 'lib/use.dart',
      'line': 999,
      'column': 1,
    }, 'outside');
    await expectError({
      'path': 'lib/use.dart',
      'line': 1,
      'column': 999,
    }, 'outside');
    await expectError({
      'path': 'lib/nope.dart',
      'line': 1,
      'column': 1,
    }, 'does not exist');
    await expectError({
      'path': '../outside.dart',
      'line': 1,
      'column': 1,
    }, 'outside the workspace');
    await expectError({
      'path': 'notes.unknown',
      'line': 1,
      'column': 1,
    }, 'No language server is configured for ".unknown" files');

    final noDart = _tools(
      root.path,
      dartPath: p.join(root.path, 'missing-dart.exe'),
    );
    final noDartResult = await noDart['code_hover']!.call({
      'path': 'lib/use.dart',
      'line': 3,
      'column': 13,
    });
    expect(noDartResult.isError, isTrue);
    expect(noDartResult.text, contains('Dart executable not found'));
  });

  test('code_hover stops a hung language server on timeout', () async {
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
    final timedOut = await tools['code_hover']!.call({
      'path': 'lib/use.dart',
      'line': 3,
      'column': 13,
      'timeout_ms': 1000,
    });
    stopwatch.stop();
    expect(timedOut.isError, isTrue);
    expect(timedOut.text, contains('timed out after 1000ms'));
    expect(stopwatch.elapsedMilliseconds, lessThan(6000));
  }, timeout: const Timeout(Duration(seconds: 30)));
}
