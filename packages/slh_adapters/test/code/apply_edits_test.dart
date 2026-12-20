import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

Directory _workspace() {
  final root = Directory.systemTemp.createTempSync('slh-apply-edits-');
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'lib', 'a.dart'))
      .writeAsStringSync("final alpha = 'old';\nfinal beta = 'two';\n");
  File(p.join(root.path, 'lib', 'b.md'))
      .writeAsStringSync('Hello old world\nold again\n');
  return root;
}

Future<void> _read(Map<String, SlhAgentTool> tools, String path) async {
  final result = await tools['read_file']!.call({'path': path});
  expect(result.isError, isFalse, reason: result.text);
}

void main() {
  test('apply_edits applies ordered multi-file edits atomically and supports restore_file', () async {
    final root = _workspace();
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    await _read(tools, 'lib/a.dart');
    await _read(tools, 'lib/b.md');
    final a = File(p.join(root.path, 'lib', 'a.dart'));
    final b = File(p.join(root.path, 'lib', 'b.md'));

    final result = await tools['apply_edits']!.call({
      'edits': [
        {
          'path': 'lib/a.dart',
          'old_string': "alpha = 'old'",
          'new_string': "alpha = 'mid'",
        },
        {
          'path': 'lib/a.dart',
          'old_string': "alpha = 'mid'",
          'new_string': "alpha = 'new'",
        },
        {
          'path': 'lib/a.dart',
          'old_string': "beta = 'two'",
          'new_string': "beta = 'three'",
        },
        {
          'path': 'lib/b.md',
          'old_string': 'old',
          'new_string': 'new',
          'replace_all': true,
        },
      ],
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(
      result.text,
      contains('Applied 4 edit(s) across 2 file(s) atomically.'),
    );
    expect(result.text, contains('lib/a.dart: 3 edit(s)'));
    expect(result.text, contains('lib/b.md: 1 edit(s)'));
    expect(result.text, contains('read-back verified'));
    expect(result.text.length, lessThanOrEqualTo(12000));
    expect(
      a.readAsStringSync(),
      "final alpha = 'new';\nfinal beta = 'three';\n",
    );
    expect(b.readAsStringSync(), 'Hello new world\nnew again\n');

    // Hashes were updated: edit_file works without another read.
    final editAfter = await tools['edit_file']!.call({
      'path': 'lib/a.dart',
      'old_string': "final alpha = 'new';",
      'new_string': "final alpha = 'again';",
    });
    expect(editAfter.isError, isFalse, reason: editAfter.text);
    expect(a.readAsStringSync(), contains("final alpha = 'again';"));

    // restore_file goes back to the first pre-batch original bytes.
    for (final path in ['lib/a.dart', 'lib/b.md']) {
      final restored = await tools['restore_file']!.call({'path': path});
      expect(restored.isError, isFalse, reason: restored.text);
    }
    expect(a.readAsStringSync(), "final alpha = 'old';\nfinal beta = 'two';\n");
    expect(b.readAsStringSync(), 'Hello old world\nold again\n');
  });

  test(
    'apply_edits fails closed for unread, stale, missing and ambiguous edits',
    () async {
      final root = _workspace();
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final a = File(p.join(root.path, 'lib', 'a.dart'));
      final b = File(p.join(root.path, 'lib', 'b.md'));
      final originalA = a.readAsStringSync();
      final originalB = b.readAsStringSync();
      await _read(tools, 'lib/a.dart');

      final partial = await tools['apply_edits']!.call({
        'edits': [
          {'path': 'lib/a.dart', 'old_string': 'old', 'new_string': 'changed'},
          {'path': 'lib/b.md', 'old_string': 'old', 'new_string': 'changed'},
        ],
      });
      expect(partial.isError, isTrue);
      expect(
        partial.text,
        contains('Read the file with read_file before applying edits'),
      );
      expect(partial.text, contains('lib/b.md'));
      expect(a.readAsStringSync(), originalA);
      expect(b.readAsStringSync(), originalB);

      await _read(tools, 'lib/b.md');
      b.writeAsStringSync('$originalB\n// external\n');
      final stale = await tools['apply_edits']!.call({
        'edits': [
          {'path': 'lib/a.dart', 'old_string': 'old', 'new_string': 'changed'},
          {'path': 'lib/b.md', 'old_string': 'old', 'new_string': 'changed'},
        ],
      });
      expect(stale.isError, isTrue);
      expect(stale.text, contains('File changed since read_file'));
      expect(a.readAsStringSync(), originalA);
      expect(b.readAsStringSync(), '$originalB\n// external\n');

      await _read(tools, 'lib/b.md');
      final ambiguous = await tools['apply_edits']!.call({
        'edits': [
          {'path': 'lib/b.md', 'old_string': 'old', 'new_string': 'x'},
        ],
      });
      expect(ambiguous.isError, isTrue);
      expect(ambiguous.text, contains('occurs 2 times'));
      expect(b.readAsStringSync(), '$originalB\n// external\n');

      final missing = await tools['apply_edits']!.call({
        'edits': [
          {
            'path': 'lib/a.dart',
            'old_string': 'no-such-text',
            'new_string': 'x',
          },
        ],
      });
      expect(missing.isError, isTrue);
      expect(missing.text, contains('old_string not found'));
      expect(a.readAsStringSync(), originalA);

      final secondFails = await tools['apply_edits']!.call({
        'edits': [
          {'path': 'lib/a.dart', 'old_string': 'old', 'new_string': 'first'},
          {
            'path': 'lib/a.dart',
            'old_string': 'no-such-text',
            'new_string': 'x',
          },
        ],
      });
      expect(secondFails.isError, isTrue);
      expect(secondFails.text, contains('old_string not found'));
      expect(a.readAsStringSync(), originalA);
    },
  );

  test('apply_edits validates edits and stays edit-only', () async {
    final root = _workspace();
    addTearDown(() => root.deleteSync(recursive: true));
    final readonly = createReadOnlyWorkspaceTools(root.path);
    expect(
      readonly.map((tool) => tool.spec.name),
      isNot(contains('apply_edits')),
    );
    final tools = _tools(root.path);
    expect(tools.keys, contains('apply_edits'));
    expect(tools['apply_edits']!.spec.readOnly, isFalse);

    final invalid = <Object?>[
      null,
      [],
      42,
      [42],
      [
        {'path': 'lib/a.dart', 'old_string': '', 'new_string': 'x'},
      ],
      [
        {'path': 'lib/a.dart', 'old_string': 'x', 'new_string': 'x'},
      ],
      [
        {
          'path': 'lib/a.dart',
          'old_string': 'x',
          'new_string': 'y',
          'replace_all': 'yes',
        },
      ],
      [
        {'path': 'lib/nope.dart', 'old_string': 'x', 'new_string': 'y'},
      ],
      [
        {'path': 'lib', 'old_string': 'x', 'new_string': 'y'},
      ],
    ];
    for (final edits in invalid) {
      final result = await tools['apply_edits']!.call({'edits': edits});
      expect(result.isError, isTrue, reason: '$edits');
    }
    final tooMany = await tools['apply_edits']!.call({
      'edits': [
        for (var i = 0; i < 51; i++)
          {'path': 'lib/a.dart', 'old_string': 'old', 'new_string': 'new'},
      ],
    });
    expect(tooMany.isError, isTrue);
    expect(tooMany.text, contains('at most 50'));

    final escape = await tools['apply_edits']!.call({
      'edits': [
        {'path': '../outside.txt', 'old_string': 'x', 'new_string': 'y'},
      ],
    });
    expect(escape.isError, isTrue);
    expect(
      File(p.join(root.path, 'lib', 'a.dart')).readAsStringSync(),
      contains("'old'"),
    );
  });
}
