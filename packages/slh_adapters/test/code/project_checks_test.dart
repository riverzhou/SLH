import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

void main() {
  test('discovers checks only from real manifests with source labels', () async {
    final root = Directory.systemTemp.createTempSync('slh-checks-');
    addTearDown(() => _deleteTempTree(root));
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
      'name: fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
    );
    File(p.join(root.path, 'package.json')).writeAsStringSync(
      jsonEncode({
        'scripts': {'test': 'bun test', 'lint': 'eslint .', 'deploy': 'no'},
      }),
    );
    File(p.join(root.path, 'pnpm-lock.yaml'))
        .writeAsStringSync('lockfileVersion: 9\n');
    File(p.join(root.path, 'pytest.ini')).writeAsStringSync('[pytest]\n');
    File(p.join(root.path, 'Cargo.toml'))
        .writeAsStringSync('[package]\nname="x"\n');
    File(p.join(root.path, 'go.mod'))
        .writeAsStringSync('module example.invalid/x\n');
    final tools = _tools(root.path);
    final result = await tools['project_checks']!.call({});
    expect(result.isError, isFalse);
    expect(
      result.text,
      contains('dart-analyze [analyze]: `dart analyze` (source: pubspec.yaml)'),
    );
    expect(result.text, contains('dart-test [test]: `dart test`'));
    expect(
      result.text,
      contains(
        'node-test [test]: `pnpm run test` (source: package.json#scripts.test)',
      ),
    );
    expect(result.text, contains('node-lint [lint]: `pnpm run lint`'));
    expect(result.text, isNot(contains('deploy')));
    expect(result.text, contains('python-pytest'));
    expect(result.text, contains('rust-test'));
    expect(result.text, contains('go-test'));
  });

  test(
    'discovers .NET, Maven and Gradle checks with wrapper preference',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-check-dotnet-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'Demo.sln')).writeAsStringSync('solution\n');
      File(p.join(root.path, 'pom.xml')).writeAsStringSync('<project/>\n');
      File(p.join(root.path, 'build.gradle.kts'))
          .writeAsStringSync('plugins {}\n');
      final tools = _tools(root.path);
      final direct = await tools['project_checks']!.call({});
      expect(direct.isError, isFalse, reason: direct.text);
      expect(
        direct.text,
        contains('dotnet-test [test]: `dotnet test` (source: Demo.sln)'),
      );
      expect(
        direct.text,
        contains('maven-test [test]: `mvn -q test` (source: pom.xml)'),
      );
      expect(
        direct.text,
        contains(
          'gradle-test [test]: `gradle test` (source: build.gradle.kts)',
        ),
      );

      File(p.join(root.path, 'gradlew')).writeAsStringSync('#!/bin/sh\n');
      final wrapped = await tools['project_checks']!.call({});
      expect(wrapped.isError, isFalse, reason: wrapped.text);
      expect(
        wrapped.text,
        contains(
          'gradle-test [test]: `./gradlew test` '
          '(source: build.gradle.kts (./gradlew))',
        ),
      );

      final windowsRoot = Directory.systemTemp.createTempSync(
        'slh-check-gradle-bat-',
      );
      addTearDown(() => _deleteTempTree(windowsRoot));
      File(p.join(windowsRoot.path, 'build.gradle')).writeAsStringSync('');
      File(p.join(windowsRoot.path, 'gradlew.bat')).writeAsStringSync('');
      final batResult = await _tools(
        windowsRoot.path,
      )['project_checks']!.call({});
      expect(batResult.isError, isFalse, reason: batResult.text);
      expect(
        batResult.text,
        contains(
          'gradle-test [test]: `./gradlew.bat test` '
          '(source: build.gradle (./gradlew.bat))',
        ),
      );
    },
  );

  test('run_check records real pass/fail evidence, hints, exit code and bounded retry', () async {
    final root = Directory.systemTemp.createTempSync('slh-run-check-');
    addTearDown(() => _deleteTempTree(root));
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
      'name: slh_check_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
    );
    Directory(p.join(root.path, 'lib')).createSync();
    File(p.join(root.path, 'lib', 'ok.dart'))
        .writeAsStringSync('int add(int a, int b) => a + b;\n');
    final tools = _tools(root.path);
    final pass = await tools['run_check']!.call({'check_id': 'dart-analyze'});
    expect(pass.isError, isFalse);
    expect(pass.text, contains('check dart-analyze [analyze] — PASS'));
    expect(pass.text, contains('exit code: 0'));
    expect(pass.text, contains('evidence: '));
    final passEvidence = File(
      RegExp(r'evidence: (.+)').firstMatch(pass.text)!.group(1)!.trim(),
    );
    expect(passEvidence.existsSync(), isTrue);
    final passJson =
        jsonDecode(passEvidence.readAsStringSync()) as Map<String, Object?>;
    expect(passJson['passed'], isTrue);
    expect(passJson['flaky'], isFalse);
    expect(passJson['exit_code'], 0);
    expect(passJson['attempts'], hasLength(1));
    expect(File(passJson['stdout_log']! as String).existsSync(), isTrue);

    File(p.join(root.path, 'lib', 'bad.dart'))
        .writeAsStringSync('int broken( {\n');
    final fail = await tools['run_check']!.call({
      'check_id': 'dart-analyze',
      'attempts': 2,
      'timeout_ms': 60000,
    });
    expect(fail.isError, isTrue);
    expect(fail.text, contains('check dart-analyze [analyze] — FAIL'));
    expect(fail.text, contains('attempts: 1: exit='));
    expect(fail.text, contains('2: exit='));
    expect(fail.text, contains('failure_hints:'));
    final failEvidence = File(
      RegExp(r'evidence: (.+)').firstMatch(fail.text)!.group(1)!.trim(),
    );
    expect(failEvidence.existsSync(), isTrue);
    final failJson =
        jsonDecode(failEvidence.readAsStringSync()) as Map<String, Object?>;
    expect(failJson['passed'], isFalse);
    expect(failJson['flaky'], isFalse);
    expect(failJson['attempts'], hasLength(2));
    expect(failJson['failure_hints'], isNotEmpty);

    final unknown = await tools['run_check']!.call({'check_id': 'nope'});
    expect(unknown.isError, isTrue);
    expect(unknown.text, contains('Unknown check_id'));
  });

  test('run_check timeout hands a hanging Node check to background and can be killed', () async {
    if (!Platform.isWindows) return;
    final bash = resolveBashExecutable();
    if (bash == null) return;
    final probe = Process.runSync(bash, [
      '--noprofile',
      '--norc',
      '-c',
      'command -v npm >/dev/null 2>&1 && command -v node >/dev/null 2>&1',
    ]);
    if (probe.exitCode != 0) return;
    final root = Directory.systemTemp.createTempSync('slh-check-hang-');
    addTearDown(() => _deleteTempTree(root));
    File(p.join(root.path, 'package.json')).writeAsStringSync(
      jsonEncode({
        'scripts': {'test': 'node hang.js'},
      }),
    );
    File(p.join(root.path, 'hang.js')).writeAsStringSync(
      "console.log('hang-start'); setInterval(function () {}, 1000);\n",
    );
    final tools = _tools(root.path);
    final result = await tools['run_check']!.call({
      'check_id': 'node-test',
      'timeout_ms': 2000,
    });
    expect(result.isError, isFalse);
    expect(result.text, contains('RUNNING IN BACKGROUND'));
    expect(result.text, contains('NOT PASS/FAIL'));
    expect(result.text, contains('command NOT killed; no automatic retry'));
    final jobMatch = RegExp(r'background job (bash_\d+)')
        .firstMatch(result.text);
    expect(jobMatch, isNotNull, reason: result.text);
    final jobId = jobMatch!.group(1)!;
    addTearDown(() async {
      await tools['bash_job']!.call({'action': 'kill', 'job_id': jobId});
    });
    final evidenceMatch = RegExp(r'evidence: (\S+\.json)')
        .firstMatch(result.text);
    expect(evidenceMatch, isNotNull, reason: result.text);
    final evidence = File(evidenceMatch!.group(1)!);
    final json =
        jsonDecode(evidence.readAsStringSync()) as Map<String, Object?>;
    expect(json['status'], 'backgrounded');
    expect(json['passed'], isNull);
    expect(json['timed_out'], isTrue);
    expect(json['background_job_id'], jobId);
    expect(json['exit_code'], isNull);
    final attempts = (json['attempts'] as List).cast<Map<String, Object?>>();
    expect(attempts, hasLength(1));
    expect(attempts.first['state'], 'backgrounded');
    expect(attempts.first['job_id'], jobId);
    expect(attempts.first['timed_out'], isTrue);
    expect(attempts.first['passed'], isNull);

    // The first snapshot can be taken before the child flushes stdout under
    // load; wait for the real background job to report its own output.
    var statusText = '';
    for (var attempt = 0; attempt < 100; attempt++) {
      final status = await tools['bash_job']!.call({
        'action': 'status',
        'job_id': jobId,
      });
      expect(status.isError, isFalse);
      statusText = status.text;
      if (statusText.contains('hang-start')) break;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(statusText, contains('hang-start'));
    expect(statusText, contains('Background bash job $jobId: running'));

    final kill = await tools['bash_job']!.call({
      'action': 'kill',
      'job_id': jobId,
    });
    expect(kill.isError, isFalse);
    expect(kill.text, contains('job tree terminated'));
    expect(kill.text, contains('Background bash job $jobId: killed'));
  }, timeout: const Timeout(Duration(seconds: 60)));
}

/// Retries cleanup briefly when a just-failed assertion left a child holding a
/// directory open; successful tests still remove the tree on the first attempt.
Future<void> _deleteTempTree(Directory root) async {
  for (var attempt = 0; attempt < 60; attempt++) {
    if (!root.existsSync()) return;
    try {
      root.deleteSync(recursive: true);
      return;
    } on FileSystemException {
      if (attempt == 59) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}
