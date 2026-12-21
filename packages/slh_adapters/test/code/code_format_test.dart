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
  final root = Directory.systemTemp.createTempSync('slh-format-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_format_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'notes.unknown')).writeAsStringSync('plain text\n');
  File(p.join(root.path, 'lib', 'messy.dart')).writeAsStringSync('''
int add(int a,int b){return a+b;}
class A{final int x;A(this.x);}
''');
  return root;
}

void main() {
  test('code_format dry-run previews without writing, then apply formats after read', () async {
    if (resolveDartExecutable() == null) return;
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    final file = File(p.join(root.path, 'lib', 'messy.dart'));
    final original = file.readAsStringSync();
    final originalHash = sha256.convert(file.readAsBytesSync()).toString();

    final preview = await tools['code_format']!.call({
      'path': 'lib/messy.dart',
      'dry_run': true,
    });
    expect(preview.isError, isFalse, reason: preview.text);
    expect(preview.text, contains('Dart formatter preview'));
    expect(preview.text, contains('dry_run=true; no files modified'));
    expect(preview.text, contains('edits:'));
    expect(preview.text, contains('sha256: $originalHash'));
    expect(preview.text, contains('(proposed)'));
    expect(preview.text.length, lessThanOrEqualTo(12000));
    expect(file.readAsStringSync(), original);
    expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);

    // dry_run must not grant edit permission.
    final unreadEdit = await tools['edit_file']!.call({
      'path': 'lib/messy.dart',
      'old_string': 'int add',
      'new_string': 'int plus',
    });
    expect(unreadEdit.isError, isTrue);

    final read = await tools['read_file']!.call({'path': 'lib/messy.dart'});
    expect(read.isError, isFalse, reason: read.text);
    final applied = await tools['code_format']!.call({
      'path': 'lib/messy.dart',
    });
    expect(applied.isError, isFalse, reason: applied.text);
    expect(applied.text, contains('Formatted lib/messy.dart'));
    expect(applied.text, contains('read-back verified'));
    expect(applied.text, contains('Pre-format bytes saved'));
    final formatted = file.readAsStringSync();
    expect(formatted, isNot(original));
    expect(formatted, contains('int add(int a, int b) {'));
    expect(formatted, contains('return a + b;'));
    expect(formatted, contains('class A {'));
    expect(formatted, contains('final int x;'));

    final again = await tools['code_format']!.call({'path': 'lib/messy.dart'});
    expect(again.isError, isFalse, reason: again.text);
    expect(again.text, contains('Already formatted'));
    expect(file.readAsStringSync(), formatted);

    final editAfter = await tools['edit_file']!.call({
      'path': 'lib/messy.dart',
      'old_string': 'return a + b;',
      'new_string': 'return a - b;',
    });
    expect(editAfter.isError, isFalse, reason: editAfter.text);
    expect(file.readAsStringSync(), contains('return a - b;'));
    final restored = await tools['restore_file']!.call({
      'path': 'lib/messy.dart',
    });
    expect(restored.isError, isFalse, reason: restored.text);
    expect(file.readAsStringSync(), original);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'code_format refuses unread/stale files and validates paths/availability',
    () async {
      final root = _fixture();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final file = File(p.join(root.path, 'lib', 'messy.dart'));
      final original = file.readAsStringSync();
      final unread = await tools['code_format']!.call({
        'path': 'lib/messy.dart',
      });
      expect(unread.isError, isTrue);
      expect(
        unread.text,
        contains('Read the file with read_file before formatting'),
      );
      expect(file.readAsStringSync(), original);

      await tools['read_file']!.call({'path': 'lib/messy.dart'});
      file.writeAsStringSync('$original\n// external change\n');
      final stale = await tools['code_format']!.call({
        'path': 'lib/messy.dart',
      });
      expect(stale.isError, isTrue);
      expect(stale.text, contains('File changed since read_file'));
      expect(file.readAsStringSync(), '$original\n// external change\n');

      final missing = await tools['code_format']!.call({
        'path': 'lib/nope.dart',
        'dry_run': true,
      });
      expect(missing.isError, isTrue);
      expect(missing.text, contains('does not exist'));
      final escape = await tools['code_format']!.call({
        'path': '../outside.dart',
        'dry_run': true,
      });
      expect(escape.isError, isTrue);
      expect(escape.text, contains('outside the workspace'));
      final directory = await tools['code_format']!.call({
        'path': 'lib',
        'dry_run': true,
      });
      expect(directory.isError, isTrue);
      expect(directory.text, contains('Not a file'));
      final nonDart = await tools['code_format']!.call({
        'path': 'notes.unknown',
        'dry_run': true,
      });
      expect(nonDart.isError, isTrue);
      expect(
        nonDart.text,
        contains('No language server is configured for ".unknown" files'),
      );
      final badDryRun = await tools['code_format']!.call({
        'path': 'lib/messy.dart',
        'dry_run': 'yes',
      });
      expect(badDryRun.isError, isTrue);
      expect(badDryRun.text, contains('dry_run must be a boolean'));

      final readonly = createReadOnlyWorkspaceTools(root.path);
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_format')),
      );
      expect(tools.keys, contains('code_format'));
      expect(tools['code_format']!.spec.readOnly, isFalse);

      final noDart = _tools(
        root.path,
        dartPath: p.join(root.path, 'missing-dart.exe'),
      );
      final noDartResult = await noDart['code_format']!.call({
        'path': 'lib/messy.dart',
        'dry_run': true,
      });
      expect(noDartResult.isError, isTrue);
      expect(noDartResult.text, contains('Dart executable not found'));
    },
  );

  test('code_format stops a hung language server on timeout', () async {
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
    final timedOut = await tools['code_format']!.call({
      'path': 'lib/messy.dart',
      'dry_run': true,
      'timeout_ms': 1000,
    });
    stopwatch.stop();
    expect(timedOut.isError, isTrue);
    expect(timedOut.text, contains('timed out after 1000ms'));
    expect(stopwatch.elapsedMilliseconds, lessThan(6000));
  }, timeout: const Timeout(Duration(seconds: 30)));
}
