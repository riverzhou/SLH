import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

Directory _workspace() {
  final root = Directory.systemTemp.createTempSync('slh-apply-patch-');
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'lib', 'a.dart')).writeAsStringSync(
    "final alpha = 'old';\nfinal beta = 'two';\nfinal gamma = 'keep';\n",
  );
  File(p.join(root.path, 'lib', 'b.md'))
      .writeAsStringSync('line1\nolda\nline3\nline4\noldb\nline6\n');
  File(p.join(root.path, 'lib', 'noeol_a.txt')).writeAsStringSync('a');
  File(p.join(root.path, 'lib', 'noeol_b.txt')).writeAsStringSync('c');
  File(p.join(root.path, 'lib', 'crlf.dart'))
      .writeAsBytesSync('one\r\ntwo\r\n'.codeUnits);
  File(p.join(root.path, 'lib', 'empty.txt')).writeAsStringSync('');
  return root;
}

Future<void> _read(Map<String, SlhAgentTool> tools, String path) async {
  final result = await tools['read_file']!.call({'path': path});
  expect(result.isError, isFalse, reason: result.text);
}

const _aPatch = '''
diff --git a/lib/a.dart b/lib/a.dart
index 1111111..2222222 100644
--- a/lib/a.dart
+++ b/lib/a.dart
@@ -1,3 +1,3 @@
 final alpha = 'old';
-final beta = 'two';
+final beta = 'three';
 final gamma = 'keep';
''';

const _bPatch = '''
--- a/lib/b.md
+++ b/lib/b.md
@@ -1,3 +1,3 @@
 line1
-olda
+newa
 line3
@@ -4,3 +4,3 @@
 line4
-oldb
+newb
 line6
''';

const _newFilePatch = '''
diff --git a/lib/new.txt b/lib/new.txt
new file mode 100644
index 0000000..1111111
--- /dev/null
+++ b/lib/new.txt
@@ -0,0 +1,2 @@
+hello
+world
''';

const _deleteBPatch = '''
diff --git a/lib/b.md b/lib/b.md
deleted file mode 100644
index 1111111..0000000
--- a/lib/b.md
+++ /dev/null
@@ -1,6 +0,0 @@
-line1
-olda
-line3
-line4
-oldb
-line6
''';

