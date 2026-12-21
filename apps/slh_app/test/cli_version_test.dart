import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/cli_version.dart';
import 'package:slh_app/src/trace_replay_cli.dart';

String _cliDartExecutable() {
  final sep = Platform.pathSeparator;
  final name = Platform.isWindows ? 'dart.exe' : 'dart';
  final cacheDir = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .parent;
  final candidates = <File>[
    File(
      '${cacheDir.path}$sep'
      'dart-sdk$sep'
      'bin$sep'
      '$name',
    ),
  ];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    candidates.add(
      File(
        '$flutterRoot$sep'
        'bin$sep'
        'cache$sep'
        'dart-sdk$sep'
        'bin$sep'
        '$name',
      ),
    );
  }
  for (final candidate in candidates) {
    if (candidate.existsSync()) return candidate.path;
  }
  return 'dart';
}

void main() {
  test('CLI version stays in sync with the app pubspec version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([^\s#]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(slhCliVersion, match!.group(1));
    expect(slhCliVersion, isNotEmpty);
  });

  test('slh_trace --version is read-only and needs no trace path', () async {
    final out = StringBuffer();
    final err = StringBuffer();
    final code = await runTraceReplayCli(['--version'], out: out, err: err);
    expect(code, 0);
    expect(out.toString(), 'slh_trace $slhCliVersion\n');
    expect(err.toString(), isEmpty);
  });

  test('slh_chat --version needs no assets, key, or network', () async {
    final result = await Process.run(
      _cliDartExecutable(),
      [
        'run',
        'bin/slh_chat.dart',
        '--version',
        '--prompt-assets',
        'missing-version-assets.json',
      ],
      workingDirectory: Directory.current.path,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
      environment: {
        'SLH_PROFILE': 'definitely-unknown-version-profile',
        'SLH_MODEL_PROFILES': 'missing-version-profiles.json',
        'SLH_PROMPT_ASSETS': 'missing-version-assets.json',
        'SLH_CLOUD_BASE_URL': 'http://127.0.0.1:1',
        'SLH_STRATA_BASE_URL': 'http://127.0.0.1:1',
        'SLH_API_KEY': 'fake-version-only-key',
      },
    );
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, 'slh_chat $slhCliVersion\n');
    expect(result.stderr, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
