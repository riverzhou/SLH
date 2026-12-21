import 'dart:convert';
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
  final root = Directory.systemTemp.createTempSync('slh-symbols-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_symbols_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'notes.unknown')).writeAsStringSync('plain text\n');
  File(p.join(root.path, 'lib', 'sample.dart')).writeAsStringSync('''
class Greeter {
  final String name;
  Greeter(this.name);
  String greet(String who) { return 'Hello \$who'; }
}
enum Mood { happy, sad }
void topLevel() {}
const answer = 42;
''');
  return root;
}

void main() {
  test('code_symbols returns a real Dart LSP documentSymbol outline', () async {
    if (resolveDartExecutable() == null) return;
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    final sample = File(p.join(root.path, 'lib', 'sample.dart'));
    final hash = sha256.convert(sample.readAsBytesSync());
    final result = await tools['code_symbols']!.call({
      'path': 'lib/sample.dart',
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('Dart symbol outline (LSP documentSymbol'));
    expect(result.text, contains('file: lib/sample.dart'));
    expect(result.text, contains('file sha256: $hash'));
    expect(result.text, contains('Class Greeter'));
    expect(result.text, contains('Field name'));
    expect(result.text, contains('Constructor Greeter'));
    expect(result.text, contains('Method greet'));
    expect(result.text, contains('Enum Mood'));
    expect(result.text, contains('Function topLevel'));
    expect(result.text, contains('Variable answer'));
    expect(result.text, contains('detail=(String who)'));
    expect(result.text, contains('container=Greeter'));
    expect(result.text, contains('range=1:1-5:2'));
    expect(result.text, contains('selection=1:7-1:14'));
    expect(result.text, isNot(contains(root.path)));
    expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);

    // Observing symbols must not grant edit permission.
    final unreadEdit = await tools['edit_file']!.call({
      'path': 'lib/sample.dart',
      'old_string': 'class Greeter',
      'new_string': 'class Greeter2',
    });
    expect(unreadEdit.isError, isTrue);

    final limited = await tools['code_symbols']!.call({
      'path': 'lib/sample.dart',
      'max_items': 1,
    });
    expect(limited.isError, isFalse, reason: limited.text);
    expect(limited.text, contains('Summary: 1 shown of '));
    expect(limited.text, contains('Truncated: item budget 1 reached'));
    expect(
      const LineSplitter()
          .convert(limited.text)
          .where((line) => line.contains(' range='))
          .length,
      1,
    );
    expect(limited.text.length, lessThanOrEqualTo(12000));

    final big = File(p.join(root.path, 'lib', 'big.dart'));
    final buffer = StringBuffer();
    final longName = 'longMethodName${'x' * 80}';
    for (var c = 0; c < 30; c++) {
      buffer.writeln('class Big$c {');
      for (var m = 0; m < 4; m++) {
        buffer.writeln('  int $longName$c$m() => $m;');
      }
      buffer.writeln('}');
    }
    big.writeAsStringSync(buffer.toString());
    final huge = await tools['code_symbols']!.call({
      'path': 'lib/big.dart',
      'max_items': 100,
    });
    expect(huge.isError, isFalse, reason: huge.text);
    expect(huge.text.length, lessThanOrEqualTo(12000));
    expect(huge.text, contains('chars omitted'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'code_symbols validates inputs, requires Dart and stays edit-only',
    () async {
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final readonly = createReadOnlyWorkspaceTools(root.path);
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_symbols')),
      );
      final tools = _tools(root.path);
      expect(tools.keys, contains('code_symbols'));

      final noPath = await tools['code_symbols']!.call({});
      expect(noPath.isError, isTrue);
      expect(noPath.text, contains('path is required'));
      final missing = await tools['code_symbols']!.call({
        'path': 'lib/nope.dart',
      });
      expect(missing.isError, isTrue);
      expect(missing.text, contains('does not exist'));
      final escape = await tools['code_symbols']!.call({
        'path': '../outside.dart',
      });
      expect(escape.isError, isTrue);
      expect(escape.text, contains('outside the workspace'));
      final directory = await tools['code_symbols']!.call({'path': 'lib'});
      expect(directory.isError, isTrue);
      expect(directory.text, contains('Not a file'));
      final notDart = await tools['code_symbols']!.call({
        'path': 'notes.unknown',
      });
      expect(notDart.isError, isTrue);
      expect(
        notDart.text,
        contains('No language server is configured for ".unknown" files'),
      );

      final noDart = _tools(
        root.path,
        dartPath: p.join(root.path, 'missing-dart.exe'),
      );
      final noDartResult = await noDart['code_symbols']!.call({
        'path': 'lib/sample.dart',
      });
      expect(noDartResult.isError, isTrue);
      expect(noDartResult.text, contains('Dart executable not found'));
    },
  );

  test('code_symbols stops a hung Dart language server on timeout', () async {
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
    final timedOut = await tools['code_symbols']!.call({
      'path': 'lib/sample.dart',
      'timeout_ms': 1000,
    });
    stopwatch.stop();
    expect(timedOut.isError, isTrue);
    expect(timedOut.text, contains('timed out after 1000ms'));
    expect(stopwatch.elapsedMilliseconds, lessThan(6000));

    final closed = File(p.join(root.path, 'closed-dart.bat'));
    closed.writeAsStringSync('@exit /b 3\r\n');
    final closedTools = _tools(root.path, dartPath: closed.path);
    final closedResult = await closedTools['code_symbols']!.call({
      'path': 'lib/sample.dart',
      'timeout_ms': 5000,
    });
    expect(closedResult.isError, isTrue);
    expect(closedResult.text, contains('closed its output'));
  }, timeout: const Timeout(Duration(seconds: 30)));
}
