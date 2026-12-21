import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/cli_profile_assets.dart';
import 'package:slh_app/src/model_profiles.dart';
import 'package:slh_domain/slh_domain.dart';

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
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('slh-profile-assets-');
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('explicit model profile path wins and missing path is rejected', () {
    final promptFile = File(
      '${temp.path}${Platform.pathSeparator}prompts'
      '${Platform.pathSeparator}prompt_profiles.json',
    )..createSync(recursive: true);
    final explicit = File(
      '${temp.path}${Platform.pathSeparator}custom-profiles.json',
    )..writeAsStringSync('{}');

    expect(
      resolveCliModelProfilesFile(promptFile, explicitPath: explicit.path).path,
      explicit.path,
    );
    expect(
      () => resolveCliModelProfilesFile(
        promptFile,
        explicitPath:
            '${temp.path}${Platform.pathSeparator}missing-profiles.json',
      ),
      throwsFormatException,
    );
  });

  test('model profiles resolve beside the prompt assets directory', () {
    final promptsDir = Directory('${temp.path}${Platform.pathSeparator}prompts')
      ..createSync(recursive: true);
    final promptFile = File(
      '${promptsDir.path}${Platform.pathSeparator}prompt_profiles.json',
    )..writeAsStringSync('{}');

    expect(
      () => resolveCliModelProfilesFile(promptFile, explicitPath: ''),
      throwsFormatException,
    );
    final sibling = File(
      '${temp.path}${Platform.pathSeparator}model_profiles.json',
    )..writeAsStringSync('{}');
    expect(
      resolveCliModelProfilesFile(promptFile, explicitPath: '').path,
      sibling.path,
    );
  });

  test('profile list is sorted, single-line and omits credential fields', () {
    ModelProfile profile({
      required String id,
      required String displayName,
      required String model,
      required bool images,
    }) => ModelProfile(
      id: id,
      displayName: displayName,
      gateway: 'openai',
      baseUrlEnv: 'PUBLIC_ENDPOINT_ENV_DO_NOT_PRINT',
      model: model,
      credentialEnv: 'SECRET_CREDENTIAL_ENV_DO_NOT_PRINT',
      contextWindow: 1000,
      maxOutputTokens: 10,
      promptProfile: 'p.v1',
      reasoningEffort: null,
      thinkingEnabled: false,
      supportsImages: images,
      subagentsEnabled: false,
      allowPrivateHttp: false,
      strategyDefaults: const ContextStrategyConfig(),
    );

    final registry = ModelProfileRegistry({
      'zeta': profile(
        id: 'zeta',
        displayName: 'Zeta\nInjected',
        model: 'z' * 200,
        images: false,
      ),
      'alpha': profile(
        id: 'alpha',
        displayName: 'Alpha',
        model: 'a-model',
        images: true,
      ),
    });
    final output = renderCliModelProfileList(registry);
    final lines = output.trimRight().split('\n');
    expect(lines, hasLength(4));
    expect(lines.first, contains('read-only; no model request'));
    expect(lines[1], startsWith('- alpha: Alpha | gateway=openai |'));
    expect(lines[1], contains('model=a-model'));
    expect(lines[1], contains('images=yes'));
    expect(lines[2], startsWith('- zeta: Zeta Injected | gateway=openai |'));
    expect(lines[2], contains('images=no'));
    expect(lines[2], isNot(contains('\u0000')));
    expect(lines.last, 'profiles: 2');
    expect(output, isNot(contains('PUBLIC_ENDPOINT_ENV_DO_NOT_PRINT')));
    expect(output, isNot(contains('SECRET_CREDENTIAL_ENV_DO_NOT_PRINT')));
    expect(lines[2].length, lessThan(300));

    final renderedJson = renderCliModelProfileListJson(registry);
    expect(renderedJson.endsWith('\n'), isTrue);
    expect(renderedJson.trimRight().split('\n'), hasLength(1));
    expect(renderedJson, isNot(contains('PUBLIC_ENDPOINT_ENV_DO_NOT_PRINT')));
    expect(renderedJson, isNot(contains('SECRET_CREDENTIAL_ENV_DO_NOT_PRINT')));
    final decoded = jsonDecode(renderedJson) as Map<String, Object?>;
    expect(decoded['schema'], 'slh.cli.model_profiles.v1');
    final profiles = decoded['profiles']! as List<Object?>;
    expect(profiles, hasLength(2));
    final first = profiles[0]! as Map<String, Object?>;
    final second = profiles[1]! as Map<String, Object?>;
    expect(first, {
      'id': 'alpha',
      'display_name': 'Alpha',
      'gateway': 'openai',
      'model': 'a-model',
      'prompt_profile': 'p.v1',
      'images': true,
    });
    expect(second['id'], 'zeta');
    expect(second['display_name'], 'Zeta Injected');
    expect(second['images'], false);
    expect((second['model']! as String).endsWith('…'), isTrue);
    expect((second['model']! as String).length, lessThan(300));
  });

  test(
    'slh_chat --list-profiles needs no key or network and rejects bad assets',
    () async {
      final listed = await Process.run(
        _cliDartExecutable(),
        ['run', 'bin/slh_chat.dart', '--list-profiles'],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {
          'SLH_PROFILE': 'definitely-unknown-profile',
          'SLH_CLOUD_BASE_URL': 'http://127.0.0.1:1',
          'SLH_STRATA_BASE_URL': 'http://127.0.0.1:1',
          'SLH_API_KEY': 'fake-listing-only-key',
        },
      );
      expect(listed.exitCode, 0, reason: '${listed.stdout}\n${listed.stderr}');
      final stdout = listed.stdout as String;
      expect(stdout, contains('Registered model profiles'));
      expect(
        stdout,
        contains('- cloud-deepseek-v4.1-flash: DeepSeek V4.1 Flash'),
      );
      expect(stdout, contains('- local-qwen4-35b-a3b-strata: Qwen4 35B-A3B'));
      expect(stdout, contains('images=no'));
      expect(stdout, contains('images=yes'));
      expect(stdout, contains('profiles: 2'));
      expect(stdout, isNot(contains('fake-listing-only-key')));
      expect(stdout, isNot(contains('SLH_CLOUD_BASE_URL')));
      expect(stdout, isNot(contains('SLH_STRATA_BASE_URL')));
      expect(listed.stderr as String, isNot(contains('fake-listing-only-key')));

      final missing = await Process.run(
        _cliDartExecutable(),
        [
          'run',
          'bin/slh_chat.dart',
          '--list-profiles',
          '--prompt-assets',
          'missing-profile-assets.json',
        ],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {'SLH_API_KEY': 'fake-listing-only-key'},
      );
      expect(
        missing.exitCode,
        64,
        reason: '${missing.stdout}\n${missing.stderr}',
      );
      expect((missing.stdout as String).trim(), isEmpty);
      expect(missing.stderr as String, contains('profile 配置错误:'));
      expect(
        missing.stderr as String,
        isNot(contains('fake-listing-only-key')),
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'slh_chat --list-profiles --json is public-only; bare --json exits 64',
    () async {
      final listed = await Process.run(
        _cliDartExecutable(),
        ['run', 'bin/slh_chat.dart', '--list-profiles', '--json'],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {
          'SLH_PROFILE': 'definitely-unknown-profile',
          'SLH_CLOUD_BASE_URL': 'http://127.0.0.1:1',
          'SLH_STRATA_BASE_URL': 'http://127.0.0.1:1',
          'SLH_API_KEY': 'fake-listing-only-key',
        },
      );
      expect(listed.exitCode, 0, reason: '${listed.stdout}\n${listed.stderr}');
      final rendered = listed.stdout as String;
      expect(rendered.endsWith('\n'), isTrue);
      expect(rendered.trimRight().split('\n'), hasLength(1));
      expect(rendered, isNot(contains('fake-listing-only-key')));
      expect(rendered, isNot(contains('SLH_CLOUD_BASE_URL')));
      final decoded = jsonDecode(rendered) as Map<String, Object?>;
      expect(decoded['schema'], 'slh.cli.model_profiles.v1');
      final profiles = decoded['profiles']! as List<Object?>;
      expect(profiles, hasLength(2));
      final ids = [
        for (final profile in profiles)
          (profile! as Map<String, Object?>)['id'],
      ];
      expect(ids, ['cloud-deepseek-v4.1-flash', 'local-qwen4-35b-a3b-strata']);
      final local = profiles[1]! as Map<String, Object?>;
      expect(local['images'], isTrue);
      expect(local['gateway'], 'openai');
      expect(local['prompt_profile'], 'cloud_strong.v1');

      final bare = await Process.run(
        _cliDartExecutable(),
        ['run', 'bin/slh_chat.dart', '--json'],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {'SLH_API_KEY': 'fake-listing-only-key'},
      );
      expect(bare.exitCode, 64);
      expect((bare.stdout as String).trim(), isEmpty);
      expect(
        bare.stderr as String,
        contains('--json 仅可与 --list-profiles 一起使用。'),
      );
      expect(bare.stderr as String, isNot(contains('fake-listing-only-key')));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    '--model-profiles overrides env and missing explicit path fails closed',
    () async {
      final explicit = await Process.run(
        _cliDartExecutable(),
        [
          'run',
          'bin/slh_chat.dart',
          '--list-profiles',
          '--model-profiles',
          'assets/model_profiles.json',
        ],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {
          'SLH_MODEL_PROFILES': 'missing-env-model-profiles.json',
          'SLH_API_KEY': 'fake-model-profiles-key',
        },
      );
      expect(
        explicit.exitCode,
        0,
        reason: '${explicit.stdout}\n${explicit.stderr}',
      );
      expect(explicit.stdout as String, contains('profiles: 2'));
      expect(explicit.stderr as String, isEmpty);
      expect(
        explicit.stdout as String,
        isNot(contains('fake-model-profiles-key')),
      );

      final missing = await Process.run(
        _cliDartExecutable(),
        [
          'run',
          'bin/slh_chat.dart',
          '--model-profiles',
          'missing-explicit-model-profiles.json',
          '--list-profiles',
        ],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {
          'SLH_MODEL_PROFILES': 'assets/model_profiles.json',
          'SLH_API_KEY': 'fake-model-profiles-key',
        },
      );
      expect(missing.exitCode, 64);
      expect((missing.stdout as String).trim(), isEmpty);
      expect(missing.stderr as String, contains('profile 配置错误:'));
      expect(
        missing.stderr as String,
        contains('Model profile registry file does not exist.'),
      );
      expect(
        missing.stderr as String,
        isNot(contains('fake-model-profiles-key')),
      );

      final normalSelectionValid = await Process.run(
        _cliDartExecutable(),
        [
          'run',
          'bin/slh_chat.dart',
          '--profile',
          'cloud-deepseek-v4.1-flash',
          '--model-profiles',
          'assets/model_profiles.json',
          '--prompt-assets',
          'assets/prompts/prompt_profiles.json',
        ],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {
          'SLH_MODEL_PROFILES': 'missing-env-model-profiles.json',
          'SLH_PROVIDER': 'definitely-not-a-provider',
          'SLH_API_KEY': 'fake-model-profiles-key',
        },
      );
      expect(
        normalSelectionValid.exitCode,
        64,
        reason:
            '${normalSelectionValid.stdout}\n${normalSelectionValid.stderr}',
      );
      expect(normalSelectionValid.stderr as String, contains('provider 配置错误:'));
      expect(
        normalSelectionValid.stderr as String,
        isNot(contains('profile 配置错误:')),
      );
      expect(
        normalSelectionValid.stderr as String,
        isNot(contains('fake-model-profiles-key')),
      );

      final normalSelectionMissing = await Process.run(
        _cliDartExecutable(),
        [
          'run',
          'bin/slh_chat.dart',
          '--profile',
          'cloud-deepseek-v4.1-flash',
          '--model-profiles',
          'missing-explicit-model-profiles.json',
          '--prompt-assets',
          'assets/prompts/prompt_profiles.json',
        ],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {
          'SLH_MODEL_PROFILES': 'assets/model_profiles.json',
          'SLH_CLOUD_BASE_URL': 'http://127.0.0.1:1',
          'SLH_API_KEY': 'fake-model-profiles-key',
        },
      );
      expect(normalSelectionMissing.exitCode, 64);
      expect((normalSelectionMissing.stdout as String).trim(), isEmpty);
      expect(
        normalSelectionMissing.stderr as String,
        contains('profile 配置错误:'),
      );
      expect(
        normalSelectionMissing.stderr as String,
        contains('Model profile registry file does not exist.'),
      );
      expect(
        normalSelectionMissing.stderr as String,
        isNot(contains('fake-model-profiles-key')),
      );

      final equalsForm = await Process.run(
        _cliDartExecutable(),
        [
          'run',
          'bin/slh_chat.dart',
          '--list-profiles',
          '--model-profiles=assets/model_profiles.json',
        ],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {
          'SLH_MODEL_PROFILES': 'missing-env-model-profiles.json',
          'SLH_API_KEY': 'fake-model-profiles-key',
        },
      );
      expect(
        equalsForm.exitCode,
        0,
        reason: '${equalsForm.stdout}\n${equalsForm.stderr}',
      );
      expect(equalsForm.stdout as String, contains('profiles: 2'));
      expect(equalsForm.stderr as String, isEmpty);

      final emptyPath = await Process.run(
        _cliDartExecutable(),
        ['run', 'bin/slh_chat.dart', '--list-profiles', '--model-profiles', ''],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: {
          'SLH_MODEL_PROFILES': 'assets/model_profiles.json',
          'SLH_API_KEY': 'fake-model-profiles-key',
        },
      );
      expect(emptyPath.exitCode, 64);
      expect((emptyPath.stdout as String).trim(), isEmpty);
      expect(emptyPath.stderr as String, contains('--model-profiles 不能为空。'));
      expect(
        emptyPath.stderr as String,
        isNot(contains('fake-model-profiles-key')),
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('--model-profiles drives a real loopback profile request', () async {
    final root = Directory.systemTemp.createTempSync('slh-model-profiles-e2e-');
    addTearDown(() => root.deleteSync(recursive: true));
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final requests = <Map<String, Object?>>[];
    final events = <Map<String, Object?>>[
      {
        'type': 'response.created',
        'response': {'id': 'resp_model_profiles_e2e'},
      },
      {
        'type': 'response.output_item.added',
        'output_index': 0,
        'item': {
          'type': 'message',
          'role': 'assistant',
          'content': <Object?>[],
        },
      },
      {
        'type': 'response.output_text.delta',
        'output_index': 0,
        'delta': 'Hello model profiles e2e',
      },
      {
        'type': 'response.output_item.done',
        'output_index': 0,
        'item': {
          'type': 'message',
          'role': 'assistant',
          'content': [
            {'type': 'output_text', 'text': 'Hello model profiles e2e'},
          ],
        },
      },
      {
        'type': 'response.completed',
        'response': {
          'id': 'resp_model_profiles_e2e',
          'status': 'completed',
          'usage': {
            'input_tokens': 11,
            'output_tokens': 4,
            'input_tokens_details': {'cached_tokens': 0},
          },
        },
      },
    ];
    final sse = [
      for (final event in events)
        'event: ${event['type']}\ndata: ${jsonEncode(event)}\n\n',
    ].join();
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      requests.add((jsonDecode(body) as Map).cast<String, Object?>());
      request.response.headers.set(
        HttpHeaders.contentTypeHeader,
        'text/event-stream',
      );
      request.response.write(sse);
      await request.response.close();
    });

    final profiles = (jsonDecode(
      File('assets/model_profiles.json').readAsStringSync(),
    ) as Map).cast<String, Object?>();
    final rewritten = <String, Object?>{
      ...profiles,
      'profiles': [
        for (final raw in profiles['profiles']! as List<Object?>)
          if (raw is Map && raw['id'] == 'local-qwen4-35b-a3b-strata')
            {...raw.cast<String, Object?>(), 'model': 'explicit-profile-model'}
          else
            raw,
      ],
    };
    final profileFile = File(
      '${root.path}${Platform.pathSeparator}model_profiles.json',
    )..writeAsStringSync(jsonEncode(rewritten));
    final result = await Process.run(
      _cliDartExecutable(),
      [
        'run',
        'bin/slh_chat.dart',
        '--profile',
        'local-qwen4-35b-a3b-strata',
        '--model-profiles',
        profileFile.path,
        '--prompt-assets',
        'assets/prompts/prompt_profiles.json',
        '--context-window',
        '4096',
        '--max-output-tokens',
        '32',
        'hello from loopback test',
      ],
      workingDirectory: Directory.current.path,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
      environment: {
        'SLH_MODEL_PROFILES': 'missing-env-model-profiles.json',
        'SLH_STRATA_BASE_URL': 'http://127.0.0.1:${server.port}/v1',
        'SLH_STRATA_API_KEY': 'fake-loopback-profile-key',
        'SLH_SUMMARY': '0',
      },
    );
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout as String, contains('Hello model profiles e2e'));
    expect(
      result.stdout as String,
      isNot(contains('fake-loopback-profile-key')),
    );
    expect(
      result.stderr as String,
      isNot(contains('fake-loopback-profile-key')),
    );
    expect(requests, hasLength(1));
    expect(requests.single['model'], 'explicit-profile-model');
  }, timeout: const Timeout(Duration(seconds: 120)));
}
