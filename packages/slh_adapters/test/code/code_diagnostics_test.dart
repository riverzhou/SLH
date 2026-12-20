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
  final root = Directory.systemTemp.createTempSync('slh-diagnostics-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_diag_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'lib', 'good.dart'))
      .writeAsStringSync('int add(int a, int b) => a + b;\n');
  File(p.join(root.path, 'lib', 'bad.dart'))
      .writeAsStringSync('int broken( {\n');
  File(p.join(root.path, 'lib', 'warn.dart'))
      .writeAsStringSync("import 'dart:io';\n\nint answer() => 42;\n");
  File(
    p.join(root.path, 'lib', 'info.dart'),
  ).writeAsStringSync('void unusedDemo() {\n  final unusedVariable = 42;\n}\n');
  return root;
}

void main() {
  test('code_diagnostics uses the real Dart analyzer, hashes files and honors bounds', () async {
    if (resolveDartExecutable() == null) return;
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    final result = await tools['code_diagnostics']!.call({});
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('Dart analyzer diagnostics (read-only'));
    expect(result.text, contains('ERROR lib/bad.dart:1:5'));
    expect(result.text, contains('BODY_MIGHT_COMPLETE_NORMALLY'));
    expect(result.text, contains('MISSING_FUNCTION_BODY'));
    expect(result.text, contains('WARNING lib/warn.dart:'));
    expect(result.text, contains('UNUSED_IMPORT'));
    expect(result.text, contains('WARNING lib/info.dart:'));
    expect(result.text, contains('UNUSED_LOCAL_VARIABLE'));
    expect(result.text, contains('analyzer exit code: 3'));
    expect(result.text, isNot(contains(root.path)));
    expect(result.text, isNot(contains(root.path.replaceAll('\\', '/'))));
    final badHash = sha256.convert(
      File(p.join(root.path, 'lib', 'bad.dart')).readAsBytesSync(),
    );
    expect(result.text, contains('- lib/bad.dart sha256:$badHash'));
    expect(result.text, contains('- lib/warn.dart sha256:'));
    expect(result.text, isNot(contains('- lib/good.dart')));
    expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);

    // Diagnostics are read-only and must not grant edit permission.
    final unreadEdit = await tools['edit_file']!.call({
      'path': 'lib/good.dart',
      'old_string': 'int add',
      'new_string': 'int plus',
    });
    expect(unreadEdit.isError, isTrue);

    final bounded = await tools['code_diagnostics']!.call({'max_items': 1});
    expect(bounded.isError, isFalse, reason: bounded.text);
    expect(bounded.text, contains('Truncated: item budget 1 reached'));
    final diagnosticLines = const LineSplitter()
        .convert(bounded.text)
        .where((line) => RegExp(r'^(ERROR|WARNING|INFO) ').hasMatch(line))
        .toList();
    expect(diagnosticLines, hasLength(1));
    expect(bounded.text, contains('0 below severity threshold'));

    final cleanPath = await tools['code_diagnostics']!.call({
      'paths': ['lib/good.dart'],
    });
    expect(cleanPath.isError, isFalse, reason: cleanPath.text);
    expect(cleanPath.text, contains('No diagnostics matched.'));
    expect(cleanPath.text, isNot(contains('lib/bad.dart')));
    expect(cleanPath.text, contains('analyzer exit code: 0'));

    final filtered = await tools['code_diagnostics']!.call({
      'paths': ['lib/warn.dart'],
      'min_severity': 'error',
    });
    expect(filtered.isError, isFalse, reason: filtered.text);
    expect(filtered.text, contains('No diagnostics matched.'));
    expect(filtered.text, contains('1 below severity threshold'));
    expect(filtered.text, isNot(contains('UNUSED_IMPORT')));

    File(p.join(root.path, 'lib', 'bad.dart'))
        .writeAsStringSync('int broken() => 1;\n');
    final fixed = await tools['code_diagnostics']!.call({
      'paths': ['lib/bad.dart'],
    });
    expect(fixed.isError, isFalse, reason: fixed.text);
    expect(fixed.text, contains('No diagnostics matched.'));

    File(p.join(root.path, 'lib', 'noisy.dart')).writeAsStringSync(
      [
        for (var i = 0; i < 60; i++)
          "final ${'x' * 200}$i = unknown${'y' * 600}$i;",
      ].join('\n'),
    );
    final huge = await tools['code_diagnostics']!.call({
      'paths': ['lib/noisy.dart'],
      'max_items': 100,
    });
    expect(huge.isError, isFalse, reason: huge.text);
    expect(huge.text.length, lessThanOrEqualTo(20000));
    expect(huge.text, contains('chars omitted'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('code_diagnostics validates paths/inputs, reports missing Dart and stays edit-only', () async {
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final readonly = createReadOnlyWorkspaceTools(root.path);
    expect(
      readonly.map((tool) => tool.spec.name),
      isNot(contains('code_diagnostics')),
    );
    final tools = _tools(root.path);
    expect(tools.keys, contains('code_diagnostics'));

    final escape = await tools['code_diagnostics']!.call({
      'paths': ['../outside.dart'],
    });
    expect(escape.isError, isTrue);
    expect(escape.text, contains('outside the workspace'));
    final missing = await tools['code_diagnostics']!.call({
      'paths': ['lib/nope.dart'],
    });
    expect(missing.isError, isTrue);
    expect(missing.text, contains('does not exist'));
    final wrongPaths = await tools['code_diagnostics']!.call({'paths': 42});
    expect(wrongPaths.isError, isTrue);
    expect(wrongPaths.text, contains('paths must be an array'));
    final tooMany = await tools['code_diagnostics']!.call({
      'paths': [for (var i = 0; i < 21; i++) 'lib/good.dart'],
    });
    expect(tooMany.isError, isTrue);
    expect(tooMany.text, contains('at most 20'));
    final badSeverity = await tools['code_diagnostics']!.call({
      'min_severity': 'fatal',
    });
    expect(badSeverity.isError, isTrue);
    expect(badSeverity.text, contains('min_severity'));

    final noDart = _tools(
      root.path,
      dartPath: p.join(root.path, 'missing-dart.exe'),
    );
    final noDartResult = await noDart['code_diagnostics']!.call({});
    expect(noDartResult.isError, isTrue);
    expect(noDartResult.text, contains('Dart executable not found'));
  });

  test(
    'code_diagnostics stops a hung analyzer on timeout and reports it',
    () async {
      if (!Platform.isWindows) return;
      final root = _fixture();
      addTearDown(() async {
        for (var attempt = 0; attempt < 20; attempt++) {
          try {
            if (root.existsSync()) root.deleteSync(recursive: true);
            return;
          } on FileSystemException {
            // The fake analyzer's child can hold the cwd for a moment.
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        }
      });
      final slow = File(p.join(root.path, 'slow-dart.bat'));
      slow.writeAsStringSync('@ping -n 4 127.0.0.1 >nul\r\n@exit /b 0\r\n');
      final tools = _tools(root.path, dartPath: slow.path);
      final stopwatch = Stopwatch()..start();
      final timedOut = await tools['code_diagnostics']!.call({
        'timeout_ms': 1000,
      });
      stopwatch.stop();
      expect(timedOut.isError, isTrue);
      expect(timedOut.text, contains('timed out after 1000ms'));
      expect(timedOut.text, contains('analyzer process was stopped'));
      expect(stopwatch.elapsedMilliseconds, lessThan(6000));
    },
  );
}
