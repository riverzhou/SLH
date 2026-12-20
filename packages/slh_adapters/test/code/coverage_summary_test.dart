import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

void main() {
  test(
    'coverage_summary parses LCOV records, dedupes and stays read-only',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-lcov-valid-');
      addTearDown(() => root.deleteSync(recursive: true));
      Directory(p.join(root.path, 'coverage')).createSync();
      final report = File(p.join(root.path, 'coverage', 'lcov.info'));
      report.writeAsStringSync('''
TN:unit
SF:lib/a.dart
DA:1,1
DA:2,0
DA:3,2
BRDA:2,0,0,1
BRDA:2,0,1,-
BRDA:3,0,0,-
FN:1,run
FNDA:1,run
end_of_record
SF:lib/b.dart
DA:1,1
BRDA:1,0,0,0
end_of_record
SF:lib/full.dart
DA:1,1
end_of_record
SF:lib/a.dart
DA:2,0
DA:3,1
BRDA:2,0,0,0
BRDA:2,0,1,2
end_of_record
SF:/outside/generated.dart
DA:1,0
end_of_record
SF:${p.join(root.path, 'lib', 'abs.dart').replaceAll('\\', '/')}
DA:1,1
end_of_record
''');
      final bytesBefore = report.readAsBytesSync();
      final hash = sha256.convert(bytesBefore).toString();
      final tools = _tools(root.path);
      expect(tools.keys, contains('coverage_summary'));
      expect(tools['coverage_summary']!.spec.readOnly, isTrue);
      final readonly = createReadOnlyWorkspaceTools(root.path)
          .map((tool) => tool.spec.name)
          .toSet();
      expect(readonly, isNot(contains('coverage_summary')));

      final result = await tools['coverage_summary']!.call({
        'path': 'coverage/lcov.info',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains(
          'LCOV coverage summary (read-only; no tests or coverage command was '
          'run):',
        ),
      );
      expect(result.text, contains('report: coverage/lcov.info'));
      expect(result.text, contains('report sha256: $hash'));
      expect(result.text, contains('files: 5'));
      expect(result.text, contains('line coverage: 5/7 (71.4%)'));
      expect(result.text, contains('branch coverage: 2/4 (50.0%)'));
      expect(
        result.text,
        contains(
          '- generated.dart [outside workspace]: lines 0/1 (0.0%), '
          'branches 0/0 (n/a); uncovered_lines=1',
        ),
      );
      expect(
        result.text,
        contains(
          '- lib/a.dart: lines 2/3 (66.7%), branches 2/3 (66.7%); '
          'uncovered_lines=2',
        ),
      );
      expect(
        result.text,
        contains('- lib/full.dart: lines 1/1 (100.0%), branches 0/0 (n/a)'),
      );
      expect(
        result.text,
        contains('- lib/abs.dart: lines 1/1 (100.0%), branches 0/0 (n/a)'),
      );
      expect(result.text, isNot(contains('FN:')));
      expect(result.text, isNot(contains(root.path)));
      expect(result.text.length, lessThanOrEqualTo(12000));

      final bounded = await tools['coverage_summary']!.call({
        'path': 'coverage/lcov.info',
        'max_files': 2,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(bounded.text, contains('showing 2 of 5:'));
      expect(bounded.text, contains('- generated.dart [outside workspace]'));
      expect(bounded.text, contains('- lib/a.dart'));
      expect(bounded.text, isNot(contains('- lib/b.dart')));
      expect(bounded.text, contains('Truncated: file budget 2 reached'));
      expect(bounded.text, contains('Summary: 2 shown of 5 coverage files'));

      expect(report.readAsBytesSync(), bytesBefore);
      expect(
        root
            .listSync(recursive: true)
            .whereType<File>()
            .map((file) => p.relative(file.path, from: root.path))
            .toList(),
        ['coverage${p.separator}lcov.info'],
      );
    },
  );

  test(
    'coverage_summary rejects missing, unsafe, malformed and oversized reports',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-lcov-bad-');
      addTearDown(() => root.deleteSync(recursive: true));
      Directory(p.join(root.path, 'coverage')).createSync();
      final report = File(p.join(root.path, 'coverage', 'lcov.info'));
      final tools = _tools(root.path);

      final noPath = await tools['coverage_summary']!.call({});
      expect(noPath.isError, isTrue);
      expect(noPath.text, contains('path is required'));
      final missing = await tools['coverage_summary']!.call({
        'path': 'coverage/missing.info',
      });
      expect(missing.isError, isTrue);
      expect(missing.text, contains('does not exist'));
      final directory = await tools['coverage_summary']!.call({
        'path': 'coverage',
      });
      expect(directory.isError, isTrue);
      expect(directory.text, contains('Not a file'));
      final escape = await tools['coverage_summary']!.call({
        'path': '../outside.info',
      });
      expect(escape.isError, isTrue);
      expect(escape.text, contains('outside the workspace'));

      final cases = <(String, String)>[
        ('TN:unit\n', 'contains no SF file records'),
        ('DA:1,1\n', 'DA record appears before any SF record'),
        ('SF:lib/a.dart\nDA:0,1\nend_of_record\n', 'invalid line/hits'),
        (
          'SF:lib/a.dart\nDA:1,1\nBRDA:1,0,0,oops\nend_of_record\n',
          'invalid taken count',
        ),
        (
          'SF:lib/a.dart\nDA:1,1\nBRDA:1,0\nend_of_record\n',
          'BRDA record is malformed',
        ),
      ];
      for (final entry in cases) {
        report.writeAsStringSync(entry.$1);
        final result = await tools['coverage_summary']!.call({
          'path': 'coverage/lcov.info',
        });
        expect(result.isError, isTrue, reason: entry.$1);
        expect(result.text, contains('Invalid LCOV report'));
        expect(result.text, contains(entry.$2));
      }

      report.writeAsBytesSync([0xff, 0xfe, 0xfd]);
      final badUtf8 = await tools['coverage_summary']!.call({
        'path': 'coverage/lcov.info',
      });
      expect(badUtf8.isError, isTrue);
      expect(badUtf8.text, contains('not valid UTF-8'));

      report.writeAsStringSync('x' * (2 * 1024 * 1024 + 1));
      final tooLarge = await tools['coverage_summary']!.call({
        'path': 'coverage/lcov.info',
      });
      expect(tooLarge.isError, isTrue);
      expect(tooLarge.text, contains('too large'));

      final goCases = <(String, String)>[
        ('mode: weird\nlib/a.go:1.1,2.2 1 1\n', 'must start with "mode: set"'),
        ('mode: set\n', 'contains no blocks'),
        ('mode: set\nnot-a-block\n', 'block is malformed'),
        (
          'mode: set\nlib/a.go:0.1,2.2 1 1\n',
          'invalid bounds/statements/count',
        ),
        (
          'mode: set\nlib/a.go:3.1,2.2 1 1\n',
          'invalid bounds/statements/count',
        ),
        ('mode: set\nlib/a.go:1.1,2.2 1 -1\n', 'block is malformed'),
      ];
      for (final entry in goCases) {
        report.writeAsStringSync(entry.$1);
        final result = await tools['coverage_summary']!.call({
          'path': 'coverage/lcov.info',
        });
        expect(result.isError, isTrue, reason: entry.$1);
        expect(result.text, contains('Invalid Go coverage profile'));
        expect(result.text, contains(entry.$2));
      }
    },
  );

  test(
    'coverage_summary reads a real go test coverprofile as statements',
    () async {
      final goVersion = Process.runSync('go', ['version']);
      if (goVersion.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-go-coverprofile-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(p.join(root.path, 'go.mod')).writeAsStringSync('''
module example.com/slhcoverage

go 1.23
''');
      final source = File(p.join(root.path, 'calc.go'));
      source.writeAsStringSync('''
package slhcoverage

func Add(a, b int) int { return a + b }

func Unused(x int) int {
	if x > 0 {
		return x
	}
	return -x
}
''');
      File(p.join(root.path, 'calc_test.go')).writeAsStringSync('''
package slhcoverage

import "testing"

func TestAdd(t *testing.T) {
	if Add(1, 2) != 3 {
		t.Fatal("unexpected sum")
	}
}
''');
      final original = source.readAsStringSync();
      final test = Process.runSync('go', [
        'test',
        '-coverprofile=coverage.out',
        './...',
      ], workingDirectory: root.path);
      expect(test.exitCode, 0, reason: '${test.stdout}\n${test.stderr}');
      final report = File(p.join(root.path, 'coverage.out'));
      expect(report.existsSync(), isTrue);
      final bytesBefore = report.readAsBytesSync();
      final hash = sha256.convert(bytesBefore).toString();
      final tools = _tools(root.path);

      final result = await tools['coverage_summary']!.call({
        'path': 'coverage.out',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains(
          'Go coverage summary (read-only; no tests or coverage command was '
          'run):',
        ),
      );
      expect(result.text, contains('report: coverage.out'));
      expect(result.text, contains('report sha256: $hash'));
      expect(result.text, contains('format: go coverprofile (mode: set)'));
      expect(result.text, contains('files: 1'));
      expect(result.text, contains('statement coverage: '));
      expect(result.text, contains('calc.go'));
      expect(result.text, contains('statements '));
      expect(result.text, contains('uncovered_blocks='));
      expect(result.text, isNot(contains('100.0%')));
      expect(result.text.length, lessThanOrEqualTo(12000));
      expect(source.readAsStringSync(), original);
      expect(report.readAsBytesSync(), bytesBefore);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );
}