void main() {
  test(
    'apply_patch applies multi-file multi-hunk unified diff atomically',
    () async {
      final root = _workspace();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      await _read(tools, 'lib/a.dart');
      await _read(tools, 'lib/b.md');
      final a = File(p.join(root.path, 'lib', 'a.dart'));
      final b = File(p.join(root.path, 'lib', 'b.md'));

      final result = await tools['apply_patch']!.call({
        'patch': '$_aPatch$_bPatch',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains('Applied unified patch to 2 file(s) atomically (3 hunk(s)):'),
      );
      expect(result.text, contains('lib/a.dart: 1 hunk(s), +1/-1 line(s)'));
      expect(result.text, contains('lib/b.md: 2 hunk(s), +2/-2 line(s)'));
      expect(result.text, contains('read-back verified'));
      expect(result.text.length, lessThanOrEqualTo(12000));
      expect(
        a.readAsStringSync(),
        "final alpha = 'old';\nfinal beta = 'three';\nfinal gamma = 'keep';\n",
      );
      expect(b.readAsStringSync(), 'line1\nnewa\nline3\nline4\nnewb\nline6\n');

      final editAfter = await tools['edit_file']!.call({
        'path': 'lib/a.dart',
        'old_string': "final gamma = 'keep';",
        'new_string': "final gamma = 'changed';",
      });
      expect(editAfter.isError, isFalse, reason: editAfter.text);
      expect(a.readAsStringSync(), contains("final gamma = 'changed';"));

      for (final path in ['lib/a.dart', 'lib/b.md']) {
        final restored = await tools['restore_file']!.call({'path': path});
        expect(restored.isError, isFalse, reason: restored.text);
      }
      expect(
        a.readAsStringSync(),
        "final alpha = 'old';\nfinal beta = 'two';\nfinal gamma = 'keep';\n",
      );
      expect(b.readAsStringSync(), 'line1\nolda\nline3\nline4\noldb\nline6\n');
    },
  );

  test(
    'apply_patch fails closed for unread, stale and mismatched context',
    () async {
      final root = _workspace();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final a = File(p.join(root.path, 'lib', 'a.dart'));
      final b = File(p.join(root.path, 'lib', 'b.md'));
      final originalA = a.readAsStringSync();
      final originalB = b.readAsStringSync();

      final unreadAll = await tools['apply_patch']!.call({
        'patch': '$_aPatch$_bPatch',
      });
      expect(unreadAll.isError, isTrue);
      expect(
        unreadAll.text,
        contains('Read the file with read_file before applying patch'),
      );
      expect(unreadAll.text, contains('lib/a.dart'));
      expect(a.readAsStringSync(), originalA);
      expect(b.readAsStringSync(), originalB);

      await _read(tools, 'lib/a.dart');
      final unreadB = await tools['apply_patch']!.call({
        'patch': '$_aPatch$_bPatch',
      });
      expect(unreadB.isError, isTrue);
      expect(unreadB.text, contains('lib/b.md'));
      expect(a.readAsStringSync(), originalA);
      expect(b.readAsStringSync(), originalB);

      await _read(tools, 'lib/b.md');
      a.writeAsStringSync('$originalA// external\n');
      final stale = await tools['apply_patch']!.call({
        'patch': '$_aPatch$_bPatch',
      });
      expect(stale.isError, isTrue);
      expect(stale.text, contains('File changed since read_file'));
      expect(a.readAsStringSync(), '$originalA// external\n');
      expect(b.readAsStringSync(), originalB);

      final badContext = '''
--- a/lib/b.md
+++ b/lib/b.md
@@ -1,3 +1,3 @@
 line1
-WRONG
+newa
 line3
''';
      final mismatch = await tools['apply_patch']!.call({'patch': badContext});
      expect(mismatch.isError, isTrue);
      expect(mismatch.text, contains('context mismatch'));
      expect(b.readAsStringSync(), originalB);
    },
  );

  test(
    'apply_patch supports no-newline markers, CRLF and empty files',
    () async {
      final root = _workspace();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      for (final path in [
        'lib/noeol_a.txt',
        'lib/noeol_b.txt',
        'lib/crlf.dart',
        'lib/empty.txt',
      ]) {
        await _read(tools, path);
      }
      final a = File(p.join(root.path, 'lib', 'noeol_a.txt'));
      final b = File(p.join(root.path, 'lib', 'noeol_b.txt'));
      final crlf = File(p.join(root.path, 'lib', 'crlf.dart'));
      final empty = File(p.join(root.path, 'lib', 'empty.txt'));

      final noNewlineToNoNewline = await tools['apply_patch']!.call({
        'patch': '''
--- a/lib/noeol_a.txt
+++ b/lib/noeol_a.txt
@@ -1,1 +1,1 @@
-a
\\ No newline at end of file
+b
\\ No newline at end of file
''',
      });
      expect(
        noNewlineToNoNewline.isError,
        isFalse,
        reason: noNewlineToNoNewline.text,
      );
      expect(a.readAsStringSync(), 'b');
      expect(a.readAsBytesSync().last, isNot(10));

      final noNewlineToNewline = await tools['apply_patch']!.call({
        'patch': '''
--- a/lib/noeol_b.txt
+++ b/lib/noeol_b.txt
@@ -1,1 +1,1 @@
-c
\\ No newline at end of file
+d
''',
      });
      expect(
        noNewlineToNewline.isError,
        isFalse,
        reason: noNewlineToNewline.text,
      );
      expect(b.readAsStringSync(), 'd\n');

      final crlfResult = await tools['apply_patch']!.call({
        'patch': '''
--- a/lib/crlf.dart
+++ b/lib/crlf.dart
@@ -1,2 +1,2 @@
 one
-two
+changed
''',
      });
      expect(crlfResult.isError, isFalse, reason: crlfResult.text);
      expect(crlf.readAsStringSync(), 'one\r\nchanged\r\n');

      final emptyResult = await tools['apply_patch']!.call({
        'patch': '''
--- a/lib/empty.txt
+++ b/lib/empty.txt
@@ -0,0 +1,2 @@
+first
+second
''',
      });
      expect(emptyResult.isError, isFalse, reason: emptyResult.text);
      expect(empty.readAsStringSync(), 'first\nsecond\n');
      expect(emptyResult.text, contains('+2/-0 line(s)'));
    },
  );

  test(
    'apply_patch creates and deletes files with restore_file support',
    () async {
      final root = _workspace();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final newFile = File(p.join(root.path, 'lib', 'new.txt'));
      final a = File(p.join(root.path, 'lib', 'a.dart'));
      final b = File(p.join(root.path, 'lib', 'b.md'));

      final created = await tools['apply_patch']!.call({
        'patch': _newFilePatch,
      });
      expect(created.isError, isFalse, reason: created.text);
      expect(created.text, contains('lib/new.txt: new file'));
      expect(created.text, contains('+2/-0 line(s)'));
      expect(created.text, contains('read-back verified'));
      expect(newFile.readAsStringSync(), 'hello\nworld\n');

      final editAfter = await tools['edit_file']!.call({
        'path': 'lib/new.txt',
        'old_string': 'world',
        'new_string': 'there',
      });
      expect(editAfter.isError, isFalse, reason: editAfter.text);
      expect(newFile.readAsStringSync(), 'hello\nthere\n');
      final restoredNew = await tools['restore_file']!.call({
        'path': 'lib/new.txt',
      });
      expect(restoredNew.isError, isFalse, reason: restoredNew.text);
      expect(newFile.existsSync(), isFalse);

      final existingTarget = _newFilePatch.replaceAll(
        'lib/new.txt',
        'lib/a.dart',
      );
      final alreadyExists = await tools['apply_patch']!.call({
        'patch': existingTarget,
      });
      expect(alreadyExists.isError, isTrue);
      expect(alreadyExists.text, contains('already exists'));
      expect(a.readAsStringSync(), contains("alpha = 'old'"));

      final unreadDelete = await tools['apply_patch']!.call({
        'patch': _deleteBPatch,
      });
      expect(unreadDelete.isError, isTrue);
      expect(
        unreadDelete.text,
        contains('Read the file with read_file before applying patch'),
      );
      expect(b.existsSync(), isTrue);

      await _read(tools, 'lib/b.md');
      final originalB = b.readAsStringSync();
      final deleted = await tools['apply_patch']!.call({
        'patch': _deleteBPatch,
      });
      expect(deleted.isError, isFalse, reason: deleted.text);
      expect(deleted.text, contains('lib/b.md: deleted'));
      expect(deleted.text, contains('sha256 '));
      expect(deleted.text, contains('→ deleted'));
      expect(b.existsSync(), isFalse);
      final restoredDeleted = await tools['restore_file']!.call({
        'path': 'lib/b.md',
      });
      expect(restoredDeleted.isError, isFalse, reason: restoredDeleted.text);
      expect(b.readAsStringSync(), originalB);
    },
  );

  test('apply_patch rejects unsupported or malformed patches and is edit-only', () async {
    final root = _workspace();
    addTearDown(() => root.deleteSync(recursive: true));
    final readonly = createReadOnlyWorkspaceTools(root.path);
    expect(
      readonly.map((tool) => tool.spec.name),
      isNot(contains('apply_patch')),
    );
    final tools = _tools(root.path);
    expect(tools.keys, contains('apply_patch'));
    expect(tools['apply_patch']!.spec.readOnly, isFalse);

    final a = File(p.join(root.path, 'lib', 'a.dart'));
    final b = File(p.join(root.path, 'lib', 'b.md'));
    final originalA = a.readAsStringSync();
    final originalB = b.readAsStringSync();
    await _read(tools, 'lib/a.dart');
    await _read(tools, 'lib/b.md');
    final mixed = File(p.join(root.path, 'lib', 'mixed.txt'))
      ..writeAsStringSync('one\ntwo\r\n');
    await _read(tools, 'lib/mixed.txt');
    final mixedBefore = mixed.readAsBytesSync();

    final invalid = <String>[
      '',
      'just some text\nno diff here\n',
      '--- a/lib/a.dart\n+++ b/lib/renamed.dart\n',
      'diff --git a/lib/a.dart b/lib/a.dart\nBinary files a/lib/a.dart and b/lib/a.dart differ\n',
      '--- /dev/null\n+++ /dev/null\n@@ -0,0 +1,1 @@\n+x\n',
      '--- a/lib/a.dart\n+++ b/lib/a.dart\n@@ -1,3 +1,3 @@\n final alpha = \'old\';\n',
      '--- a/../outside.txt\n+++ b/../outside.txt\n@@ -1,1 +1,1 @@\n-x\n+y\n',
      '--- a/lib/a.dart\n+++ b/lib/a.dart\n@@ -1,3 +1,3 @@\n final alpha = \'old\';\n-final beta = \'two\';\n+final beta = \'three\';\n final gamma = \'keep\';\n$_aPatch',
    ];
    for (final patch in invalid) {
      final result = await tools['apply_patch']!.call({'patch': patch});
      expect(result.isError, isTrue, reason: patch);
    }
    expect(a.readAsStringSync(), originalA);
    expect(b.readAsStringSync(), originalB);

    final markerMismatch = '''
--- a/lib/a.dart
+++ b/lib/a.dart
@@ -1,3 +1,3 @@
 final alpha = 'old';
-final beta = 'two';
\\ No newline at end of file
+final beta = 'three';
 final gamma = 'keep';
''';
    final marker = await tools['apply_patch']!.call({'patch': markerMismatch});
    expect(marker.isError, isTrue);
    expect(
      marker.text,
      contains('no-newline marker does not match source EOF'),
    );
    expect(a.readAsStringSync(), originalA);

    final mixedPatch = '''
--- a/lib/mixed.txt
+++ b/lib/mixed.txt
@@ -1,2 +1,2 @@
 one
-two
+changed
''';
    final mixedResult = await tools['apply_patch']!.call({'patch': mixedPatch});
    expect(mixedResult.isError, isTrue);
    expect(
      mixedResult.text,
      contains('Mixed CRLF/LF line endings are not supported'),
    );
    expect(mixed.readAsBytesSync(), mixedBefore);
  });
}
