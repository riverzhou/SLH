import 'dart:convert';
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

      final large = File(p.join(root.path, 'coverage', 'large.info'));
      large.writeAsStringSync(
        'VER:${'x' * (2 * 1024 * 1024 + 100)}\n'
        'SF:lib/big.dart\nDA:1,1\nDA:2,0\nend_of_record\n',
      );
      final largeResult = await tools['coverage_summary']!.call({
        'path': 'coverage/large.info',
      });
      expect(largeResult.isError, isFalse, reason: largeResult.text);
      expect(largeResult.text, contains('files: 1'));
      expect(largeResult.text, contains('line coverage: 1/2 (50.0%)'));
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

      report.writeAsStringSync('x' * (8 * 1024 * 1024 + 1));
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

      final jsonCases = <(String, String)>[
        ('[]', 'top-level JSON value is not an object'),
        ('{"files": {}}', 'contains no files'),
        ('{"files": {"a.py": []}}', 'file "a.py" is not an object'),
        ('{"files": {"a.py": {}}}', 'missing a summary object'),
        (
          '{"files":{"a.py":{"summary":{"num_statements":"x",'
              '"covered_lines":1}}}}',
          'summary.num_statements is invalid',
        ),
        (
          '{"files":{"a.py":{"summary":{"num_statements":1,'
              '"covered_lines":2}}}}',
          'covered_lines exceeds num_statements',
        ),
        (
          '{"files":{"a.py":{"summary":{"num_statements":1,'
              '"covered_lines":1,"num_branches":1,"covered_branches":2}}}}',
          'covered_branches exceeds num_branches',
        ),
        (
          '{"files":{"a.py":{"summary":{"num_statements":1,'
              '"covered_lines":1},"missing_lines":["x"]}}}',
          'missing_lines contains an invalid line number',
        ),
        (
          '{"files":{"a.py":{"summary":{"num_statements":1,'
              '"covered_lines":1},"missing_lines":-1}}}',
          'missing_lines is not a list',
        ),
      ];
      for (final entry in jsonCases) {
        report.writeAsStringSync(entry.$1);
        final result = await tools['coverage_summary']!.call({
          'path': 'coverage/lcov.info',
        });
        expect(result.isError, isTrue, reason: entry.$1);
        expect(result.text, contains('Invalid coverage.py JSON report'));
        expect(result.text, contains(entry.$2));
      }
      report.writeAsStringSync('{not-json');
      final badJson = await tools['coverage_summary']!.call({
        'path': 'coverage/lcov.info',
      });
      expect(badJson.isError, isTrue);
      expect(badJson.text, contains('Invalid JSON coverage report'));
      expect(badJson.text, contains('not valid JSON'));

      final xmlCases = <(String, String)>[
        ('<coverage></coverage>', 'contains no class file records'),
        (
          '<coverage><class><line number="1" hits="1"/></class></coverage>',
          'Cobertura class is missing filename',
        ),
        (
          '<coverage><class filename="a.py">'
              '<line number="0" hits="1"/></class></coverage>',
          'invalid number/hits',
        ),
        (
          '<coverage><class filename="a.py">'
              '<line number="1" hits="-1"/></class></coverage>',
          'invalid number/hits',
        ),
        (
          '<coverage><class filename="a.py">'
              '<line number="1" hits="1" condition-coverage="oops"/>'
              '</class></coverage>',
          'condition-coverage is malformed',
        ),
        (
          '<coverage><class filename="a.py">'
              '<line number="1" hits="1" '
              'condition-coverage="50% (2/1)"/></class></coverage>',
          'condition-coverage counts are invalid',
        ),
        (
          '<coverage><line number="1" hits="1"/></coverage>',
          '<line> appears outside a <class>',
        ),
        (
          '<!DOCTYPE coverage><coverage></coverage>',
          'DTD/DOCTYPE declarations are not supported',
        ),
        ('<other></other>', 'expected <coverage>'),
        (
          '<coverage><class filename="a.py">'
              '<line number="1" hits="1"></class></coverage>',
          'Mismatched XML closing tag',
        ),
        (
          '<coverage><class filename="lib/&bogus;.py">'
              '<line number="1" hits="1"/></class></coverage>',
          'Unknown XML entity reference',
        ),
      ];
      for (final entry in xmlCases) {
        report.writeAsStringSync(entry.$1);
        final result = await tools['coverage_summary']!.call({
          'path': 'coverage/lcov.info',
        });
        expect(result.isError, isTrue, reason: entry.$1);
        expect(result.text, contains('Invalid Cobertura XML report'));
        expect(result.text, contains(entry.$2));
      }

      report.writeAsStringSync(
        '<coverage><class filename="lib/a&amp;b.py">'
        '<line number="1" hits="1"/></class></coverage>',
      );
      final entityOk = await tools['coverage_summary']!.call({
        'path': 'coverage/lcov.info',
      });
      expect(entityOk.isError, isFalse, reason: entityOk.text);
      expect(entityOk.text, contains('lib/a&b.py'));
      expect(entityOk.text, contains('line coverage: 1/1 (100.0%)'));

      report.writeAsStringSync('''<?xml version='1.0'?>
<!-- <coverage><class filename="ignored.py"/></coverage> -->
<?inside ignored? data?>
<coverage>
  <class filename='lib/a.py'>
    <line hits='1' number='1'/>
    <line number='2' hits='0' condition-coverage='50% (0/2)'/>
  </class>
</coverage>
''');
      final xmlEdge = await tools['coverage_summary']!.call({
        'path': 'coverage/lcov.info',
      });
      expect(xmlEdge.isError, isFalse, reason: xmlEdge.text);
      expect(xmlEdge.text, contains('files: 1'));
      expect(
        xmlEdge.text,
        contains(
          '- lib/a.py: lines 1/2 (50.0%), branches 0/2 (0.0%); '
          'uncovered_lines=2',
        ),
      );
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

  test(
    'coverage_summary reads real coverage.py JSON and Cobertura XML reports',
    () async {
      final coverageVersion = Process.runSync('python', [
        '-m',
        'coverage',
        '--version',
      ]);
      if (coverageVersion.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-py-coverage-');
      addTearDown(() => root.deleteSync(recursive: true));
      final source = File(p.join(root.path, 'calc.py'));
      source.writeAsStringSync('''
def add(a, b):
    return a + b

def classify(x):
    if x > 0:
        return "pos"
    return "nonpos"

def unused(x):
    if x:
        return x
    return -x
''');
      File(p.join(root.path, 'test_calc.py')).writeAsStringSync('''
import unittest
from calc import add, classify

class CalcTest(unittest.TestCase):
    def test_add(self):
        self.assertEqual(add(1, 2), 3)

    def test_classify(self):
        self.assertEqual(classify(1), "pos")

if __name__ == "__main__":
    unittest.main()
''');
      final original = source.readAsStringSync();
      final run = Process.runSync('python', [
        '-m',
        'coverage',
        'run',
        '--branch',
        '--source=.',
        '-m',
        'unittest',
        'test_calc.py',
      ], workingDirectory: root.path);
      expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
      final jsonRun = Process.runSync('python', [
        '-m',
        'coverage',
        'json',
        '-o',
        'coverage.json',
      ], workingDirectory: root.path);
      expect(
        jsonRun.exitCode,
        0,
        reason: '${jsonRun.stdout}\n${jsonRun.stderr}',
      );
      final report = File(p.join(root.path, 'coverage.json'));
      expect(report.existsSync(), isTrue);
      final bytesBefore = report.readAsBytesSync();
      final hash = sha256.convert(bytesBefore).toString();
      final tools = _tools(root.path);

      final result = await tools['coverage_summary']!.call({
        'path': 'coverage.json',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains(
          'Python coverage.py JSON summary (read-only; no tests or coverage '
          'command was run):',
        ),
      );
      expect(result.text, contains('report: coverage.json'));
      expect(result.text, contains('report sha256: $hash'));
      expect(result.text, contains('format: coverage.py JSON'));
      expect(result.text, contains('files: '));
      expect(result.text, contains('statement coverage: '));
      expect(result.text, contains('branch coverage: '));
      expect(result.text, contains('calc.py'));
      expect(result.text, contains('statements '));
      expect(result.text, contains('uncovered_lines='));
      expect(result.text, isNot(contains('100.0%')));
      expect(result.text.length, lessThanOrEqualTo(12000));
      expect(source.readAsStringSync(), original);
      expect(report.readAsBytesSync(), bytesBefore);

      final xmlRun = Process.runSync('python', [
        '-m',
        'coverage',
        'xml',
        '-o',
        'coverage.xml',
      ], workingDirectory: root.path);
      expect(xmlRun.exitCode, 0, reason: '${xmlRun.stdout}\n${xmlRun.stderr}');
      final xmlReport = File(p.join(root.path, 'coverage.xml'));
      expect(xmlReport.existsSync(), isTrue);
      final xmlBytesBefore = xmlReport.readAsBytesSync();
      final xmlHash = sha256.convert(xmlBytesBefore).toString();
      final xmlResult = await tools['coverage_summary']!.call({
        'path': 'coverage.xml',
      });
      expect(xmlResult.isError, isFalse, reason: xmlResult.text);
      expect(
        xmlResult.text,
        contains(
          'Cobertura XML coverage summary (read-only; no tests or coverage '
          'command was run):',
        ),
      );
      expect(xmlResult.text, contains('report: coverage.xml'));
      expect(xmlResult.text, contains('report sha256: $xmlHash'));
      expect(xmlResult.text, contains('format: cobertura XML'));
      expect(xmlResult.text, contains('files: '));
      expect(xmlResult.text, contains('line coverage: '));
      expect(xmlResult.text, contains('branch coverage: '));
      expect(xmlResult.text, contains('calc.py'));
      expect(xmlResult.text, contains('lines '));
      expect(xmlResult.text, contains('uncovered_lines='));
      expect(xmlResult.text, isNot(contains('100.0%')));
      expect(xmlResult.text.length, lessThanOrEqualTo(12000));
      expect(source.readAsStringSync(), original);
      expect(xmlReport.readAsBytesSync(), xmlBytesBefore);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('coverage_summary parses Istanbul coverage-final.json and rejects malformed data', () async {
    final root = Directory.systemTemp.createTempSync('slh-istanbul-');
    addTearDown(() => root.deleteSync(recursive: true));
    final report = File(p.join(root.path, 'coverage-final.json'));
    report.writeAsStringSync(
      jsonEncode({
        'lib/good.js': {
          'path': 'lib/good.js',
          'statementMap': {
            '0': {
              'start': {'line': 1, 'column': 0},
              'end': {'line': 1, 'column': 10},
            },
            '1': {
              'start': {'line': 2, 'column': 0},
              'end': {'line': 4, 'column': 1},
            },
            '2': {
              'start': {'line': 6, 'column': 0},
              'end': {'line': 6, 'column': 4},
            },
          },
          's': {'0': 1, '1': 0, '2': 1},
          'branchMap': {
            '0': {
              'type': 'if',
              'locations': [
                {
                  'start': {'line': 2},
                },
                {
                  'start': {'line': 4},
                },
              ],
            },
          },
          'b': {
            '0': [1, 0],
          },
        },
        'lib/partial.js': {
          'statementMap': {
            '0': {
              'start': {'line': 10, 'column': 0},
              'end': {'line': 12, 'column': 1},
            },
            '1': {
              'start': {'line': 14, 'column': 0},
              'end': {'line': 14, 'column': 2},
            },
          },
          's': {'0': 1, '1': 0},
          'branchMap': {
            '0': {
              'type': 'if',
              'locations': <Map<String, Object?>>[{}, {}],
            },
          },
          'b': {
            '0': [0, 0],
          },
        },
        '/outside/generated.js': {
          'statementMap': {
            '0': {
              'start': {'line': 1, 'column': 0},
              'end': {'line': 1, 'column': 1},
            },
          },
          's': {'0': 1},
          'branchMap': <String, Object?>{},
          'b': <String, Object?>{},
        },
      }),
    );
    final bytesBefore = report.readAsBytesSync();
    final hash = sha256.convert(bytesBefore).toString();
    final tools = _tools(root.path);
    final result = await tools['coverage_summary']!.call({
      'path': 'coverage-final.json',
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(
      result.text,
      contains(
        'Istanbul coverage JSON summary (read-only; no tests or coverage '
        'command was run):',
      ),
    );
    expect(result.text, contains('report: coverage-final.json'));
    expect(result.text, contains('report sha256: $hash'));
    expect(result.text, contains('format: istanbul JSON'));
    expect(result.text, contains('files: 3'));
    expect(result.text, contains('line coverage: 6/10 (60.0%)'));
    expect(result.text, contains('branch coverage: 1/4 (25.0%)'));
    expect(
      result.text,
      contains(
        '- lib/good.js: lines 2/5 (40.0%), branches 1/2 (50.0%); '
        'uncovered_lines=2,3,4',
      ),
    );
    expect(
      result.text,
      contains(
        '- lib/partial.js: lines 3/4 (75.0%), branches 0/2 (0.0%); '
        'uncovered_lines=14',
      ),
    );
    expect(
      result.text,
      contains(
        '- generated.js [outside workspace]: lines 1/1 (100.0%), '
        'branches 0/0 (n/a)',
      ),
    );
    expect(result.text.length, lessThanOrEqualTo(12000));
    expect(report.readAsBytesSync(), bytesBefore);

    final cases = <(String, String)>[
      ('{"a.js":{"statementMap":[],"s":{}}}', 'statementMap is not an object'),
      ('{"a.js":{"statementMap":{},"s":[]}}', 's is not an object'),
      (
        '{"a.js":{"statementMap":{"0":{"start":[],'
            '"end":{"line":2}}},"s":{"0":1}}}',
        'start/end must be objects',
      ),
      (
        '{"a.js":{"statementMap":{"0":{"start":{},'
            '"end":{"line":2}}},"s":{"0":1}}}',
        'invalid line bounds',
      ),
      (
        '{"a.js":{"statementMap":{"0":{"start":{"line":2},'
            '"end":{"line":1}}},"s":{"0":1}}}',
        'invalid line bounds',
      ),
      (
        '{"a.js":{"statementMap":{"0":{"start":{"line":1},'
            '"end":{"line":1}}},"s":{"0":-1}}}',
        'invalid hit count',
      ),
      (
        '{"a.js":{"statementMap":{},"s":{},"branchMap":{},'
            '"b":[]}}',
        'b is not an object',
      ),
      (
        '{"a.js":{"statementMap":{},"s":{},"branchMap":{"0":{}},'
            '"b":{}}}',
        'branch 0 counts are missing/not a list',
      ),
      (
        '{"a.js":{"statementMap":{},"s":{},"branchMap":{"0":{}},'
            '"b":{"0":[-1]}}}',
        'branch 0 has an invalid hit count',
      ),
    ];
    for (final entry in cases) {
      report.writeAsStringSync(entry.$1);
      final bad = await tools['coverage_summary']!.call({
        'path': 'coverage-final.json',
      });
      expect(bad.isError, isTrue, reason: entry.$1);
      expect(bad.text, contains('Invalid Istanbul coverage JSON report'));
      expect(bad.text, contains(entry.$2));
    }
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('coverage_summary accepts UTF-8 BOM on every supported report format', () async {
    final root = Directory.systemTemp.createTempSync('slh-coverage-bom-');
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    final cases = <(String, String, String)>[
      (
        'lcov.info',
        '\ufeffTN:unit\nSF:lib/a.dart\nDA:1,1\nend_of_record\n',
        'LCOV coverage summary',
      ),
      (
        'coverage.out',
        '\ufeffmode: set\nlib/a.go:1.1,2.2 1 1\n',
        'Go coverage summary',
      ),
      (
        'coverage.json',
        '\ufeff${jsonEncode(<String, Object?>{
          'files': <String, Object?>{
            'a.py': <String, Object?>{
              'summary': <String, Object?>{'num_statements': 1, 'covered_lines': 1},
              'missing_lines': <int>[],
            },
          },
        })}',
        'Python coverage.py JSON summary',
      ),
      (
        'coverage-final.json',
        '\ufeff${jsonEncode(<String, Object?>{
          'a.js': <String, Object?>{
            'statementMap': <String, Object?>{
              '0': <String, Object?>{
                'start': <String, Object?>{'line': 1},
                'end': <String, Object?>{'line': 1},
              },
            },
            's': <String, Object?>{'0': 1},
            'branchMap': <String, Object?>{},
            'b': <String, Object?>{},
          },
        })}',
        'Istanbul coverage JSON summary',
      ),
      (
        'coverage.xml',
        '\ufeff<?xml version="1.0"?><coverage>'
            '<class filename="a.py"><line number="1" hits="1"/></class>'
            '</coverage>',
        'Cobertura XML coverage summary',
      ),
      (
        'jacoco.xml',
        '\ufeff<?xml version="1.0"?>'
            '<!DOCTYPE report PUBLIC "-//JACOCO//DTD Report 1.1//EN" '
            '"report.dtd"><report name="bom"><package name="p">'
            '<sourcefile name="A.java"><line nr="1" mi="0" ci="1" '
            'mb="0" cb="0"/></sourcefile></package></report>',
        'JaCoCo XML coverage summary',
      ),
      (
        'clover.xml',
        '\ufeff<?xml version="1.0"?><coverage generated="1">'
            '<project timestamp="1"><file name="a.php">'
            '<line num="1" type="stmt" count="1"/>'
            '<metrics conditionals="0" coveredconditionals="0"/>'
            '</file></project></coverage>',
        'Clover XML coverage summary',
      ),
    ];
    for (final entry in cases) {
      final file = File(p.join(root.path, entry.$1));
      file.writeAsStringSync(entry.$2);
      final bytesBefore = file.readAsBytesSync();
      final result = await tools['coverage_summary']!.call({'path': entry.$1});
      expect(result.isError, isFalse, reason: '${entry.$1}: ${result.text}');
      expect(result.text, contains(entry.$3));
      expect(file.readAsBytesSync(), bytesBefore);
    }
  });

  test('coverage_summary applies max_files and bounded output to JaCoCo and Clover', () async {
    final root = Directory.systemTemp.createTempSync('slh-xml-coverage-bound-');
    addTearDown(() => root.deleteSync(recursive: true));
    final tools = _tools(root.path);
    final reports = <String, String>{
      'jacoco.xml':
          '<report><package name="z"><sourcefile name="Worst.java">'
          '<line nr="1" mi="1" ci="0" mb="0" cb="0"/>'
          '</sourcefile></package><package name="a">'
          '<sourcefile name="Middle.java">'
          '<line nr="1" mi="0" ci="1" mb="0" cb="0"/>'
          '<line nr="2" mi="1" ci="0" mb="0" cb="0"/>'
          '</sourcefile></package><package name="b">'
          '<sourcefile name="Best.java">'
          '<line nr="1" mi="0" ci="1" mb="0" cb="0"/>'
          '<line nr="2" mi="0" ci="1" mb="0" cb="0"/>'
          '</sourcefile></package></report>',
      'clover.xml':
          '<coverage><project><file name="z/Worst.php">'
          '<line num="1" type="stmt" count="0"/>'
          '<metrics conditionals="0" coveredconditionals="0"/></file>'
          '<file name="a/Middle.php">'
          '<line num="1" type="stmt" count="1"/>'
          '<line num="2" type="stmt" count="0"/>'
          '<metrics conditionals="0" coveredconditionals="0"/></file>'
          '<file name="b/Best.php">'
          '<line num="1" type="stmt" count="1"/>'
          '<line num="2" type="stmt" count="2"/>'
          '<metrics conditionals="0" coveredconditionals="0"/></file>'
          '</project></coverage>',
    };
    for (final entry in reports.entries) {
      final report = File(p.join(root.path, entry.key))
        ..writeAsStringSync(entry.value);
      final bytesBefore = report.readAsBytesSync();
      final result = await tools['coverage_summary']!.call({
        'path': entry.key,
        'max_files': 2,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('files: 3'));
      expect(result.text, contains('showing 2 of 3:'));
      expect(result.text, contains('Truncated: file budget 2 reached'));
      expect(result.text, contains('Summary: 2 shown of 3 coverage files'));
      expect(result.text, isNot(contains('b/Best.')));
      expect(result.text.length, lessThanOrEqualTo(12000));
      expect(report.readAsBytesSync(), bytesBefore);
    }
  });

  test(
    'coverage_summary reads JaCoCo XML line and branch counters read-only',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-jacoco-');
      addTearDown(() => root.deleteSync(recursive: true));
      final report = File(p.join(root.path, 'coverage', 'jacoco.xml'))
        ..createSync(recursive: true);
      report.writeAsStringSync(
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<!DOCTYPE report PUBLIC "-//JACOCO//DTD Report 1.1//EN" "report.dtd">
<report name="demo">
  <package name="com/example">
    <class name="com/example/Foo" sourcefilename="Foo.java">
      <counter type="LINE" missed="1" covered="2"/>
    </class>
    <sourcefile name="Foo.java">
      <line nr="3" mi="0" ci="2" mb="0" cb="0"/>
      <line nr="4" mi="0" ci="2" mb="1" cb="1"/>
      <line nr="5" mi="2" ci="0" mb="0" cb="0"/>
      <counter type="LINE" missed="1" covered="2"/>
      <counter type="BRANCH" missed="1" covered="1"/>
    </sourcefile>
  </package>
  <package name="">
    <sourcefile name="Root.java">
      <line nr="1" mi="1" ci="0" mb="0" cb="0"/>
    </sourcefile>
  </package>
  <counter type="LINE" missed="2" covered="2"/>
  <counter type="BRANCH" missed="1" covered="1"/>
</report>
''',
      );
      final bytesBefore = report.readAsBytesSync();
      final hash = sha256.convert(bytesBefore).toString();
      final tools = _tools(root.path);
      final result = await tools['coverage_summary']!.call({
        'path': 'coverage/jacoco.xml',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains(
          'JaCoCo XML coverage summary (read-only; no tests or coverage '
          'command was run):',
        ),
      );
      expect(result.text, contains('report: coverage/jacoco.xml'));
      expect(result.text, contains('report sha256: $hash'));
      expect(result.text, contains('format: jacoco XML'));
      expect(result.text, contains('files: 2'));
      expect(result.text, contains('line coverage: 2/4 (50.0%)'));
      expect(result.text, contains('branch coverage: 1/2 (50.0%)'));
      expect(
        result.text,
        contains(
          '- Root.java: lines 0/1 (0.0%), branches 0/0 (n/a); '
          'uncovered_lines=1',
        ),
      );
      expect(
        result.text,
        contains(
          '- com/example/Foo.java: lines 2/3 (66.7%), branches 1/2 (50.0%); '
          'uncovered_lines=5',
        ),
      );
      expect(
        result.text,
        contains('Summary: 2 shown of 2 coverage files (max_files 20).'),
      );
      expect(result.text.length, lessThanOrEqualTo(12000));
      expect(report.readAsBytesSync(), bytesBefore);
    },
  );

  test(
    'coverage_summary rejects malformed JaCoCo XML without opening sources',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-jacoco-bad-');
      addTearDown(() => root.deleteSync(recursive: true));
      final report = File(p.join(root.path, 'jacoco.xml'));
      final tools = _tools(root.path);
      final cases = <(String, String)>[
        (
          '<!DOCTYPE coverage><report name="bad"></report>',
          'Invalid JaCoCo DOCTYPE',
        ),
        (
          '<report name="bad"><package name="p">'
              '<line nr="1" mi="0" ci="1"/></package></report>',
          '<line> appears outside a <sourcefile>',
        ),
        (
          '<report><package name="p"><sourcefile name="A.java">'
              '<line nr="1" mi="-1" ci="1"/>'
              '</sourcefile></package></report>',
          'invalid nr/ci/mi',
        ),
        (
          '<report><package name="p"><sourcefile name="A.java">'
              '<line nr="1" mi="0" ci="1" mb="-1" cb="0"/>'
              '</sourcefile></package></report>',
          'invalid cb/mb',
        ),
        (
          '<report><package name="p"><sourcefile name="A.java">'
              '<line nr="1" mi="0" ci="1"/></package></report>',
          'Mismatched XML closing tag',
        ),
        (
          '<report><package name="p">'
              '<sourcefile name="lib/&bogus;.java"></sourcefile>'
              '</package></report>',
          'Unknown XML entity reference',
        ),
      ];
      for (final entry in cases) {
        report.writeAsStringSync(entry.$1);
        final result = await tools['coverage_summary']!.call({
          'path': 'jacoco.xml',
        });
        expect(result.isError, isTrue, reason: entry.$1);
        expect(result.text, contains('Invalid JaCoCo XML report'));
        expect(result.text, contains(entry.$2));
      }
    },
  );

  test(
    'coverage_summary routes XML reports by real root element, not comments',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-coverage-root-');
      addTearDown(() => root.deleteSync(recursive: true));
      final tools = _tools(root.path);
      final cobertura = File(p.join(root.path, 'coverage.xml'))
        ..writeAsStringSync(
          '<?xml version="1.0"?>\n'
          '<!-- decoy <report name="not-the-root"></report> -->\n'
          '<coverage><class filename="lib/a.py">'
          '<line number="1" hits="1"/></class></coverage>\n',
        );
      final cobResult = await tools['coverage_summary']!.call({
        'path': 'coverage.xml',
      });
      expect(cobResult.isError, isFalse, reason: cobResult.text);
      expect(cobResult.text, contains('Cobertura XML coverage summary'));
      expect(cobResult.text, contains('format: cobertura XML'));
      expect(cobResult.text, isNot(contains('Invalid JaCoCo')));
      expect(cobResult.text, contains('lib/a.py'));

      final jacoco = File(p.join(root.path, 'jacoco.xml'))
        ..writeAsStringSync(
          '\ufeff<?xml version="1.0" encoding="UTF-8"?>\n'
          '<!DOCTYPE report PUBLIC "-//JACOCO//DTD Report 1.1//EN" "report.dtd">\n'
          '<!-- <coverage><class filename="decoy.py"/></coverage> -->\n'
          '<report name="with-bom"><package name="p">'
          '<sourcefile name="A.java"><line nr="1" mi="0" ci="1" mb="0" cb="0"/>'
          '</sourcefile></package></report>\n',
        );
      final jacocoResult = await tools['coverage_summary']!.call({
        'path': 'jacoco.xml',
      });
      expect(jacocoResult.isError, isFalse, reason: jacocoResult.text);
      expect(jacocoResult.text, contains('JaCoCo XML coverage summary'));
      expect(jacocoResult.text, contains('format: jacoco XML'));
      expect(jacocoResult.text, contains('files: 1'));
      expect(jacocoResult.text, contains('- p/A.java: lines 1/1 (100.0%)'));
      expect(jacocoResult.text, isNot(contains('Invalid Cobertura')));
      expect(cobertura.readAsStringSync(), contains('decoy <report'));
      expect(jacoco.readAsStringSync(), contains('decoy.py'));
    },
  );

  test(
    'coverage_summary reads Clover XML statement lines and file metrics',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-clover-');
      addTearDown(() => root.deleteSync(recursive: true));
      final report = File(p.join(root.path, 'clover.xml'))
        ..writeAsStringSync('''<?xml version="1.0" encoding="UTF-8"?>
<coverage generated="1700000000">
  <!-- decoy <report name="not-root"/> -->
  <project timestamp="1700000000" name="demo">
    <file name="src/Foo.php">
      <class name="Foo" namespace="App">
        <metrics complexity="2" methods="2" coveredmethods="1" conditionals="2"
          coveredconditionals="1" statements="3" coveredstatements="2"/>
      </class>
      <line num="10" type="method" name="run" visibility="public" count="1"/>
      <line num="12" type="stmt" count="1"/>
      <line num="14" type="stmt" count="0"/>
      <line num="16" type="stmt" count="1"/>
      <metrics loc="20" ncloc="16" classes="1" methods="2" coveredmethods="1"
        conditionals="2" coveredconditionals="1" statements="3"
        coveredstatements="2"/>
    </file>
    <package name="App\\Sub">
      <file name="src/Sub/Bar.php">
        <line num="3" type="stmt" count="0"/>
        <metrics conditionals="0" coveredconditionals="0" statements="1"
          coveredstatements="0"/>
      </file>
    </package>
    <metrics files="2" statements="4" coveredstatements="2" conditionals="2"
      coveredconditionals="1"/>
  </project>
</coverage>
''');
      final bytesBefore = report.readAsBytesSync();
      final hash = sha256.convert(bytesBefore).toString();
      final result = await _tools(
        root.path,
      )['coverage_summary']!.call({'path': 'clover.xml'});
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains(
          'Clover XML coverage summary (read-only; no tests or coverage '
          'command was run):',
        ),
      );
      expect(result.text, contains('report: clover.xml'));
      expect(result.text, contains('report sha256: $hash'));
      expect(result.text, contains('format: clover XML'));
      expect(result.text, contains('files: 2'));
      expect(result.text, contains('line coverage: 2/4 (50.0%)'));
      expect(result.text, contains('branch coverage: 1/2 (50.0%)'));
      expect(
        result.text,
        contains(
          '- src/Sub/Bar.php: lines 0/1 (0.0%), branches 0/0 (n/a); '
          'uncovered_lines=3',
        ),
      );
      expect(
        result.text,
        contains(
          '- src/Foo.php: lines 2/3 (66.7%), branches 1/2 (50.0%); '
          'uncovered_lines=14',
        ),
      );
      expect(
        result.text,
        contains('Summary: 2 shown of 2 coverage files (max_files 20).'),
      );
      expect(report.readAsBytesSync(), bytesBefore);
    },
  );

  test(
    'coverage_summary rejects malformed Clover XML without opening sources',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-clover-bad-');
      addTearDown(() => root.deleteSync(recursive: true));
      final report = File(p.join(root.path, 'clover.xml'));
      final tools = _tools(root.path);
      final cases = <(String, String)>[
        (
          '<coverage><project><file name="A.php">'
              '<line num="1" type="stmt" count="-1"/>'
              '</file></project></coverage>',
          'invalid num/count',
        ),
        (
          '<coverage><project><file name="A.php">'
              '<line num="1" type="unknown" count="1"/>'
              '</file></project></coverage>',
          'unknown type',
        ),
        (
          '<coverage><project><file name="A.php">'
              '<line num="1" type="stmt" count="1"/>'
              '<metrics conditionals="0" coveredconditionals="1"/>'
              '</file></project></coverage>',
          'invalid conditionals/coveredconditionals',
        ),
      ];
      for (final entry in cases) {
        report.writeAsStringSync(entry.$1);
        final result = await tools['coverage_summary']!.call({
          'path': 'clover.xml',
        });
        expect(result.isError, isTrue, reason: entry.$1);
        expect(result.text, contains('Invalid Clover XML report'));
        expect(result.text, contains(entry.$2));
      }
    },
  );

  test('coverage_summary reads a real JaCoCo 0.8.13 CLI XML report', () async {
    final fixture = File('test/fixtures/jacoco_0_8_13_calculator.xml');
    expect(fixture.existsSync(), isTrue, reason: fixture.path);
    final fixtureBytes = fixture.readAsBytesSync();
    final root = Directory.systemTemp.createTempSync('slh-jacoco-real-');
    addTearDown(() => root.deleteSync(recursive: true));
    final report = File(p.join(root.path, 'jacoco.xml'))
      ..writeAsBytesSync(fixtureBytes);
    final hash = sha256.convert(fixtureBytes).toString();
    final result = await _tools(
      root.path,
    )['coverage_summary']!.call({'path': 'jacoco.xml'});
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('JaCoCo XML coverage summary'));
    expect(result.text, contains('report sha256: $hash'));
    expect(result.text, contains('format: jacoco XML'));
    expect(result.text, contains('files: 1'));
    expect(result.text, contains('line coverage: 7/9 (77.8%)'));
    expect(result.text, contains('branch coverage: 3/4 (75.0%)'));
    expect(
      result.text,
      contains(
        '- com/example/Calculator.java: lines 7/9 (77.8%), '
        'branches 3/4 (75.0%); uncovered_lines=3,11',
      ),
    );
    expect(report.readAsBytesSync(), fixtureBytes);
  });
}
