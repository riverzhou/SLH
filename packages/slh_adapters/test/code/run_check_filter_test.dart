import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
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
  test(
    'run_check test_filter narrows pytest and safely quotes filter input',
    () async {
      final bash = resolveBashExecutable();
      if (bash == null || !_hasCommand(bash, 'python')) return;
      final root = Directory.systemTemp.createTempSync('slh-filter-py-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(p.join(root.path, 'pytest.ini')).writeAsStringSync('[pytest]\n');
      File(p.join(root.path, 'test_math.py')).writeAsStringSync('''
def test_ok():
    assert 1 + 1 == 2


def test_fail():
    assert 1 + 1 == 3
''');
      final tools = _tools(root.path);
      final invalidType = await tools['run_check']!.call({
        'check_id': 'python-pytest',
        'test_filter': 42,
      });
      expect(invalidType.isError, isTrue);
      expect(
        invalidType.text,
        contains('test_filter must be a non-empty string'),
      );
      final blank = await tools['run_check']!.call({
        'check_id': 'python-pytest',
        'test_filter': '   ',
      });
      expect(blank.isError, isTrue);
      expect(blank.text, contains('test_filter must be non-empty'));
      final control = await tools['run_check']!.call({
        'check_id': 'python-pytest',
        'test_filter': 'test_ok\ninjected',
      });
      expect(control.isError, isTrue);
      expect(
        control.text,
        contains('test_filter must not contain control characters'),
      );

      final pass = await tools['run_check']!.call({
        'check_id': 'python-pytest',
        'test_filter': 'test_ok',
        'timeout_ms': 30000,
      });
      expect(pass.isError, isFalse, reason: pass.text);
      expect(pass.text, contains('check python-pytest [test] — PASS'));
      expect(pass.text, contains("command: python -m pytest -q -k 'test_ok'"));
      expect(pass.text, contains('test_filter: test_ok'));
      expect(
        pass.text,
        contains('test_summary: pytest failed=0 passed=1 skipped=0'),
      );
      final passJson = _evidence(pass.text);
      expect(passJson['executed_command'], "python -m pytest -q -k 'test_ok'");
      expect(passJson['test_filter'], 'test_ok');
      expect(passJson['passed'], isTrue);

      final fail = await tools['run_check']!.call({
        'check_id': 'python-pytest',
        'test_filter': 'test_fail',
        'timeout_ms': 30000,
      });
      expect(fail.isError, isTrue, reason: fail.text);
      expect(fail.text, contains('test_filter: test_fail'));
      expect(fail.text, contains('failed_tests: test_math.py::test_fail'));
      final failJson = _evidence(fail.text);
      expect(failJson['test_filter'], 'test_fail');
      expect(failJson['passed'], isFalse);

      final pwned = File(p.join(root.path, 'pwned.txt'));
      final injection = await tools['run_check']!.call({
        'check_id': 'python-pytest',
        'test_filter': "test_ok' ; echo PWNED > pwned.txt ; echo '",
        'timeout_ms': 30000,
      });
      expect(injection.text, contains('test_filter: '), reason: injection.text);
      expect(pwned.existsSync(), isFalse);

      File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
        'name: slh_filter_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
      );
      final unsupported = await tools['run_check']!.call({
        'check_id': 'dart-analyze',
        'test_filter': 'anything',
      });
      expect(unsupported.isError, isTrue);
      expect(
        unsupported.text,
        contains('test_filter is only supported for built-in'),
      );
      expect(unsupported.text, contains('dart-analyze is not supported'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('run_check test_filter narrows Go and Cargo tests', () async {
    final bash = resolveBashExecutable();
    if (bash == null) return;
    var ran = 0;
    final root = Directory.systemTemp.createTempSync('slh-filter-multi-');
    addTearDown(() => root.deleteSync(recursive: true));

    if (_hasCommand(bash, 'go')) {
      final dir = Directory(p.join(root.path, 'go'))..createSync();
      File(p.join(dir.path, 'go.mod'))
          .writeAsStringSync('module lh34probe\n\ngo 1.20\n');
      File(p.join(dir.path, 'math_test.go')).writeAsStringSync('''
package lh34probe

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
      final tools = _tools(dir.path);
      final pass = await tools['run_check']!.call({
        'check_id': 'go-test',
        'test_filter': '^TestOK\$',
        'timeout_ms': 60000,
      });
      expect(pass.isError, isFalse, reason: pass.text);
      expect(pass.text, contains("command: go test -run '^TestOK\$' ./..."));
      expect(pass.text, contains('test_filter: ^TestOK\$'));
      final passJson = _evidence(pass.text);
      expect(passJson['passed'], isTrue);
      expect(passJson['executed_command'], "go test -run '^TestOK\$' ./...");
      expect(passJson['test_filter'], '^TestOK\$');

      final fail = await tools['run_check']!.call({
        'check_id': 'go-test',
        'test_filter': 'TestWrong',
        'timeout_ms': 60000,
      });
      expect(fail.isError, isTrue, reason: fail.text);
      expect(fail.text, contains('failed_tests: TestWrong'));
      final failJson = _evidence(fail.text);
      expect(failJson['test_filter'], 'TestWrong');
      expect(failJson['passed'], isFalse);
      ran++;
    }

    if (_hasCommand(bash, 'cargo')) {
      final dir = Directory(p.join(root.path, 'rs'))..createSync();
      Directory(p.join(dir.path, 'src')).createSync();
      File(p.join(dir.path, 'Cargo.toml')).writeAsStringSync('''
[package]
name = "lh34_probe"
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
      final tools = _tools(dir.path);
      final pass = await tools['run_check']!.call({
        'check_id': 'rust-test',
        'test_filter': 'adds_ok',
        'timeout_ms': 120000,
      });
      expect(pass.isError, isFalse, reason: pass.text);
      expect(pass.text, contains('test_filter: adds_ok'));
      expect(
        pass.text,
        contains('test_summary: cargo-test failed=0 passed=1 skipped=0'),
      );
      final passJson = _evidence(pass.text);
      expect(passJson['executed_command'], "cargo test --quiet 'adds_ok'");
      expect(passJson['test_filter'], 'adds_ok');
      expect(passJson['passed'], isTrue);

      final fail = await tools['run_check']!.call({
        'check_id': 'rust-test',
        'test_filter': 'adds_wrong',
        'timeout_ms': 120000,
      });
      expect(fail.isError, isTrue, reason: fail.text);
      expect(fail.text, contains('failed_tests: tests::adds_wrong'));
      final failJson = _evidence(fail.text);
      expect(failJson['test_filter'], 'adds_wrong');
      expect(failJson['passed'], isFalse);
      ran++;
    }

    expect(ran, greaterThan(0), reason: 'No supported test runner available.');
  }, timeout: const Timeout(Duration(seconds: 240)));

  test('run_check builds native filters for Maven and Gradle checks', () async {
    final bash = resolveBashExecutable();
    if (bash == null) return;
    final mvnMissing = !_hasCommand(bash, 'mvn');
    final gradleMissing = !_hasCommand(bash, 'gradle');
    if (!mvnMissing && !gradleMissing) return;
    final root = Directory.systemTemp.createTempSync('slh-filter-jvm-');
    addTearDown(() => root.deleteSync(recursive: true));
    File(p.join(root.path, 'pom.xml')).writeAsStringSync(
      '<project><modelVersion>4.0.0</modelVersion>'
      '<groupId>slh</groupId><artifactId>fixture</artifactId>'
      '<version>1.0</version></project>\n',
    );
    File(p.join(root.path, 'build.gradle')).writeAsStringSync('');
    final tools = _tools(root.path);
    var checked = 0;

    if (mvnMissing) {
      final result = await tools['run_check']!.call({
        'check_id': 'maven-test',
        'test_filter': 'Example Test',
        'timeout_ms': 10000,
      });
      expect(result.isError, isTrue, reason: result.text);
      expect(
        result.text,
        contains("command: mvn -q test -Dtest='Example Test'"),
      );
      final json = _evidence(result.text);
      expect(json['command'], 'mvn -q test');
      expect(json['executed_command'], "mvn -q test -Dtest='Example Test'");
      expect(json['test_filter'], 'Example Test');
      checked++;
    }

    if (gradleMissing) {
      final result = await tools['run_check']!.call({
        'check_id': 'gradle-test',
        'test_filter': 'Example Test',
        'timeout_ms': 10000,
      });
      expect(result.isError, isTrue, reason: result.text);
      expect(
        result.text,
        contains("command: gradle test --tests 'Example Test'"),
      );
      final json = _evidence(result.text);
      expect(json['command'], 'gradle test');
      expect(json['executed_command'], "gradle test --tests 'Example Test'");
      expect(json['test_filter'], 'Example Test');
      checked++;
    }

    expect(checked, greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test(
    'run_check test_filter narrows Node built-in tests with npm and pnpm',
    () async {
      final bash = resolveBashExecutable();
      if (bash == null ||
          !_hasCommand(bash, 'node') ||
          !_hasCommand(bash, 'npm')) {
        return;
      }
      final root = Directory.systemTemp.createTempSync('slh-filter-node-');
      addTearDown(() => root.deleteSync(recursive: true));
      String nodeTestSource() => r'''
const test = require('node:test');
const assert = require('node:assert/strict');

test('adds numbers', () => {
  assert.equal(1 + 1, 2);
});

test('adds wrong', () => {
  assert.equal(1 + 1, 3);
});
''';

      Future<void> writeNodeProject(String name, {required bool pnpm}) async {
        final dir = Directory(p.join(root.path, name))..createSync();
        File(p.join(dir.path, 'package.json')).writeAsStringSync(
          jsonEncode({
            'scripts': {'test': 'node --test'},
          }),
        );
        if (pnpm) {
          File(p.join(dir.path, 'pnpm-lock.yaml'))
              .writeAsStringSync('lockfileVersion: 9\n');
        }
        File(p.join(dir.path, 'math.test.js'))
            .writeAsStringSync(nodeTestSource());
      }

      await writeNodeProject('npm', pnpm: false);
      final npmTools = _tools(p.join(root.path, 'npm'));
      final npmPass = await npmTools['run_check']!.call({
        'check_id': 'node-test',
        'test_filter': 'adds numbers',
        'timeout_ms': 30000,
      });
      expect(npmPass.isError, isFalse, reason: npmPass.text);
      expect(
        npmPass.text,
        contains("command: npm run test -- --test-name-pattern='adds numbers'"),
      );
      expect(
        npmPass.text,
        contains('test_summary: node-test failed=0 passed=1 skipped=0'),
      );
      final npmPassJson = _evidence(npmPass.text);
      expect(npmPassJson['command'], 'npm run test');
      expect(
        npmPassJson['executed_command'],
        "npm run test -- --test-name-pattern='adds numbers'",
      );
      expect(npmPassJson['test_filter'], 'adds numbers');

      final npmFail = await npmTools['run_check']!.call({
        'check_id': 'node-test',
        'test_filter': 'adds wrong',
        'timeout_ms': 30000,
      });
      expect(npmFail.isError, isTrue, reason: npmFail.text);
      expect(npmFail.text, contains('failed_tests: adds wrong'));
      expect(
        npmFail.text,
        contains('test_summary: node-test failed=1 passed=0 skipped=0'),
      );
      final npmFailJson = _evidence(npmFail.text);
      expect(npmFailJson['test_filter'], 'adds wrong');
      expect(npmFailJson['passed'], isFalse);

      final unsupportedDir = Directory(p.join(root.path, 'unsupported'))
        ..createSync();
      File(p.join(unsupportedDir.path, 'package.json')).writeAsStringSync(
        jsonEncode({
          'scripts': {'test': 'echo not-a-runner'},
        }),
      );
      final unsupported = await _tools(unsupportedDir.path)['run_check']!.call({
        'check_id': 'node-test',
        'test_filter': 'anything',
      });
      expect(unsupported.isError, isTrue);
      expect(unsupported.text, contains('node-test is not supported'));

      if (_hasCommand(bash, 'pnpm')) {
        await writeNodeProject('pnpm', pnpm: true);
        final pnpmTools = _tools(p.join(root.path, 'pnpm'));
        final pnpmPass = await pnpmTools['run_check']!.call({
          'check_id': 'node-test',
          'test_filter': 'adds numbers',
          'timeout_ms': 30000,
        });
        expect(pnpmPass.isError, isFalse, reason: pnpmPass.text);
        expect(
          pnpmPass.text,
          contains("command: pnpm run test --test-name-pattern='adds numbers'"),
        );
        expect(
          pnpmPass.text,
          contains('test_summary: node-test failed=0 passed=1 skipped=0'),
        );
        final pnpmPassJson = _evidence(pnpmPass.text);
        expect(
          pnpmPassJson['executed_command'],
          "pnpm run test --test-name-pattern='adds numbers'",
        );
        expect(pnpmPassJson['test_filter'], 'adds numbers');

        final pnpmFail = await pnpmTools['run_check']!.call({
          'check_id': 'node-test',
          'test_filter': 'adds wrong',
          'timeout_ms': 30000,
        });
        expect(pnpmFail.isError, isTrue, reason: pnpmFail.text);
        expect(pnpmFail.text, contains('failed_tests: adds wrong'));
        expect(_evidence(pnpmFail.text)['test_filter'], 'adds wrong');
      }
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'run_check test_filter narrows CTest tests from a configured build tree',
    () async {
      final bash = resolveBashExecutable();
      if (bash == null ||
          !_hasCommand(bash, 'cmake') ||
          !_hasCommand(bash, 'ctest')) {
        return;
      }
      final root = Directory.systemTemp.createTempSync('slh-filter-ctest-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(p.join(root.path, 'CMakeLists.txt')).writeAsStringSync('''
cmake_minimum_required(VERSION 3.20)
project(SlhCtestProbe LANGUAGES NONE)
enable_testing()
add_test(NAME adds_ok COMMAND \${CMAKE_COMMAND} -E true)
add_test(NAME adds_wrong COMMAND \${CMAKE_COMMAND} -E false)
''');
      final configure = await Process.run('cmake', [
        '-S',
        root.path,
        '-B',
        p.join(root.path, 'build'),
      ], workingDirectory: root.path);
      expect(
        configure.exitCode,
        0,
        reason: '${configure.stdout}\n${configure.stderr}',
      );
      final tools = _tools(root.path);
      final discovered = await tools['project_checks']!.call({});
      expect(discovered.isError, isFalse, reason: discovered.text);
      expect(discovered.text, contains('ctest-test [test]:'));
      expect(discovered.text, contains('ctest --test-dir build'));
      expect(discovered.text, contains('CTestTestfile.cmake'));

      final pass = await tools['run_check']!.call({
        'check_id': 'ctest-test',
        'test_filter': '^adds_ok\$',
        'timeout_ms': 30000,
      });
      expect(pass.isError, isFalse, reason: pass.text);
      expect(pass.text, contains('command: ctest --test-dir build'));
      expect(pass.text, contains("-R '^adds_ok\$'"));
      expect(pass.text, contains('test_filter: ^adds_ok\$'));
      expect(pass.text, contains('adds_ok'));
      final passJson = _evidence(pass.text);
      expect(passJson['test_filter'], '^adds_ok\$');
      expect(
        passJson['executed_command'] as String,
        endsWith("-R '^adds_ok\$'"),
      );

      final fail = await tools['run_check']!.call({
        'check_id': 'ctest-test',
        'test_filter': '^adds_wrong\$',
        'timeout_ms': 30000,
      });
      expect(fail.isError, isTrue, reason: fail.text);
      expect(fail.text, contains('adds_wrong'));
      expect(fail.text, contains("-R '^adds_wrong\$'"));
      expect(_evidence(fail.text)['test_filter'], '^adds_wrong\$');

      final rootOnly = Directory.systemTemp.createTempSync(
        'slh-filter-ctest-root-',
      );
      addTearDown(() => rootOnly.deleteSync(recursive: true));
      File(p.join(rootOnly.path, 'CTestTestfile.cmake')).writeAsStringSync('');
      final rootDiscovered = await _tools(
        rootOnly.path,
      )['project_checks']!.call({});
      expect(
        rootDiscovered.text,
        contains(
          'ctest-test [test]: `ctest --output-on-failure` '
          '(source: CTestTestfile.cmake)',
        ),
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );
}
