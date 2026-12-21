import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/cli_capability_activation.dart';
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
    File('${cacheDir.path}${sep}dart-sdk${sep}bin$sep$name'),
  ];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    candidates.add(
      File('$flutterRoot${sep}bin${sep}cache${sep}dart-sdk${sep}bin$sep$name'),
    );
  }
  for (final candidate in candidates) {
    if (candidate.existsSync()) return candidate.path;
  }
  return 'dart';
}

String _manifest({String id = 'cli.capability.alpha'}) => jsonEncode({
  'id': id,
  'display_name': 'CLI capability sample',
  'version': 2,
  'kind': 'custom',
  'description': 'Declaration only.',
  'allowed_scopes': ['session'],
  'required_permissions': ['read:fixture'],
  'max_prompt_tokens': 100,
  'max_tool_schema_tokens': 50,
  'max_per_turn_calls': 2,
  'max_concurrent_calls': 1,
  'max_output_tokens': 200,
  'prompt_fragments': [
    {
      'id': 'cli.fragment',
      'version': 1,
      'content': 'RAW_PROMPT_SENTINEL',
      'token_cost': 8,
    },
  ],
});

void main() {
  test('CLI approval helper activates explicit ids only after terminal yes', () async {
    final parent = Directory.systemTemp.createTempSync('slh-cli-cap-');
    final workspace = Directory(
      '${parent.path}${Platform.pathSeparator}workspace',
    )..createSync();
    final storeRoot = Directory('${parent.path}${Platform.pathSeparator}store');
    addTearDown(() => parent.deleteSync(recursive: true));
    File('${workspace.path}${Platform.pathSeparator}manifest.json')
        .writeAsStringSync(_manifest());
    final store = CapabilityManifestInstallStore(storeRoot);
    final installed = store.installFromWorkspace(
      workspaceRoot: workspace.path,
      relativePath: 'manifest.json',
    );
    final bytesBefore = File(
      '${storeRoot.path}${Platform.pathSeparator}${installed.storedFileName}',
    ).readAsBytesSync();
    final writes = <String>[];
    final context = await activateCliCapabilityPromptContext(
      storePath: storeRoot.path,
      ids: [installed.id],
      hasInteractiveApproval: true,
      readLine: () => 'y',
      write: writes.add,
    );
    expect(context, isNotNull);
    expect(context!.render(), contains('cli.capability.alpha@v2'));
    expect(context.render(), contains('RAW_PROMPT_SENTINEL'));
    expect(composeCliDynamicContextProviders(), isNull);
    final combined = composeCliDynamicContextProviders(
      workingSet: () => '  WS_CONTEXT  ',
      capability: context,
    );
    expect(combined!(), 'WS_CONTEXT\n\n${context.render()}');
    final onlyCapability = composeCliDynamicContextProviders(
      workingSet: () => '   ',
      capability: context,
    );
    expect(onlyCapability!(), context.render());
    final assembler = HarnessPromptAssembler(
      stableInstructions: 'STABLE_PREFIX_SENTINEL',
      dynamicContextProvider: combined,
    );
    final assembled = assembler.assemble(
      SessionState(id: 'cli-cap-test', history: const []),
      Budget(contextWindow: 4096, maxOutputTokens: 512),
    );
    expect(assembled.stablePrefix, 'STABLE_PREFIX_SENTINEL');
    expect(assembled.dynamicContext, contains('WS_CONTEXT'));
    expect(assembled.dynamicContext, contains('RAW_PROMPT_SENTINEL'));
    expect(
      assembled.dynamicContext,
      contains('session-approved local declaration'),
    );
    expect(assembled.systemPrompt, startsWith('STABLE_PREFIX_SENTINEL\n\n'));
    expect(writes.join('\n'), contains('capability_activate'));
    expect(writes.join('\n'), contains('能力声明启用审批'));
    expect(writes.join('\n'), contains('不会自动执行插件代码'));
    expect(writes.join('\n'), contains('同意启用本次声明'));
    expect(writes.join('\n'), contains('cli.capability.alpha@v2'));
    expect(writes.join('\n'), contains('in-memory session lease'));
    expect(
      File(
        '${storeRoot.path}${Platform.pathSeparator}${installed.storedFileName}',
      ).readAsBytesSync(),
      orderedEquals(bytesBefore),
    );
    File(
      '${storeRoot.path}${Platform.pathSeparator}${installed.storedFileName}',
    ).writeAsStringSync('{"unknown":1}');
    expect(context.render, throwsFormatException);
    expect(combined, throwsFormatException);
  });

  test(
    'CLI approval helper fails closed for denial missing ids and no terminal',
    () async {
      final parent = Directory.systemTemp.createTempSync('slh-cli-cap-deny-');
      final workspace = Directory(
        '${parent.path}${Platform.pathSeparator}workspace',
      )..createSync();
      final storeRoot = Directory(
        '${parent.path}${Platform.pathSeparator}store',
      );
      addTearDown(() => parent.deleteSync(recursive: true));
      File('${workspace.path}${Platform.pathSeparator}manifest.json')
          .writeAsStringSync(_manifest());
      CapabilityManifestInstallStore(storeRoot).installFromWorkspace(
        workspaceRoot: workspace.path,
        relativePath: 'manifest.json',
      );
      final deniedWrites = <String>[];
      expect(
        await activateCliCapabilityPromptContext(
          storePath: storeRoot.path,
          ids: ['cli.capability.alpha'],
          hasInteractiveApproval: true,
          readLine: () => 'n',
          write: deniedWrites.add,
        ),
        isNull,
      );
      expect(deniedWrites.join('\n'), contains('未获批准或不可启用'));
      var reads = 0;
      expect(
        await activateCliCapabilityPromptContext(
          storePath: storeRoot.path,
          ids: ['cli.capability.missing'],
          hasInteractiveApproval: true,
          readLine: () {
            reads++;
            return 'y';
          },
          write: (_) {},
        ),
        isNull,
      );
      expect(reads, 0);
      await expectLater(
        activateCliCapabilityPromptContext(
          storePath: storeRoot.path,
          ids: ['cli.capability.alpha'],
          hasInteractiveApproval: false,
          readLine: () => 'y',
          write: (_) {},
        ),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        activateCliCapabilityPromptContext(
          storePath: storeRoot.path,
          ids: const [],
          hasInteractiveApproval: true,
          readLine: () => 'y',
          write: (_) {},
        ),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        activateCliCapabilityPromptContext(
          storePath: storeRoot.path,
          ids: ['cli.capability.alpha', 'cli.capability.alpha'],
          hasInteractiveApproval: true,
          readLine: () => 'y',
          write: (_) {},
        ),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test(
    'slh_chat validates capability flags before any model request',
    () async {
      final parent = Directory.systemTemp.createTempSync('slh-cli-cap-flags-');
      final workspace = Directory('${parent.path}${Platform.pathSeparator}work')
        ..createSync();
      final store = Directory('${parent.path}${Platform.pathSeparator}store')
        ..createSync();
      addTearDown(() => parent.deleteSync(recursive: true));
      for (final args in [
        ['--capability-id', 'cli.capability.alpha'],
        ['--capability-store', store.path],
        ['--capability-store=', '--capability-id', 'x'],
      ]) {
        final result = await Process.run(
          _cliDartExecutable(),
          ['run', 'bin/slh_chat.dart', ...args],
          workingDirectory: Directory.current.path,
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        );
        expect(result.exitCode, 64);
        expect(result.stdout as String, isEmpty);
        expect(result.stderr as String, isNotEmpty);
      }
      final noTerminal = await Process.run(
        _cliDartExecutable(),
        [
          'run',
          'bin/slh_chat.dart',
          '--model',
          'fake-model',
          '--base-url',
          'http://127.0.0.1:9/v1',
          '--workspace',
          workspace.path,
          '--capability-store',
          store.path,
          '--capability-id',
          'cli.capability.alpha',
          'hello',
        ],
        workingDirectory: Directory.current.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
      expect(noTerminal.exitCode, 64);
      expect(noTerminal.stdout as String, isEmpty);
      expect(noTerminal.stderr as String, contains('需要交互终端批准'));
    },
  );

  test(
    'approved capability context reaches real loopback Responses request',
    () async {
      final parent = Directory.systemTemp.createTempSync('slh-cap-loopback-');
      final workspace = Directory('${parent.path}${Platform.pathSeparator}work')
        ..createSync();
      final storeRoot = Directory(
        '${parent.path}${Platform.pathSeparator}store',
      );
      addTearDown(() => parent.deleteSync(recursive: true));
      File('${workspace.path}${Platform.pathSeparator}manifest.json')
          .writeAsStringSync(_manifest());
      CapabilityManifestInstallStore(storeRoot).installFromWorkspace(
        workspaceRoot: workspace.path,
        relativePath: 'manifest.json',
      );
      final context = await activateCliCapabilityPromptContext(
        storePath: storeRoot.path,
        ids: ['cli.capability.alpha'],
        hasInteractiveApproval: true,
        readLine: () => 'yes',
        write: (_) {},
      );
      expect(context, isNotNull);
      final combined = composeCliDynamicContextProviders(
        workingSet: () => 'WS_CONTEXT_SENTINEL',
        capability: context,
      )!;
      final assembler = HarnessPromptAssembler(
        stableInstructions: 'STABLE_PREFIX_SENTINEL',
        dynamicContextProvider: combined,
      );
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final bodies = <Map<String, Object?>>[];
      final events = <Map<String, Object?>>[
        {
          'type': 'response.created',
          'response': {'id': 'resp_capability_loopback'},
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
          'delta': 'capability-ok',
        },
        {
          'type': 'response.output_item.done',
          'output_index': 0,
          'item': {
            'type': 'message',
            'role': 'assistant',
            'content': [
              {'type': 'output_text', 'text': 'capability-ok'},
            ],
          },
        },
        {
          'type': 'response.completed',
          'response': {'id': 'resp_capability_loopback', 'status': 'completed'},
        },
      ];
      final sse = [
        for (final event in events)
          'event: ${event['type']}\ndata: ${jsonEncode(event)}\n\n',
      ].join();
      server.listen((request) async {
        final body = await utf8.decoder.bind(request).join();
        bodies.add((jsonDecode(body) as Map).cast<String, Object?>());
        request.response.headers.set(
          HttpHeaders.contentTypeHeader,
          'text/event-stream',
        );
        request.response.write(sse);
        await request.response.close();
      });
      final gateway = OpenAiResponsesGateway(
        model: 'loopback-capability-model',
        baseUrl: 'http://127.0.0.1:${server.port}/v1',
      );
      addTearDown(gateway.close);
      final prompt = assembler.assemble(
        SessionState(
          id: 'cap-test',
          history: [
            Message(
              id: 'm-1',
              role: MessageRole.user,
              content: 'hello capability',
            ),
          ],
        ),
        Budget(contextWindow: 4096, maxOutputTokens: 512),
      );
      final received = await gateway.stream(prompt, null).toList();
      expect(
        received.whereType<ModelTextDelta>().map((event) => event.text).join(),
        'capability-ok',
      );
      expect(bodies, hasLength(1));
      final instructions = bodies.single['instructions'] as String;
      expect(instructions, startsWith('STABLE_PREFIX_SENTINEL'));
      expect(instructions, contains('WS_CONTEXT_SENTINEL'));
      expect(instructions, contains('RAW_PROMPT_SENTINEL'));
      expect(instructions, contains('session-approved local declaration'));
      expect(jsonEncode(bodies.single['input']), contains('hello capability'));
      expect(jsonEncode(bodies.single), isNot(contains('enabled=true')));
      final withoutCapability = composeCliDynamicContextProviders(
        workingSet: () => 'WS_ONLY_SENTINEL',
      )!;
      final plainAssembler = HarnessPromptAssembler(
        stableInstructions: 'STABLE_PREFIX_SENTINEL',
        dynamicContextProvider: withoutCapability,
      );
      final plainPrompt = plainAssembler.assemble(
        SessionState(
          id: 'cap-test-off',
          history: [
            Message(
              id: 'm-2',
              role: MessageRole.user,
              content: 'hello without capability',
            ),
          ],
        ),
        Budget(contextWindow: 4096, maxOutputTokens: 512),
      );
      final plainReceived = await gateway.stream(plainPrompt, null).toList();
      expect(
        plainReceived
            .whereType<ModelTextDelta>()
            .map((event) => event.text)
            .join(),
        'capability-ok',
      );
      expect(bodies, hasLength(2));
      final plainInstructions = bodies[1]['instructions'] as String;
      expect(plainInstructions, startsWith('STABLE_PREFIX_SENTINEL'));
      expect(plainInstructions, contains('WS_ONLY_SENTINEL'));
      expect(
        plainInstructions,
        isNot(contains('Optional capability declaration contribution')),
      );
      expect(plainInstructions, isNot(contains('RAW_PROMPT_SENTINEL')));
      expect(
        plainInstructions,
        isNot(contains('session-approved local declaration')),
      );
      context!.service.gate.revoke('cli.capability.alpha');
      expect(context.render(), isEmpty);
      expect(combined(), 'WS_CONTEXT_SENTINEL');
      final afterRevoke = assembler.assemble(
        SessionState(id: 'cap-test-revoked', history: const []),
        Budget(contextWindow: 4096, maxOutputTokens: 512),
      );
      expect(afterRevoke.stablePrefix, 'STABLE_PREFIX_SENTINEL');
      expect(afterRevoke.dynamicContext, contains('WS_CONTEXT_SENTINEL'));
      expect(
        afterRevoke.dynamicContext,
        isNot(contains('RAW_PROMPT_SENTINEL')),
      );
      expect(
        afterRevoke.dynamicContext,
        isNot(contains('session-approved local declaration')),
      );
    },
  );

  test(
    'multiple capability ids are approved separately and never partially',
    () async {
      final parent = Directory.systemTemp.createTempSync('slh-cli-cap-multi-');
      final workspace = Directory('${parent.path}${Platform.pathSeparator}work')
        ..createSync();
      final storeRoot = Directory(
        '${parent.path}${Platform.pathSeparator}store',
      );
      addTearDown(() => parent.deleteSync(recursive: true));
      File('${workspace.path}${Platform.pathSeparator}alpha.json')
          .writeAsStringSync(_manifest());
      File('${workspace.path}${Platform.pathSeparator}beta.json')
          .writeAsStringSync(_manifest(id: 'cli.capability.beta'));
      final store = CapabilityManifestInstallStore(storeRoot);
      for (final file in ['alpha.json', 'beta.json']) {
        store.installFromWorkspace(
          workspaceRoot: workspace.path,
          relativePath: file,
        );
      }
      final writes = <String>[];
      final answers = ['y', 'y'];
      final context = await activateCliCapabilityPromptContext(
        storePath: storeRoot.path,
        ids: ['cli.capability.beta', 'cli.capability.alpha'],
        hasInteractiveApproval: true,
        readLine: () => answers.removeAt(0),
        write: writes.add,
      );
      expect(context, isNotNull);
      expect(writes.where((line) => line.contains('能力声明启用审批')).length, 2);
      expect(context!.render(), contains('cli.capability.alpha@v2'));
      expect(context.render(), contains('cli.capability.beta@v2'));

      final deniedWrites = <String>[];
      final deniedAnswers = ['y', 'n'];
      expect(
        await activateCliCapabilityPromptContext(
          storePath: storeRoot.path,
          ids: ['cli.capability.beta', 'cli.capability.alpha'],
          hasInteractiveApproval: true,
          readLine: () => deniedAnswers.removeAt(0),
          write: deniedWrites.add,
        ),
        isNull,
      );
      expect(deniedWrites.join('\n'), contains('未获批准或不可启用'));
    },
  );
}
