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
  final root = Directory.systemTemp.createTempSync('slh-workspace-symbols-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_workspace_symbols_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'lib', 'a.dart')).writeAsStringSync('''
class WidgetModel {
  String describe() => 'widget';

  void doWork() {}
}
''');
  File(p.join(root.path, 'lib', 'b.dart')).writeAsStringSync('''
import 'a.dart';

void useWidget() {
  final w = WidgetModel();
  w.doWork();
}
''');
  return root;
}

void main() {
  test(
    'code_workspace_symbols finds real Dart LSP symbols across files',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final result = await tools['code_workspace_symbols']!.call({
        'query': 'Widget',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('Dart workspace symbol search'));
      expect(result.text, contains('query: Widget'));
      expect(result.text, contains('selection: auto: pubspec.yaml'));
      expect(result.text, contains('WidgetModel'));
      expect(result.text, contains('path=lib/a.dart'));
      expect(result.text, contains('range=1:'));
      final aHash = sha256.convert(
        File(p.join(root.path, 'lib', 'a.dart')).readAsBytesSync(),
      );
      expect(result.text, contains('- lib/a.dart sha256:$aHash'));
      expect(result.text, isNot(contains(root.path)));
      expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);

      final method = await tools['code_workspace_symbols']!.call({
        'query': 'doWork',
      });
      expect(method.isError, isFalse, reason: method.text);
      expect(method.text, contains('doWork'));
      expect(method.text, contains('container=WidgetModel'));
      expect(method.text, contains('Method doWork'));

      final function = await tools['code_workspace_symbols']!.call({
        'query': 'useWidget',
      });
      expect(function.isError, isFalse, reason: function.text);
      expect(function.text, contains('Function useWidget'));
      expect(function.text, contains('path=lib/b.dart'));

      final none = await tools['code_workspace_symbols']!.call({
        'query': 'NoSuchSymbolAtAll',
      });
      expect(none.isError, isFalse, reason: none.text);
      expect(none.text, contains('No matching workspace symbols returned.'));

      final bounded = await tools['code_workspace_symbols']!.call({
        'query': 'Widget',
        'max_items': 1,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(bounded.text, contains('Summary: 1 shown of '));
      expect(bounded.text, contains('Truncated: item budget 1 reached'));
      expect(
        bounded.text
            .split('\n')
            .where((line) => line.contains(' range='))
            .length,
        1,
      );
      expect(bounded.text.length, lessThanOrEqualTo(12000));

      final unreadEdit = await tools['edit_file']!.call({
        'path': 'lib/a.dart',
        'old_string': 'WidgetModel',
        'new_string': 'WidgetModel2',
      });
      expect(unreadEdit.isError, isTrue);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_workspace_symbols validates input/availability and stays edit-only',
    () async {
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final readonly = createReadOnlyWorkspaceTools(root.path);
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_workspace_symbols')),
      );
      final tools = _tools(root.path);
      expect(tools.keys, contains('code_workspace_symbols'));
      expect(tools['code_workspace_symbols']!.spec.readOnly, isTrue);

      final empty = await tools['code_workspace_symbols']!.call({
        'query': '   ',
      });
      expect(empty.isError, isTrue);
      expect(empty.text, contains('query is required'));
      final missing = await tools['code_workspace_symbols']!.call({});
      expect(missing.isError, isTrue);
      expect(missing.text, contains('query is required'));
      final wrongType = await tools['code_workspace_symbols']!.call({
        'query': 42,
      });
      expect(wrongType.isError, isTrue);
      expect(wrongType.text, contains('query is required'));

      final noDart = _tools(
        root.path,
        dartPath: p.join(root.path, 'missing-dart.exe'),
      );
      final noDartResult = await noDart['code_workspace_symbols']!.call({
        'query': 'Widget',
      });
      expect(noDartResult.isError, isTrue);
      expect(noDartResult.text, contains('Dart executable not found'));
    },
  );

  test(
    'code_workspace_symbols stops a hung language server on timeout',
    () async {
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
      final timedOut = await tools['code_workspace_symbols']!.call({
        'query': 'Widget',
        'timeout_ms': 1000,
      });
      stopwatch.stop();
      expect(timedOut.isError, isTrue);
      expect(timedOut.text, contains('timed out after 1000ms'));
      expect(stopwatch.elapsedMilliseconds, lessThan(6000));
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
