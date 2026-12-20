import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(
  String root, {
  Map<String, String>? environment,
}) => {
  for (final tool in createCodingWorkspaceTools(root, environment: environment))
    tool.spec.name: tool,
};

String _config(List<Map<String, Object?>> checks) =>
    jsonEncode({'checks': checks});

String _evidencePath(String text) {
  final match = RegExp(r'^evidence: (.+)$', multiLine: true).firstMatch(text);
  expect(match, isNotNull, reason: text);
  return match!.group(1)!.trim();
}

void main() {
  test(
    'discovers manifest-scoped and global custom checks and records real runs',
    () async {
      if (resolveBashExecutable() == null) return;
      final root = Directory.systemTemp.createTempSync('slh-trusted-checks-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(p.join(root.path, 'Gemfile')).writeAsStringSync('source "x"\n');
      Directory(p.join(root.path, 'work')).createSync();
      File(p.join(root.path, 'work', 'mix.exs')).writeAsStringSync('[]\n');
      final tools = _tools(
        root.path,
        environment: {
          'SLH_PROJECT_CHECKS': _config([
            {
              'id': 'ruby-rspec',
              'kind': 'test',
              'command': "printf 'ruby-check-pass\\n'",
              'manifest': 'Gemfile',
            },
            {
              'id': 'always-lint',
              'kind': 'lint',
              'command': "printf 'custom-fail\\n' >&2; exit 7",
            },
            {
              'id': 'elixir-test',
              'kind': 'test',
              'command': "printf 'mix-check-pass\\n'",
              'manifest': 'mix.exs',
            },
            {
              'id': 'absent-check',
              'kind': 'test',
              'command': "printf 'never'",
              'manifest': 'missing.manifest',
            },
          ]),
        },
      );

      final discovered = await tools['project_checks']!.call({});
      expect(discovered.isError, isFalse, reason: discovered.text);
      expect(
        discovered.text,
        contains(
          "ruby-rspec [test]: `printf 'ruby-check-pass\\n'` "
          '(source: SLH_PROJECT_CHECKS (manifest: Gemfile))',
        ),
      );
      expect(discovered.text, contains('always-lint [lint]'));
      expect(discovered.text, isNot(contains('elixir-test')));
      expect(discovered.text, isNot(contains('absent-check')));

      final pass = await tools['run_check']!.call({'check_id': 'ruby-rspec'});
      expect(pass.isError, isFalse, reason: pass.text);
      expect(pass.text, contains('check ruby-rspec [test] — PASS'));
      expect(pass.text, contains('ruby-check-pass'));
      final passEvidence = jsonDecode(
        File(_evidencePath(pass.text)).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(passEvidence['check_id'], 'ruby-rspec');
      expect(passEvidence['kind'], 'test');
      expect(passEvidence['source'], 'SLH_PROJECT_CHECKS (manifest: Gemfile)');
      expect(passEvidence['command'], "printf 'ruby-check-pass\\n'");
      expect(passEvidence['passed'], true);
      expect(passEvidence['exit_code'], 0);
      expect(passEvidence.containsKey('test_summary'), isFalse);

      final fail = await tools['run_check']!.call({'check_id': 'always-lint'});
      expect(fail.isError, isTrue, reason: fail.text);
      expect(fail.text, contains('check always-lint [lint] — FAIL'));
      expect(fail.text, contains('exit code 7'));
      expect(fail.text, contains('custom-fail'));

      final inWorkdir = await tools['project_checks']!.call({
        'workdir': 'work',
      });
      expect(inWorkdir.isError, isFalse, reason: inWorkdir.text);
      expect(inWorkdir.text, contains('elixir-test'));
      expect(
        inWorkdir.text,
        contains(
          "elixir-test [test]: `printf 'mix-check-pass\\n'` "
          '(source: SLH_PROJECT_CHECKS (manifest: mix.exs))',
        ),
      );
      expect(inWorkdir.text, contains('always-lint'));
      expect(inWorkdir.text, isNot(contains('ruby-rspec')));

      final workPass = await tools['run_check']!.call({
        'check_id': 'elixir-test',
        'workdir': 'work',
      });
      expect(workPass.isError, isFalse, reason: workPass.text);
      expect(workPass.text, contains('mix-check-pass'));
      final workEvidence = jsonDecode(
        File(_evidencePath(workPass.text)).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(workEvidence['cwd'], p.normalize(p.join(root.path, 'work')));
    },
  );

  test('rejects malformed or unsafe custom check configuration fail-closed', () async {
    final root = Directory.systemTemp.createTempSync('slh-bad-checks-');
    addTearDown(() => root.deleteSync(recursive: true));
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
      'name: fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
    );
    File(p.join(root.path, 'README.md'))
        .writeAsStringSync('SLH_PROJECT_CHECKS=not-a-config-source\n');
    final check = {'id': 'valid', 'kind': 'test', 'command': 'true'};
    final longCommand = 'x' * 4097;
    final manyChecks = [
      for (var i = 0; i < 65; i++)
        {'id': 'check-$i', 'kind': 'test', 'command': 'true'},
    ];
    final cases = <String, (String, String)>{
      'invalid JSON': ('{', 'is not valid JSON'),
      'non-object root': ('[]', 'must be a JSON object'),
      'unknown root field': (
        jsonEncode({
          'checks': [check],
          'extra': true,
        }),
        'unknown field(s): extra',
      ),
      'empty checks': (
        jsonEncode({'checks': <Object?>[]}),
        'checks must be a non-empty list',
      ),
      'too many checks': (_config(manyChecks), 'allows at most 64 checks'),
      'unknown check field': (
        _config([
          {...check, 'extra': true},
        ]),
        'unknown field(s): extra',
      ),
      'duplicate id': (
        _config([check, check]),
        'Duplicate custom project check id: valid',
      ),
      'uppercase id': (
        _config([
          {...check, 'id': 'Bad'},
        ]),
        'checks[0].id must be 1-64 lowercase',
      ),
      'bad kind': (
        _config([
          {...check, 'kind': 'TEST'},
        ]),
        'checks[0].kind must be 1-32 lowercase',
      ),
      'empty command': (
        _config([
          {...check, 'command': '   '},
        ]),
        'checks[0].command must be a non-empty single-line string',
      ),
      'multiline command': (
        _config([
          {...check, 'command': 'true\nwhoami'},
        ]),
        'checks[0].command must be a non-empty single-line string',
      ),
      'oversized command': (
        _config([
          {...check, 'command': longCommand},
        ]),
        'checks[0].command must be a non-empty single-line string',
      ),
      'non-string manifest': (
        _config([
          {...check, 'manifest': 42},
        ]),
        'checks[0].manifest must be a workspace-relative file path',
      ),
      'parent manifest': (
        _config([
          {...check, 'manifest': '../outside'},
        ]),
        'checks[0].manifest must be a relative file path',
      ),
      'absolute manifest': (
        _config([
          {...check, 'manifest': '/tmp/file'},
        ]),
        'checks[0].manifest must be a relative file path',
      ),
      'drive manifest': (
        _config([
          {...check, 'manifest': r'C:\file'},
        ]),
        'checks[0].manifest must be a relative file path',
      ),
      'filter template on non-test': (
        _config([
          {...check, 'kind': 'lint', 'test_filter_template': 'lint {filter}'},
        ]),
        'checks[0].test_filter_template requires kind "test"',
      ),
      'filter template non-string': (
        _config([
          {...check, 'test_filter_template': 42},
        ]),
        'checks[0].test_filter_template must be a non-empty single-line string',
      ),
      'filter template missing placeholder': (
        _config([
          {...check, 'test_filter_template': 'echo filtered'},
        ]),
        'with exactly one {filter} placeholder',
      ),
      'filter template two placeholders': (
        _config([
          {...check, 'test_filter_template': 'echo {filter} {filter}'},
        ]),
        'with exactly one {filter} placeholder',
      ),
      'filter template multiline': (
        _config([
          {...check, 'test_filter_template': 'echo {filter}\nwhoami'},
        ]),
        'checks[0].test_filter_template must be a non-empty single-line string',
      ),
      'filter template oversized': (
        _config([
          {...check, 'test_filter_template': '${'x' * 4096}{filter}'},
        ]),
        'checks[0].test_filter_template must be a non-empty single-line string',
      ),
      'oversized config': (
        'x' * (64 * 1024 + 1),
        'SLH_PROJECT_CHECKS exceeds 65536 characters',
      ),
    };
    for (final entry in cases.entries) {
      final environment = {'SLH_PROJECT_CHECKS': entry.value.$1};
      final tools = _tools(root.path, environment: environment);
      final result = await tools['project_checks']!.call({});
      expect(result.isError, isTrue, reason: '${entry.key}: ${result.text}');
      expect(result.text, contains(entry.value.$2), reason: entry.key);
      expect(result.text, isNot(contains('dart-analyze')), reason: entry.key);
      final run = await tools['run_check']!.call({'check_id': 'dart-analyze'});
      expect(run.isError, isTrue, reason: '${entry.key}: ${run.text}');
      expect(run.text, contains(entry.value.$2), reason: entry.key);
      final read = await tools['read_file']!.call({'path': 'pubspec.yaml'});
      expect(read.isError, isFalse, reason: entry.key);
    }

    final emptyEnvTools = _tools(root.path, environment: const {});
    final noCustom = await emptyEnvTools['project_checks']!.call({});
    expect(noCustom.isError, isFalse, reason: noCustom.text);
    expect(noCustom.text, contains('dart-analyze'));
    expect(noCustom.text, isNot(contains('valid')));
  });

  test(
    'rejects custom ids that collide with discovered built-in checks',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-collision-checks-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
        'name: fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
      );
      final tools = _tools(
        root.path,
        environment: {
          'SLH_PROJECT_CHECKS': _config([
            {'id': 'dart-test', 'kind': 'test', 'command': 'true'},
          ]),
        },
      );
      final discovered = await tools['project_checks']!.call({});
      expect(discovered.isError, isTrue, reason: discovered.text);
      expect(discovered.text, contains('conflicts with a detected built-in'));
      final direct = await tools['run_check']!.call({'check_id': 'dart-test'});
      expect(direct.isError, isTrue, reason: direct.text);
      expect(direct.text, contains('conflicts with a detected built-in'));
    },
  );

  test(
    'supports case-insensitive env lookup and rejects invalid manifests',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-manifest-checks-');
      addTearDown(() => root.deleteSync(recursive: true));
      Directory(p.join(root.path, 'not-a-file')).createSync();
      final base = {'id': 'custom', 'kind': 'test', 'command': 'true'};
      final directoryTools = _tools(
        root.path,
        environment: {
          'slh_project_checks': _config([
            {...base, 'manifest': 'not-a-file'},
          ]),
        },
      );
      final directoryResult = await directoryTools['project_checks']!.call({});
      expect(directoryResult.isError, isTrue, reason: directoryResult.text);
      expect(directoryResult.text, contains('is not a file'));

      final linkedTools = _tools(
        root.path,
        environment: {
          'SLH_PROJECT_CHECKS': _config([
            {...base, 'manifest': 'linked.txt'},
          ]),
        },
      );
      final outside = Directory.systemTemp.createTempSync('slh-check-outside-');
      addTearDown(() => outside.deleteSync(recursive: true));
      final outsideFile = File(p.join(outside.path, 'outside.txt'))
        ..writeAsStringSync('outside\n');
      final linkPath = p.join(root.path, 'linked.txt');
      try {
        Link(linkPath).createSync(outsideFile.path);
      } on FileSystemException {
        // Creating symlinks may be disallowed on Windows; lexical escapes above
        // are covered independently.
        return;
      }
      try {
        final linkedResult = await linkedTools['project_checks']!.call({});
        expect(linkedResult.isError, isTrue, reason: linkedResult.text);
        expect(linkedResult.text, contains('escapes the workspace'));
      } finally {
        Link(linkPath).deleteSync();
      }
    },
  );

  test(
    'custom checks do not accept test_filter and still execute normally',
    () async {
      if (resolveBashExecutable() == null) return;
      final root = Directory.systemTemp.createTempSync('slh-filter-checks-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(p.join(root.path, 'Gemfile')).writeAsStringSync('');
      final marker = File(p.join(root.path, 'custom-ran.txt'));
      final tools = _tools(
        root.path,
        environment: {
          'SLH_PROJECT_CHECKS': _config([
            {
              'id': 'custom-test',
              'kind': 'test',
              'command': "printf ran > custom-ran.txt && printf '1 passed\\n'",
              'manifest': 'Gemfile',
            },
          ]),
        },
      );
      final rejected = await tools['run_check']!.call({
        'check_id': 'custom-test',
        'test_filter': 'one',
      });
      expect(rejected.isError, isTrue, reason: rejected.text);
      expect(rejected.text, contains('test_filter is only supported'));
      expect(marker.existsSync(), isFalse);

      final pass = await tools['run_check']!.call({'check_id': 'custom-test'});
      expect(pass.isError, isFalse, reason: pass.text);
      expect(marker.existsSync(), isTrue);
      final evidence = jsonDecode(
        File(_evidencePath(pass.text)).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(evidence['test_filter'], isNull);
      expect(evidence['executed_command'], evidence['command']);
      expect(evidence['passed'], true);
    },
  );

  test(
    'custom test_filter_template narrows commands and shell-quotes filters',
    () async {
      if (resolveBashExecutable() == null) return;
      final root = Directory.systemTemp.createTempSync('slh-filter-template-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(p.join(root.path, 'Gemfile')).writeAsStringSync('');
      const template = "printf 'filtered:%s\\n' {filter}";
      final tools = _tools(
        root.path,
        environment: {
          'SLH_PROJECT_CHECKS': _config([
            {
              'id': 'custom-test',
              'kind': 'test',
              'command': "printf 'all-tests\\n'",
              'manifest': 'Gemfile',
              'test_filter_template': template,
            },
          ]),
        },
      );
      final discovered = await tools['project_checks']!.call({});
      expect(discovered.isError, isFalse, reason: discovered.text);
      expect(discovered.text, contains('custom-test [test]'));

      final unfiltered = await tools['run_check']!.call({
        'check_id': 'custom-test',
      });
      expect(unfiltered.isError, isFalse, reason: unfiltered.text);
      expect(unfiltered.text, contains('all-tests'));
      expect(unfiltered.text, isNot(contains('filtered:')));
      final unfilteredEvidence = jsonDecode(
        File(_evidencePath(unfiltered.text)).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(unfilteredEvidence['executed_command'], "printf 'all-tests\\n'");
      expect(unfilteredEvidence['test_filter'], isNull);

      final filtered = await tools['run_check']!.call({
        'check_id': 'custom-test',
        'test_filter': 'needle',
      });
      expect(filtered.isError, isFalse, reason: filtered.text);
      expect(filtered.text, contains('filtered:needle'));
      final filteredEvidence = jsonDecode(
        File(_evidencePath(filtered.text)).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(
        filteredEvidence['executed_command'],
        "printf 'filtered:%s\\n' 'needle'",
      );
      expect(filteredEvidence['test_filter'], 'needle');
      expect(filteredEvidence['passed'], true);

      const injection = "x'; touch injected.txt; #";
      final quoted = await tools['run_check']!.call({
        'check_id': 'custom-test',
        'test_filter': injection,
      });
      expect(quoted.isError, isFalse, reason: quoted.text);
      expect(quoted.text, contains('filtered:$injection'));
      expect(File(p.join(root.path, 'injected.txt')).existsSync(), isFalse);
      final quotedEvidence = jsonDecode(
        File(_evidencePath(quoted.text)).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(quotedEvidence['test_filter'], injection);
      expect(quotedEvidence['executed_command'], contains("'x'\\''"));
    },
  );
}
