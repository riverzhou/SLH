import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_adapters/src/code/test_failure_parser.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(
  String root, {
  Map<String, String>? environment,
}) => {
  for (final tool in createCodingWorkspaceTools(root, environment: environment))
    tool.spec.name: tool,
};

bool _hasCommand(String bash, String command) =>
    Process.runSync(bash, [
      '--noprofile',
      '--norc',
      '-c',
      'command -v $command >/dev/null 2>&1',
    ]).exitCode ==
    0;

Map<String, Object?> _evidence(String text) {
  final match = RegExp(r'^evidence: (.+)$', multiLine: true).firstMatch(text);
  expect(match, isNotNull, reason: text);
  final file = File(match!.group(1)!.trim());
  expect(file.existsSync(), isTrue, reason: file.path);
  return jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
}

void main() {
  test('parses structured failures for built-in test runners', () {
    const dartSample = r'''
00:00 +0: loading test\failure_test.dart
00:00 +0: test\failure_test.dart: adds numbers
00:00 +1: test\failure_test.dart: adds wrong
00:00 +1 -1: test\failure_test.dart: adds wrong [E]
  Expected: <3>
    Actual: <2>
  test\failure_test.dart 9:5  main.<fn>
00:00 +1 -1: Some tests failed.
''';
    final dart = parseTestFailureSummary(
      checkId: 'dart-test',
      checkKind: 'test',
      output: dartSample,
    )!;
    expect(dart.framework, 'dart-test');
    expect(dart.failedTests, contains(r'test\failure_test.dart: adds wrong'));
    expect(dart.failedCount, 1);
    expect(dart.passedCount, 1);
    final dartPass = parseTestFailureSummary(
      checkId: 'dart-test',
      checkKind: 'test',
      output: '00:00 +2: All tests passed!\n',
    )!;
    expect(dartPass.failedTests, isEmpty);
    expect(dartPass.failedCount, 0);
    expect(dartPass.passedCount, 2);

    const pytestSample = r'''
.F                                                                       [100%]
=================================== FAILURES ===================================
__________________________________ test_fail __________________________________
test_math.py:6: AssertionError
=========================== short test summary info ===========================
FAILED test_math.py::test_fail - assert (1 + 1) == 3
1 failed, 1 passed in 0.02s
''';
    final pytestResult = parseTestFailureSummary(
      checkId: 'python-pytest',
      checkKind: 'test',
      output: pytestSample,
    )!;
    expect(pytestResult.framework, 'pytest');
    expect(pytestResult.failedTests, [
      'test_math.py::test_fail - assert (1 + 1) == 3',
    ]);
    expect(pytestResult.failedCount, 1);
    expect(pytestResult.passedCount, 1);
    expect(pytestResult.skippedCount, 0);

    const goSample = r'''
--- FAIL: TestWrong (0.00s)
    math_test.go:13: intentional failure
FAIL
FAIL	lh32probe	0.006s
FAIL
''';
    final goResult = parseTestFailureSummary(
      checkId: 'go-test',
      checkKind: 'test',
      output: goSample,
    )!;
    expect(goResult.framework, 'go-test');
    expect(goResult.failedTests, ['TestWrong']);
    expect(goResult.failedCount, 1);
    expect(goResult.passedCount, isNull);

    const cargoSample = r'''
running 2 tests
. 1/2
tests::adds_wrong --- FAILED

failures:
    tests::adds_wrong

test result: FAILED. 1 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
''';
    final cargoResult = parseTestFailureSummary(
      checkId: 'rust-test',
      checkKind: 'test',
      output: cargoSample,
    )!;
    expect(cargoResult.framework, 'cargo-test');
    expect(cargoResult.failedTests, ['tests::adds_wrong']);
    expect(cargoResult.failedCount, 1);
    expect(cargoResult.passedCount, 1);
    expect(cargoResult.skippedCount, 0);
    final cargoVerbose = parseTestFailureSummary(
      checkId: 'rust-test',
      checkKind: 'test',
      output: '''
test tests::adds_wrong ... FAILED
test result: FAILED. 1 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
''',
    )!;
    expect(cargoVerbose.failedTests, ['tests::adds_wrong']);
    expect(cargoVerbose.failedCount, 1);

    const jestSample = r'''
FAIL probe_jest/math.test.js
  √ adds numbers (1 ms)
  × adds wrong (1 ms)

  ● adds wrong

Test Suites: 1 failed, 1 total
Tests:       1 failed, 1 passed, 2 total
Snapshots:   0 total
Time:        0.219 s
''';
    final jestResult = parseTestFailureSummary(
      checkId: 'node-test',
      checkKind: 'test',
      output: jestSample,
    )!;
    expect(jestResult.framework, 'jest');
    expect(jestResult.failedTests, ['adds wrong']);
    expect(jestResult.failedCount, 1);
    expect(jestResult.passedCount, 1);
    expect(jestResult.skippedCount, 0);

    const vitestSample = r'''
 ❯ probe_vitest/math.test.js (2 tests | 1 failed) 5ms
   ❯ math (2)
     ✓ adds numbers 1ms
     × adds wrong 3ms

 FAIL  probe_vitest/math.test.js > math > adds wrong
AssertionError: expected 2 to be 3 // Object.is equality

 Test Files  1 failed (1)
      Tests  1 failed | 1 passed (2)
   Start at  23:06:44
   Duration  108ms
''';
    final vitestResult = parseTestFailureSummary(
      checkId: 'node-test-unit',
      checkKind: 'test:unit',
      output: vitestSample,
    )!;
    expect(vitestResult.framework, 'vitest');
    expect(vitestResult.failedTests, [
      'probe_vitest/math.test.js > math > adds wrong',
    ]);
    expect(vitestResult.failedCount, 1);
    expect(vitestResult.passedCount, 1);
    expect(vitestResult.skippedCount, 0);

    const nodeSample = '''
✔ adds numbers (0.6345ms)
✖ adds wrong (0.6446ms)
ℹ tests 2
ℹ suites 0
ℹ pass 1
ℹ fail 1
ℹ cancelled 0
ℹ skipped 0
ℹ todo 0
ℹ duration_ms 47.0203

✖ failing tests:

test at math.test.js:8:1
✖ adds wrong (0.6446ms)
  AssertionError [ERR_ASSERTION]: Expected values to be strictly equal:
''';
    final nodeResult = parseTestFailureSummary(
      checkId: 'node-test',
      checkKind: 'test',
      output: nodeSample,
    )!;
    expect(nodeResult.framework, 'node-test');
    expect(nodeResult.failedTests, ['adds wrong']);
    expect(nodeResult.failedCount, 1);
    expect(nodeResult.passedCount, 1);
    expect(nodeResult.skippedCount, 0);
    final nodeTap = parseTestFailureSummary(
      checkId: 'node-tests',
      checkKind: 'tests',
      output: '''
TAP version 13
not ok 1 - adds wrong
# tests 2
# pass 1
# fail 1
''',
    )!;
    expect(nodeTap.framework, 'node-test');
    expect(nodeTap.failedTests, ['adds wrong']);
    expect(nodeTap.failedCount, 1);
    expect(nodeTap.passedCount, 1);

    const dotnetEnglish = r'''
[xUnit.net 00:00:00.08]     SlhProbe.UnitTest1.AddsWrong [FAIL]
  Failed SlhProbe.UnitTest1.AddsWrong [3 ms]
  Error Message:
   Assert.Equal() Failure: Values differ
Expected: 3
Actual:   2

Failed!  - Failed:     1, Passed:     1, Skipped:     0, Total:     2, Duration: 16 ms - SlhProbe.dll (net11.0)
''';
    final dotnetEn = parseTestFailureSummary(
      checkId: 'dotnet-test',
      checkKind: 'test',
      output: dotnetEnglish,
    )!;
    expect(dotnetEn.framework, 'dotnet-test');
    expect(dotnetEn.failedTests, ['SlhProbe.UnitTest1.AddsWrong']);
    expect(dotnetEn.failedCount, 1);
    expect(dotnetEn.passedCount, 1);
    expect(dotnetEn.skippedCount, 0);

    const dotnetChinese = r'''
[xUnit.net 00:00:00.08]     SlhProbe.UnitTest1.AddsWrong [FAIL]
  失败 SlhProbe.UnitTest1.AddsWrong [3 ms]
  错误消息:
   Assert.Equal() Failure: Values differ
Expected: 3
Actual:   2

失败!  - 失败:     1，通过:     1，已跳过:     0，总计:     2，持续时间: 17 ms - SlhProbe.dll (net11.0)
''';
    final dotnetZh = parseTestFailureSummary(
      checkId: 'dotnet-test',
      checkKind: 'test',
      output: dotnetChinese,
    )!;
    expect(dotnetZh.framework, 'dotnet-test');
    expect(dotnetZh.failedTests, ['SlhProbe.UnitTest1.AddsWrong']);
    expect(dotnetZh.failedCount, 1);
    expect(dotnetZh.passedCount, 1);
    expect(dotnetZh.skippedCount, 0);
    final dotnetPass = parseTestFailureSummary(
      checkId: 'dotnet-test',
      checkKind: 'test',
      output:
          'Passed!  - Failed:     0, Passed:     2, Skipped:     0, '
          'Total:     2, Duration: 12 ms - SlhProbe.dll (net11.0)\n',
    )!;
    expect(dotnetPass.failedTests, isEmpty);
    expect(dotnetPass.failedCount, 0);
    expect(dotnetPass.passedCount, 2);
    expect(dotnetPass.skippedCount, 0);
    expect(
      parseTestFailureSummary(
        checkId: 'dotnet-test',
        checkKind: 'test',
        output: 'error MSB1003: Specify a project or solution file.',
      ),
      isNull,
    );

    const mavenFailed = r'''
[ERROR] Tests run: 1, Failures: 1, Errors: 0, Skipped: 0, Time elapsed: 0.023 s <<< FAILURE! -- in demo.MathTest
[ERROR] demo.MathTest.addsWrong -- Time elapsed: 0.011 s <<< FAILURE!
org.opentest4j.AssertionFailedError: expected: <3> but was: <2>

[ERROR] Failures:
[ERROR]   MathTest.addsWrong:15 expected: <3> but was: <2>
[ERROR] Tests run: 1, Failures: 1, Errors: 0, Skipped: 0
[ERROR] Failed to execute goal org.apache.maven.plugins:maven-surefire-plugin:3.5.3:test
''';
    final maven = parseTestFailureSummary(
      checkId: 'maven-test',
      checkKind: 'test',
      output: mavenFailed,
    )!;
    expect(maven.framework, 'maven-test');
    expect(maven.failedTests, ['demo.MathTest.addsWrong']);
    expect(maven.failedCount, 1);
    expect(maven.passedCount, 0);
    expect(maven.skippedCount, 0);
    final mavenBoth = parseTestFailureSummary(
      checkId: 'maven-test',
      checkKind: 'test',
      output: '''
[ERROR] demo.MathTest.addsWrong -- Time elapsed: 0.003 s <<< FAILURE!
[ERROR] Tests run: 2, Failures: 1, Errors: 0, Skipped: 0
''',
    )!;
    expect(mavenBoth.failedCount, 1);
    expect(mavenBoth.passedCount, 1);
    expect(mavenBoth.skippedCount, 0);
    expect(
      parseTestFailureSummary(
        checkId: 'maven-test',
        checkKind: 'test',
        output: 'WARNING: A terminally deprecated method in sun.misc.Unsafe has been called\n',
      ),
      isNull,
    );

    const gradleFailed = r'''
> Task :testClasses UP-TO-DATE
> Task :test FAILED

MathTest > addsWrong() FAILED
    org.opentest4j.AssertionFailedError at MathTest.java:15

1 test completed, 1 failed

BUILD FAILED in 2s
''';
    final gradle = parseTestFailureSummary(
      checkId: 'gradle-test',
      checkKind: 'test',
      output: gradleFailed,
    )!;
    expect(gradle.framework, 'gradle-test');
    expect(gradle.failedTests, ['MathTest.addsWrong']);
    expect(gradle.failedCount, 1);
    expect(gradle.passedCount, 0);
    expect(gradle.skippedCount, 0);
    final gradleBoth = parseTestFailureSummary(
      checkId: 'gradle-test',
      checkKind: 'test',
      output: '''
MathTest > addsWrong() FAILED
2 tests completed, 1 failed
''',
    )!;
    expect(gradleBoth.failedCount, 1);
    expect(gradleBoth.passedCount, 1);
    expect(gradleBoth.skippedCount, 0);
    expect(
      parseTestFailureSummary(
        checkId: 'gradle-test',
        checkKind: 'test',
        output: 'BUILD SUCCESSFUL in 2s\n2 actionable tasks: 1 executed\n',
      ),
      isNull,
    );

    const ctestPass = r'''
Test project D:/work/cpp/build
    Start 1: adds_ok
1/1 Test #1: adds_ok ..........................   Passed    0.01 sec

100% tests passed, 0 tests failed out of 1

Total Test time (real) =   0.01 sec
''';
    final ctestGood = parseTestFailureSummary(
      checkId: 'ctest-test',
      checkKind: 'test',
      output: ctestPass,
    )!;
    expect(ctestGood.framework, 'ctest-test');
    expect(ctestGood.failedTests, isEmpty);
    expect(ctestGood.failedCount, 0);
    expect(ctestGood.passedCount, 1);
    expect(ctestGood.skippedCount, 0);

    const ctestFailed = r'''
Test project D:/work/cpp/build
    Start 2: adds_wrong
1/1 Test #2: adds_wrong .......................***Failed    0.01 sec

0% tests passed, 1 tests failed out of 1

Total Test time (real) =   0.01 sec

The following tests FAILED:
	  2 - adds_wrong (Failed)
Errors while running CTest
''';
    final ctest = parseTestFailureSummary(
      checkId: 'ctest-test',
      checkKind: 'test',
      output: ctestFailed,
    )!;
    expect(ctest.framework, 'ctest-test');
    expect(ctest.failedTests, ['adds_wrong']);
    expect(ctest.failedCount, 1);
    expect(ctest.passedCount, 0);
    expect(ctest.skippedCount, 0);
    final ctestMixed = parseTestFailureSummary(
      checkId: 'ctest-test',
      checkKind: 'test',
      output: '''
1/2 Test #1: adds_ok ..........................   Passed    0.01 sec
2/2 Test #2: adds_wrong .......................***Failed    0.01 sec
50% tests passed, 1 tests failed out of 2
The following tests FAILED:
   2 - adds_wrong (Failed)
''',
    )!;
    expect(ctestMixed.failedCount, 1);
    expect(ctestMixed.passedCount, 1);
    expect(ctestMixed.skippedCount, 0);
    expect(
      parseTestFailureSummary(
        checkId: 'ctest-test',
        checkKind: 'test',
        output: 'CMake Error: no build tree found\n',
      ),
      isNull,
    );

    expect(
      parseTestFailureSummary(
        checkId: 'dart-test',
        checkKind: 'analyze',
        output: dartSample,
      ),
      isNull,
    );
    expect(
      parseTestFailureSummary(
        checkId: 'node-test',
        checkKind: 'test',
        output: 'something failed',
      ),
      isNull,
    );
    expect(
      parseTestFailureSummary(
        checkId: 'go-test',
        checkKind: 'test',
        output: 'build failed before tests ran',
      ),
      isNull,
    );
  });

  test('run_check records structured summaries from real pytest, Go, Cargo and Node failures', () async {
    final bash = resolveBashExecutable();
    if (bash == null) return;
    var ran = 0;
    final root = Directory.systemTemp.createTempSync('slh-test-summary-');
    addTearDown(() => root.deleteSync(recursive: true));

    if (_hasCommand(bash, 'python')) {
      final dir = Directory(p.join(root.path, 'py'))..createSync();
      File(p.join(dir.path, 'pytest.ini')).writeAsStringSync('[pytest]\n');
      File(p.join(dir.path, 'test_math.py')).writeAsStringSync('''
def test_ok():
    assert 1 + 1 == 2


def test_fail():
    assert 1 + 1 == 3
''');
      final result = await _tools(
        dir.path,
      )['run_check']!.call({'check_id': 'python-pytest', 'timeout_ms': 30000});
      expect(result.isError, isTrue, reason: result.text);
      expect(
        result.text,
        contains('test_summary: pytest failed=1 passed=1 skipped=0'),
      );
      expect(result.text, contains('failed_tests: test_math.py::test_fail'));
      final json = _evidence(result.text);
      final summary = (json['test_summary']! as Map).cast<String, Object?>();
      expect(summary['framework'], 'pytest');
      expect(summary['failed'], 1);
      expect(summary['passed'], 1);
      ran++;
    }

    if (_hasCommand(bash, 'go')) {
      final dir = Directory(p.join(root.path, 'go'))..createSync();
      File(p.join(dir.path, 'go.mod'))
          .writeAsStringSync('module lh32probe\n\ngo 1.20\n');
      File(p.join(dir.path, 'math_test.go')).writeAsStringSync('''
package lh32probe

import "testing"

func TestOK(t *testing.T) {
	if 1+1 != 2 {
		t.Fatal("bad arithmetic")
	}
}

func TestWrong(t *testing.T) {
	if 1+1 != 3 {
		t.Fatal("intentional failure")
	}
}
''');
      final result = await _tools(
        dir.path,
      )['run_check']!.call({'check_id': 'go-test', 'timeout_ms': 60000});
      expect(result.isError, isTrue, reason: result.text);
      expect(
        result.text,
        contains(
          'test_summary: go-test failed=1 passed=unknown skipped=unknown',
        ),
      );
      expect(result.text, contains('failed_tests: TestWrong'));
      final json = _evidence(result.text);
      final summary = (json['test_summary']! as Map).cast<String, Object?>();
      expect(summary['framework'], 'go-test');
      expect(summary['failed'], 1);
      expect((summary['failed_tests']! as List).cast<String>(), ['TestWrong']);
      ran++;
    }

    if (_hasCommand(bash, 'cargo')) {
      final dir = Directory(p.join(root.path, 'rs'))..createSync();
      Directory(p.join(dir.path, 'src')).createSync();
      File(p.join(dir.path, 'Cargo.toml')).writeAsStringSync('''
[package]
name = "lh32_probe"
version = "0.1.0"
edition = "2021"
''');
      File(p.join(dir.path, 'src', 'lib.rs')).writeAsStringSync('''
#[cfg(test)]
mod tests {
    #[test]
    fn adds_ok() {
        assert_eq!(1 + 1, 2);
    }

    #[test]
    fn adds_wrong() {
        assert_eq!(1 + 1, 3);
    }
}
''');
      final result = await _tools(
        dir.path,
      )['run_check']!.call({'check_id': 'rust-test', 'timeout_ms': 120000});
      expect(result.isError, isTrue, reason: result.text);
      expect(
        result.text,
        contains('test_summary: cargo-test failed=1 passed=1 skipped=0'),
      );
      expect(result.text, contains('failed_tests: tests::adds_wrong'));
      final json = _evidence(result.text);
      final summary = (json['test_summary']! as Map).cast<String, Object?>();
      expect(summary['framework'], 'cargo-test');
      expect(summary['failed'], 1);
      expect(summary['passed'], 1);
      expect((summary['failed_tests']! as List).cast<String>(), [
        'tests::adds_wrong',
      ]);
      ran++;
    }

    if (_hasCommand(bash, 'node') && _hasCommand(bash, 'npm')) {
      final dir = Directory(p.join(root.path, 'node'))..createSync();
      File(p.join(dir.path, 'package.json')).writeAsStringSync(
        jsonEncode({
          'scripts': {'test': 'node --test'},
        }),
      );
      File(p.join(dir.path, 'math.test.js')).writeAsStringSync(r'''
const test = require('node:test');
const assert = require('node:assert/strict');

test('adds numbers', () => {
  assert.equal(1 + 1, 2);
});

test('adds wrong', () => {
  assert.equal(1 + 1, 3);
});
''');
      final result = await _tools(
        dir.path,
      )['run_check']!.call({'check_id': 'node-test', 'timeout_ms': 60000});
      expect(result.isError, isTrue, reason: result.text);
      expect(
        result.text,
        contains('test_summary: node-test failed=1 passed=1 skipped=0'),
      );
      expect(result.text, contains('failed_tests: adds wrong'));
      final json = _evidence(result.text);
      final summary = (json['test_summary']! as Map).cast<String, Object?>();
      expect(summary['framework'], 'node-test');
      expect(summary['failed'], 1);
      expect(summary['passed'], 1);
      expect((summary['failed_tests']! as List).cast<String>(), ['adds wrong']);
      ran++;
    }

    expect(ran, greaterThan(0), reason: 'No supported test runner available.');
  }, timeout: const Timeout(Duration(seconds: 180)));

  test(
    'run_check preserves per-attempt logs and summaries across a flaky retry',
    () async {
      final bash = resolveBashExecutable();
      if (bash == null || !_hasCommand(bash, 'python')) return;
      final root = Directory.systemTemp.createTempSync('slh-flaky-summary-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(p.join(root.path, 'pytest.ini')).writeAsStringSync('[pytest]\n');
      File(p.join(root.path, 'test_flaky.py')).writeAsStringSync('''
from pathlib import Path


def test_flaky():
    marker = Path(__file__).with_name('seen.txt')
    if not marker.exists():
        marker.write_text('seen')
        assert False, 'first run fails'
''');
      final result = await _tools(root.path)['run_check']!.call({
        'check_id': 'python-pytest',
        'attempts': 2,
        'timeout_ms': 30000,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('check python-pytest [test] — PASS'));
      expect(result.text, contains('attempts: 1: exit=1, 2: exit=0'));
      expect(
        result.text,
        contains(
          'flaky: true (passed on attempt 2 after 1 failing attempt(s); '
          'per-attempt evidence retained)',
        ),
      );
      expect(
        result.text,
        contains('attempt 1 test_summary: pytest failed=1 passed=0 skipped=0'),
      );
      expect(
        result.text,
        contains('attempt 1 failed_tests: test_flaky.py::test_flaky'),
      );
      expect(
        result.text,
        contains('attempt 2 test_summary: pytest failed=0 passed=1 skipped=0'),
      );
      expect(result.text, contains('test_summary: pytest failed=0 passed=1'));

      final json = _evidence(result.text);
      expect(json['passed'], isTrue);
      expect(json['flaky'], isTrue);
      final attempts = (json['attempts']! as List).cast<Map<String, Object?>>();
      expect(attempts, hasLength(2));
      expect(attempts[0]['exit_code'], 1);
      expect(attempts[1]['exit_code'], 0);
      final firstSummary = (attempts[0]['test_summary']! as Map)
          .cast<String, Object?>();
      expect(firstSummary['framework'], 'pytest');
      expect(firstSummary['failed'], 1);
      expect(firstSummary['passed'], 0);
      expect(
        (firstSummary['failed_tests']! as List).cast<String>(),
        anyElement(contains('test_flaky.py::test_flaky')),
      );
      final secondSummary = (attempts[1]['test_summary']! as Map)
          .cast<String, Object?>();
      expect(secondSummary['failed'], 0);
      expect(secondSummary['passed'], 1);
      final firstLog = File(attempts[0]['stdout_log']! as String);
      final secondLog = File(attempts[1]['stdout_log']! as String);
      expect(firstLog.existsSync(), isTrue);
      expect(secondLog.existsSync(), isTrue);
      expect(firstLog.readAsStringSync(), contains('first run fails'));
      expect(secondLog.readAsStringSync(), contains('1 passed'));
      expect(firstLog.path, isNot(secondLog.path));
      expect(File(json['stdout_log']! as String).existsSync(), isTrue);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('parses JUnit XML testcase summaries without executing the report', () {
    const report = '''
<?xml version="1.0" encoding="UTF-8"?>
<testsuites>
  <testsuite name="math" tests="4" failures="1" errors="1" skipped="1">
    <testcase classname="math" name="adds wrong">
      <failure message="expected 3">Expected 3 but got 2</failure>
    </testcase>
    <testcase classname="math" name="raises"><error/></testcase>
    <testcase classname="math" name="skip &amp; go"><skipped/></testcase>
    <testcase classname="math" name="adds right"/>
  </testsuite>
</testsuites>
''';
    final summary = parseJUnitXmlSummary(report)!;
    expect(summary.framework, 'junit-xml');
    expect(summary.failedCount, 2);
    expect(summary.passedCount, 1);
    expect(summary.skippedCount, 1);
    expect(summary.failedTests, ['math::adds wrong', 'math::raises']);
    expect(parseJUnitXmlSummary('<testsuite tests="0"></testsuite>'), isNull);
    expect(parseJUnitXmlSummary('not xml'), isNull);
    expect(
      () => parseJUnitXmlSummary('<!DOCTYPE foo><testsuite/>'),
      throwsFormatException,
    );
  });

  test(
    'run_check reads an explicit JUnit XML report after the final attempt',
    () async {
      final bash = resolveBashExecutable();
      if (bash == null) return;
      final root = Directory.systemTemp.createTempSync('slh-junit-report-');
      addTearDown(() => root.deleteSync(recursive: true));
      const report =
          '<testsuite name="math" tests="3" failures="1" errors="0" '
          'skipped="1">'
          '<testcase classname="math" name="adds wrong">'
          '<failure message="expected 3">Expected 3 but got 2</failure>'
          '</testcase>'
          '<testcase classname="math" name="skipped"><skipped/></testcase>'
          '<testcase classname="math" name="works"/>'
          '</testsuite>';
      final command = "printf '%s' '$report' > junit.xml; exit 1";
      final tools = _tools(
        root.path,
        environment: {
          'SLH_PROJECT_CHECKS': jsonEncode({
            'checks': [
              {'id': 'junit-check', 'kind': 'test', 'command': command},
              {'id': 'passing-check', 'kind': 'test', 'command': 'exit 0'},
            ],
          }),
        },
      );
      final result = await tools['run_check']!.call({
        'check_id': 'junit-check',
        'junit_xml_path': 'junit.xml',
      });
      expect(result.isError, isTrue, reason: result.text);
      expect(
        result.text,
        contains('test_summary: junit-xml failed=1 passed=1 skipped=1'),
      );
      expect(result.text, contains('failed_tests: math::adds wrong'));
      expect(
        result.text,
        contains('junit_xml: junit.xml (source: explicit JUnit report)'),
      );
      final evidence = _evidence(result.text);
      final summary = (evidence['test_summary']! as Map)
          .cast<String, Object?>();
      expect(summary['framework'], 'junit-xml');
      expect(summary['failed'], 1);
      expect(summary['passed'], 1);
      expect(summary['skipped'], 1);
      expect(evidence['test_summary_source'], 'junit_xml');
      expect(evidence['junit_xml_path'], 'junit.xml');

      final missing = await tools['run_check']!.call({
        'check_id': 'passing-check',
        'junit_xml_path': 'missing.xml',
      });
      expect(missing.isError, isFalse, reason: missing.text);
      expect(missing.text, contains('junit_xml: unavailable'));
      final missingEvidence = _evidence(missing.text);
      expect(missingEvidence.containsKey('test_summary_source'), isFalse);
      expect(missingEvidence['junit_xml_error'], isA<String>());
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('run_check JUnit XML path boundaries do not read outside or invent summaries', () async {
    if (resolveBashExecutable() == null) return;
    final base = Directory.systemTemp.createTempSync('slh-junit-boundary-');
    addTearDown(() => base.deleteSync(recursive: true));
    final workspace = Directory(p.join(base.path, 'workspace'))
      ..createSync(recursive: true);
    final outside = File(p.join(base.path, 'outside.xml'))
      ..writeAsStringSync(
        '<testsuite><testcase classname="secret" name="outside"/></testsuite>',
      );
    File(p.join(workspace.path, 'malformed.xml'))
        .writeAsStringSync('<testsuite><testcase name="broken">');
    File(p.join(workspace.path, 'large.xml')).writeAsStringSync(
      String.fromCharCodes(List.filled(maxJUnitXmlReportBytes + 1, 0x78)),
    );
    File(p.join(workspace.path, 'bom.xml')).writeAsStringSync(
      '\ufeff<testsuite><testcase classname="c" name="ok"/></testsuite>',
    );
    final tools = _tools(
      workspace.path,
      environment: {
        'SLH_PROJECT_CHECKS': jsonEncode({
          'checks': [
            {'id': 'exit-check', 'kind': 'test', 'command': 'exit 0'},
          ],
        }),
      },
    );

    final traversal = await tools['run_check']!.call({
      'check_id': 'exit-check',
      'junit_xml_path': '../outside.xml',
    });
    expect(traversal.isError, isFalse, reason: traversal.text);
    expect(traversal.text, contains('junit_xml: unavailable'));
    expect(traversal.text, isNot(contains('secret')));
    expect(traversal.text, isNot(contains('test_summary:')));
    final traversalEvidence = _evidence(traversal.text);
    expect(
      traversalEvidence['junit_xml_error'],
      contains('outside the workspace'),
    );
    expect(traversalEvidence.containsKey('test_summary_source'), isFalse);
    expect(outside.readAsStringSync(), contains('secret'));

    final large = await tools['run_check']!.call({
      'check_id': 'exit-check',
      'junit_xml_path': 'large.xml',
    });
    expect(large.isError, isFalse, reason: large.text);
    expect(large.text, contains('JUnit XML report is too large'));
    final largeEvidence = _evidence(large.text);
    expect(largeEvidence['junit_xml_error'], contains('too large'));
    expect(largeEvidence.containsKey('test_summary_source'), isFalse);

    final malformed = await tools['run_check']!.call({
      'check_id': 'exit-check',
      'junit_xml_path': 'malformed.xml',
    });
    expect(malformed.isError, isFalse, reason: malformed.text);
    expect(malformed.text, contains('Invalid JUnit XML report'));
    final malformedEvidence = _evidence(malformed.text);
    expect(malformedEvidence.containsKey('test_summary_source'), isFalse);
    expect(malformedEvidence.containsKey('test_summary'), isFalse);

    final bom = await tools['run_check']!.call({
      'check_id': 'exit-check',
      'junit_xml_path': 'bom.xml',
    });
    expect(bom.isError, isFalse, reason: bom.text);
    expect(
      bom.text,
      contains('test_summary: junit-xml failed=0 passed=1 skipped=0'),
    );
    final bomEvidence = _evidence(bom.text);
    expect(bomEvidence['test_summary_source'], 'junit_xml');
    expect(bomEvidence['junit_xml_path'], 'bom.xml');
    expect(bomEvidence['test_summary'], isA<Map<String, Object?>>());
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'run_check reads a real pytest 9.1 JUnit XML fixture read-only',
    () async {
      if (resolveBashExecutable() == null) return;
      final fixture = File('test/fixtures/pytest_9_1_1_junit_sample.xml');
      expect(fixture.existsSync(), isTrue, reason: fixture.path);
      final fixtureBytes = fixture.readAsBytesSync();
      final root = Directory.systemTemp.createTempSync('slh-pytest-junit-');
      addTearDown(() => root.deleteSync(recursive: true));
      final report = File(p.join(root.path, 'pytest-junit.xml'))
        ..writeAsBytesSync(fixtureBytes);
      final tools = _tools(
        root.path,
        environment: {
          'SLH_PROJECT_CHECKS': jsonEncode({
            'checks': [
              {'id': 'exit-check', 'kind': 'test', 'command': 'exit 0'},
            ],
          }),
        },
      );
      final result = await tools['run_check']!.call({
        'check_id': 'exit-check',
        'junit_xml_path': 'pytest-junit.xml',
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains('test_summary: junit-xml failed=1 passed=1 skipped=1'),
      );
      expect(result.text, contains('failed_tests:'));
      expect(result.text, contains('test_sample::test_fails'));
      expect(
        result.text,
        contains('junit_xml: pytest-junit.xml (source: explicit JUnit report)'),
      );
      final evidence = _evidence(result.text);
      expect(evidence['test_summary_source'], 'junit_xml');
      expect(evidence['junit_xml_path'], 'pytest-junit.xml');
      final summary = (evidence['test_summary']! as Map)
          .cast<String, Object?>();
      expect(summary['framework'], 'junit-xml');
      expect(summary['failed'], 1);
      expect(summary['passed'], 1);
      expect(summary['skipped'], 1);
      expect(summary['failed_tests'], contains('test_sample::test_fails'));
      expect(report.readAsBytesSync(), orderedEquals(fixtureBytes));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );
}
