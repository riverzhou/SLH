import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/cli_capability_activation.dart';
import 'package:slh_app/src/cli_code_session.dart';
import 'package:slh_app/src/cli_context_compactor.dart';
import 'package:slh_app/src/cli_image_loader.dart';
import 'package:slh_app/src/cli_input_approval.dart';
import 'package:slh_app/src/cli_profile_assets.dart';
import 'package:slh_app/src/cli_trace_capture.dart';
import 'package:slh_app/src/cli_version.dart';
import 'package:slh_app/src/model_profiles.dart';
import 'package:slh_app/src/prompt_assets.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

const _defaultSystemPrompt = 'You are a helpful assistant.';

const _usage = '''
Super Light Harness · 最小流式命令行

用法:
  dart run apps/slh_app/bin/slh_chat.dart --model <id> [选项] [单条 prompt]

  不提供 prompt 时进入交互模式；输入 :quit 退出。

选项:
  --provider <openai|anthropic>  默认 openai
                         openai: OpenAI 标准 Responses API（不是 Chat Completions）
                         anthropic: Anthropic 标准 Messages API
  --model <id>          模型 ID；也可用环境变量 SLH_MODEL
  --base-url <url>      API root（不是完整 endpoint）
                          默认: openai https://api.openai.com/v1
                                anthropic https://api.anthropic.com
                          本地 Strata 用 OpenAI Responses 兼容端点:
                          --provider openai --base-url http://127.0.0.1:8080/v1
  --api-key-env <NAME>  只从这个环境变量读取 API key
                         （未指定时先读 SLH_API_KEY，再读 provider 专用变量）
  --profile <id>        选择 model_profiles 中已注册的 profile
                         （优先于 SLH_PROFILE；未知 profile 会 fail-closed）
  --list-profiles       只列出已注册 profile 的公开信息并退出（不请求模型、
                         不读取 API key；用 --prompt-assets/--model-profiles（或 env）定位资产）
  --json                仅与 --list-profiles 合用：输出固定 schema 的 JSON 列表
                         （slh.cli.model_profiles.v1；仅公开字段、无密钥/endpoint）
  --context-window <N>  模型最大上下文窗口，默认 1000000；只预留 --max-output-tokens
  --max-output-tokens <N> 输出预留，默认 1024
  --image <path>        给单条 prompt 附加图片（可重复，最多 4 张）；
                        支持 PNG/JPEG/WebP/GIF，每张≤16 MiB；仅单条 prompt 模式
  --subagents           云端模型允许调用真实 delegate_task 子代理；本地 loopback 始终关闭
  --thinking            请求模型返回思考内容（上游标准 reasoning / thinking）；默认关闭
  --reasoning-effort <level>  上游 reasoning effort（如 low、medium、xhigh；仅 openai）
  --allow-private-http  显式允许私有 LAN/本机明文 HTTP 兼容端点（本地 Strata 用）
  --system <text>       稳定 system 指令；代码模式默认使用版本化 code prompt
  --workspace <path>    启用代码工具的工作区（也可 SLH_WORKSPACE）
  --code-mode <readonly|edit>
                        默认 readonly；edit 显式允许编辑/bash/check（SLH_CODE_MODE）
  --observe             只在 edit 模式追加只读观察工具（SLH_OBSERVE=1 可等义开启）
  --bash-path <path>    bash.exe/路径（SLH_BASH_PATH）；Windows 必须 MSYS2/Git Bash
  --browser-path <path> headless Chrome/Edge 路径（SLH_BROWSER_PATH）
  --prompt-assets <path> prompt profile JSON（默认 apps/slh_app/assets/prompts/...）
  --model-profiles <path> model profile registry JSON（优先于 SLH_MODEL_PROFILES；
                          默认在 prompt 资产旁）
  --capability-store <path> 显式能力声明 store 目录（必须与 --capability-id 同用）
  --capability-id <id>  只读启用一个已安装声明（可重复1..8；需交互终端逐个批准；
                        仅声明型 prompt 片段进入动态上下文，不执行代码/工具）
  --version             打印 CLI 版本并退出（不读取资产/密钥、不请求模型）
  -h, --help            显示帮助

交互模式命令:
  /image <path>        给下一条消息附加图片（可多次；合计最多4张，
                       每张≤16 MiB，PNG/JPEG/WebP/GIF）
  /images              查看已附加的图片数量
  /clear-images        清空尚未发送的图片
  :quit                退出

环境变量:
  SLH_API_KEY / OPENAI_API_KEY / ANTHROPIC_API_KEY
  后两个是 provider 专用备选。loopback 上的 Strata 兼容端点可无 key。
  SLH_WORKSPACE / SLH_CODE_MODE / SLH_OBSERVE / SLH_BASH_PATH / SLH_BROWSER_PATH
  SLH_PROMPT_ASSETS / SLH_WORKING_SET_CONTEXT=1（working_set 动态上下文，默认关闭）
  --profile 或 SLH_PROFILE + SLH_MODEL_PROFILES（可选；flag 优先于 env；
  默认读取 prompt 资产旁的
  model_profiles.json；应用已注册 profile 的 gateway/model/endpoint 环境变量名/
  预算/thinking/prompt/策略默认；显式 --provider/--model/--base-url/--context-window/
  --max-output-tokens 覆盖；未知 profile 或缺失 endpoint/prompt 会 fail-closed）
  SLH_BROWSER_INTERACT=1（需 --observe + 交互终端；每次调用必须在终端明确批准才执行）
  SLH_DESKTOP_INTERACT=1 + SLH_DESKTOP_ALLOWLIST=proc.exe,...（需 --observe +
  交互终端；Windows UIA 单次有序 invoke/set_value，每次调用终端批准）
  SLH_TRACE_CAPTURE=1 + SLH_TRACE_EXPORT_PATH=<新本地路径>（显式 opt-in；
  仅 Windows，只写有界元数据 trace，不存 prompt/正文/参数/结果；close 时导出）
  SLH_SUMMARY=1|0（未设时沿用可用的 profile strategyDefaults，否则默认关；
  阈值可用 SLH_SUMMARY_THRESHOLD（0..1]、保留消息数 SLH_SUMMARY_KEEP（1..1000））
  SLH_TOOL_TRUNC=1|0（未设时沿用可用的 profile strategyDefaults，否则默认关；
  上限可用 SLH_TOOL_MAX_CHARS=8000（256..24000））
  SLH_THINKING / SLH_SUBAGENTS / SLH_ALLOW_PRIVATE_HTTP=0|1 与
  SLH_REASONING_EFFORT 显式覆盖 profile 默认（显式命令行 flag 又覆盖这些 env）
  SLH_CONTEXT_WINDOW / SLH_MAX_OUTPUT_TOKENS / SLH_SYSTEM_PROMPT（flag > env >
  profile 默认；预算 env 非法/low 时 fail-closed，system env 作为稳定提示覆盖）
  SLH_PROVIDER=openai|anthropic（兼容 openai-responses/openai_responses/
  anthropic-messages 别名；显式 --provider 优先，其次 env，再 profile gateway）
  API key 不会打印，也不会写入任何文件。
''';

Future<void> main(List<String> arguments) async {
  exitCode = await _run(arguments);
}

Future<int> _run(List<String> arguments) async {
  final _Options options;
  try {
    options = _Options.parse(arguments);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    stderr.writeln('');
    stderr.writeln(_usage);
    return 64;
  }
  if (options.help) {
    stdout.writeln(_usage);
    return 0;
  }
  if (options.version) {
    stdout.writeln('slh_chat $slhCliVersion');
    return 0;
  }
  if (options.listProfiles) {
    try {
      final promptRegistryFile = resolveCliPromptRegistryFile(
        options.promptAssetPath ?? _env('SLH_PROMPT_ASSETS'),
      );
      final profilesFile = resolveCliModelProfilesFile(
        promptRegistryFile,
        explicitPath: options.modelProfilesPath ?? _env('SLH_MODEL_PROFILES'),
      );
      final profiles = ModelProfileRegistry.parse(
        profilesFile.readAsStringSync(),
      );
      stdout.write(
        options.jsonOutput
            ? renderCliModelProfileListJson(profiles)
            : renderCliModelProfileList(profiles),
      );
      return 0;
    } on FileSystemException catch (error) {
      stderr.writeln('profile 配置错误: ${error.message}');
      return 64;
    } on FormatException catch (error) {
      stderr.writeln('profile 配置错误: ${error.message}');
      return 64;
    }
  }
  ModelProfile? profile;
  PromptAssetProfile? profilePrompt;
  final profileId = cliEffectiveProfileId(
    explicitFlag: options.profile,
    environmentValue: _env('SLH_PROFILE'),
  );
  if (profileId != null) {
    try {
      final promptRegistryFile = resolveCliPromptRegistryFile(
        options.promptAssetPath ?? _env('SLH_PROMPT_ASSETS'),
      );
      final profilesFile = resolveCliModelProfilesFile(
        promptRegistryFile,
        explicitPath: options.modelProfilesPath ?? _env('SLH_MODEL_PROFILES'),
      );
      final profiles = ModelProfileRegistry.parse(
        profilesFile.readAsStringSync(),
      );
      final selectedProfile = profiles.byId(profileId);
      if (selectedProfile == null) {
        throw FormatException('Model profile "$profileId" is not registered.');
      }
      final prompts = PromptAssetRegistry.parse(
        promptRegistryFile.readAsStringSync(),
      );
      final selectedPrompt = prompts.byId(selectedProfile.promptProfile);
      if (selectedPrompt == null) {
        throw const FormatException(
          'The selected model profile references a missing prompt profile.',
        );
      }
      profile = selectedProfile;
      profilePrompt = selectedPrompt;
    } on FileSystemException catch (error) {
      stderr.writeln('profile 配置错误: ${error.message}');
      return 64;
    } on FormatException catch (error) {
      stderr.writeln('profile 配置错误: ${error.message}');
      return 64;
    }
  }
  final String provider;
  try {
    provider = cliEffectiveProvider(
      explicitFlag: options.providerExplicit ? options.provider : null,
      environmentValue: _env('SLH_PROVIDER'),
      profileDefault: profile?.gateway,
    );
  } on FormatException catch (error) {
    stderr.writeln('provider 配置错误: ${error.message}');
    return 64;
  }
  final int contextWindow;
  final int maxOutputTokens;
  try {
    contextWindow = cliEffectiveIntOption(
      explicitFlag: options.contextWindow,
      environmentValue: _env('SLH_CONTEXT_WINDOW'),
      fallback: profile?.contextWindow ?? 1000000,
      minimum: 1,
      envName: 'SLH_CONTEXT_WINDOW',
    );
    maxOutputTokens = cliEffectiveIntOption(
      explicitFlag: options.maxOutputTokens,
      environmentValue: _env('SLH_MAX_OUTPUT_TOKENS'),
      fallback: profile?.maxOutputTokens ?? 1024,
      minimum: 0,
      envName: 'SLH_MAX_OUTPUT_TOKENS',
    );
  } on FormatException catch (error) {
    stderr.writeln('预算配置错误: ${error.message}');
    return 64;
  }
  final Budget budget;
  try {
    budget = cliBudget(
      contextWindow: contextWindow,
      maxOutputTokens: maxOutputTokens,
    );
  } on FormatException catch (error) {
    stderr.writeln('预算配置错误: ${error.message}');
    return 64;
  }
  final List<MessageImage> images;
  try {
    images = loadMessageImages(options.imagePaths);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    return 64;
  }
  if (images.isNotEmpty && options.prompt == null) {
    stderr.writeln('--image 只能与单条 prompt 一起使用（交互模式暂不支持图片）。');
    return 64;
  }

  final baseUrl =
      options.baseUrl ??
      _env('SLH_BASE_URL') ??
      (profile == null ? null : _env(profile.baseUrlEnv));
  if (profile != null && baseUrl == null) {
    stderr.writeln(
      'profile 配置错误: 缺少 ${profile.baseUrlEnv}'
      '（或用 --base-url/SLH_BASE_URL 覆盖）。',
    );
    return 64;
  }
  final model = options.model ?? _env('SLH_MODEL') ?? profile?.model;
  if (model == null || model.isEmpty) {
    stderr.writeln('缺少 --model <id>（或环境变量 SLH_MODEL / SLH_PROFILE 的模型）。');
    return 64;
  }

  final apiKey = _resolveApiKey(
    options,
    provider: provider,
    profileCredentialEnv: profile?.credentialEnv,
  );
  final keyOptional = provider == 'openai' && _isLoopbackBaseUrl(baseUrl);
  if (!keyOptional && apiKey == null) {
    final variable =
        options.apiKeyEnv ??
        (profile?.credentialEnv ??
            (provider == 'openai'
                ? 'SLH_API_KEY 或 OPENAI_API_KEY'
                : 'SLH_API_KEY 或 ANTHROPIC_API_KEY'));
    stderr.writeln('缺少 API key：请设置 $variable。API key 只从环境变量读取。');
    return 64;
  }

  final workspace = options.workspace ?? _env('SLH_WORKSPACE');
  final systemPromptOverride =
      options.systemPrompt ?? _env('SLH_SYSTEM_PROMPT');
  final CliCodeSession? codeSession;
  try {
    codeSession = buildCliCodeSession(
      workspace: workspace,
      codeMode: options.codeMode ?? _env('SLH_CODE_MODE'),
      observe:
          options.observe || (workspace != null && _envFlag('SLH_OBSERVE')),
      capabilityManifestRead: _envFlag('SLH_CAPABILITY_MANIFEST_READ'),
      workingSetContext:
          workspace != null && _envFlag('SLH_WORKING_SET_CONTEXT'),
      bashPath: options.bashPath ?? _env('SLH_BASH_PATH'),
      browserPath: options.browserPath ?? _env('SLH_BROWSER_PATH'),
      browserInteract: _envFlag('SLH_BROWSER_INTERACT'),
      desktopInteract: _envFlag('SLH_DESKTOP_INTERACT'),
      desktopAllowlist: _env('SLH_DESKTOP_ALLOWLIST'),
      hasInteractiveApproval: options.prompt == null && stdin.hasTerminal,
      systemOverride: systemPromptOverride,
      promptAssetPath: options.promptAssetPath ?? _env('SLH_PROMPT_ASSETS'),
    );
  } on FormatException catch (error) {
    stderr.writeln('代码模式配置错误: ${error.message}');
    return 64;
  }

  CapabilityPromptContext? capabilityPromptContext;
  final capabilityStore = options.capabilityStore;
  if (capabilityStore != null) {
    try {
      capabilityPromptContext = await activateCliCapabilityPromptContext(
        storePath: capabilityStore,
        ids: options.capabilityIds,
        hasInteractiveApproval: options.prompt == null && stdin.hasTerminal,
        readLine: () => stdin.readLineSync(encoding: utf8),
        write: (line) => stderr.writeln(line),
      );
    } on FormatException catch (error) {
      stderr.writeln('能力声明配置错误: ${error.message}');
      return 64;
    } on FileSystemException catch (error) {
      stderr.writeln('能力声明配置错误: ${error.message}');
      return 64;
    }
    if (capabilityPromptContext == null) {
      stderr.writeln('能力声明启用未获批准或失败，退出。');
      return 64;
    }
  }

  final CliTraceCapture? traceCapture;
  try {
    traceCapture = CliTraceCapture.fromEnvironment(
      Platform.environment,
      profileId: profile?.id ?? 'cli-legacy-profile',
      promptProfileId:
          codeSession?.promptProfileId ?? profilePrompt?.id ?? 'legacy-prompt',
    );
  } on ArgumentError catch (error) {
    stderr.writeln('trace 配置错误: ${error.message ?? error}');
    return 64;
  } on UnsupportedError catch (error) {
    stderr.writeln('trace 配置错误: ${error.message ?? error}');
    return 64;
  }

  final ContextStrategyConfig? summaryStrategy;
  try {
    summaryStrategy = cliSummaryStrategyFromEnvironment(
      Platform.environment,
      hasCodeSession: codeSession != null || profilePrompt != null,
      defaults: profile?.strategyDefaults,
    );
  } on FormatException catch (error) {
    stderr.writeln('摘要配置错误: ${error.message}');
    return 64;
  }

  final ToolOutputTruncationPolicy? toolTruncationPolicy;
  try {
    toolTruncationPolicy = cliToolTruncationPolicyFromEnvironment(
      Platform.environment,
      defaults: profile?.strategyDefaults.toolOutputTruncation,
    );
  } on FormatException catch (error) {
    stderr.writeln('工具截断配置错误: ${error.message}');
    return 64;
  }

  final ModelGateway gateway;
  final ModelGateway rawGateway;
  final enableSubagents = cliEffectiveSwitch(
    explicitFlag: options.enableSubagents,
    environmentValue: _env('SLH_SUBAGENTS'),
    profileDefault: profile?.subagentsEnabled ?? false,
  );
  final allowPrivateHttp = cliEffectiveSwitch(
    explicitFlag: options.allowPrivateHttp,
    environmentValue: _env('SLH_ALLOW_PRIVATE_HTTP'),
    profileDefault: profile?.allowPrivateHttp ?? false,
  );
  final enableThinking = cliEffectiveSwitch(
    explicitFlag: options.enableThinking,
    environmentValue: _env('SLH_THINKING'),
    profileDefault: profile?.thinkingEnabled ?? false,
  );
  final reasoningEffort = cliEffectiveReasoningEffort(
    explicitFlag: options.reasoningEffort,
    environmentValue: _env('SLH_REASONING_EFFORT'),
    profileDefault: profile?.reasoningEffort,
  );
  try {
    rawGateway = _createGateway(
      provider: provider,
      model: model,
      apiKey: apiKey,
      baseUrl: baseUrl,
      enableSubagents: enableSubagents,
      allowPrivateHttp: allowPrivateHttp,
      enableThinking: enableThinking,
      reasoningEffort: reasoningEffort,
      codeTools: codeSession?.codeTools ?? const [],
      summaryPromptInstructions: summaryStrategy == null
          ? null
          : (codeSession?.summaryInstructions ??
                profilePrompt?.summaryInstructions),
      toolTruncationPolicy: toolTruncationPolicy,
    );
    gateway = traceCapture?.wrap(rawGateway) ?? rawGateway;
  } on ArgumentError catch (error) {
    stderr.writeln('配置错误: ${error.message ?? error}');
    return 64;
  }

  final systemPrompt =
      codeSession?.systemPrompt ??
      systemPromptOverride ??
      profilePrompt?.stableInstructions ??
      _defaultSystemPrompt;
  ContextManager? contextManager;
  if (summaryStrategy != null) {
    if (rawGateway is OpenAiResponsesGateway) {
      contextManager = rawGateway.createContextManager(
        config: summaryStrategy,
        budget: budget,
        systemPrompt: systemPrompt,
      );
    } else if (rawGateway is AnthropicGateway) {
      contextManager = rawGateway.createContextManager(
        config: summaryStrategy,
        budget: budget,
        systemPrompt: systemPrompt,
      );
    } else {
      throw StateError('Unsupported gateway for CLI context summaries.');
    }
    contextManager =
        traceCapture?.wrapContextManager(contextManager) ?? contextManager;
  }

  final dynamicContextProvider = composeCliDynamicContextProviders(
    workingSet: codeSession?.workingSetContextProvider,
    capability: capabilityPromptContext,
  );
  final session = _ChatSession(
    gateway: gateway,
    systemPrompt: systemPrompt,
    budget: budget,
    contextCompactor: contextManager == null
        ? null
        : CliContextCompactor(contextManager),
    dynamicContextProvider: dynamicContextProvider,
    approvalBroker: codeSession?.inputApprovalBroker,
    outSink: stdout,
    errSink: stderr,
  );

  StreamSubscription<ProcessSignal>? sigint;
  try {
    sigint = ProcessSignal.sigint.watch().listen((_) {
      if (session.isStreaming) {
        stderr.writeln('\n[正在取消当前请求…]');
        session.cancelActive();
      } else {
        exit(130);
      }
    });
  } on UnsupportedError {
    // Signals are not available on every host; the gateway still supports a
    // programmatic CancelToken.
  } catch (_) {
    // Do not let signal registration prevent a usable CLI.
  }

  var result = 1;
  try {
    if (options.prompt != null) {
      result = await session.ask(options.prompt!, images: images) ? 0 : 1;
    } else {
      result = await _interactive(session);
    }
  } finally {
    await sigint?.cancel();
    if (traceCapture != null) {
      try {
        await traceCapture.closeAndExport(rawGateway);
      } on Object catch (error) {
        stderr.writeln(
          '[trace 关闭/导出失败] 未确认元数据 trace 已写出：'
          '${_cliTraceErrorText(error)}',
        );
        result = 1;
      }
    } else {
      await closeCliGateway(rawGateway);
    }
  }
  return result;
}

String? _resolveApiKey(
  _Options options, {
  required String provider,
  String? profileCredentialEnv,
}) {
  final explicitName = options.apiKeyEnv;
  if (explicitName != null) {
    return _env(explicitName);
  }
  final shared = _env('SLH_API_KEY');
  if (shared != null) return shared;
  if (profileCredentialEnv != null) {
    final fromProfile = _env(profileCredentialEnv);
    if (fromProfile != null) return fromProfile;
  }
  return switch (provider) {
    'openai' => _env('OPENAI_API_KEY'),
    'anthropic' => _env('ANTHROPIC_API_KEY'),
    _ => null,
  };
}

bool _isLoopbackBaseUrl(String? value) {
  final uri = value == null ? null : Uri.tryParse(value.trim());
  if (uri == null || uri.scheme != 'http') {
    return false;
  }
  return uri.host == 'localhost' ||
      uri.host == '127.0.0.1' ||
      uri.host == '::1';
}

bool _isLoopbackHost(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null) {
    return false;
  }
  return uri.host == 'localhost' ||
      uri.host == '127.0.0.1' ||
      uri.host == '::1';
}

String? _env(String name) {
  final value = Platform.environment[name]?.trim();
  return value == null || value.isEmpty ? null : value;
}

bool _envFlag(String name) {
  final value = _env(name)?.toLowerCase();
  return value == '1' || value == 'true' || value == 'on' || value == 'yes';
}

ModelGateway _createGateway({
  required String provider,
  required String model,
  required String? apiKey,
  required String? baseUrl,
  required bool enableSubagents,
  required bool allowPrivateHttp,
  required bool enableThinking,
  required String? reasoningEffort,
  List<SlhAgentTool> codeTools = const [],
  String? summaryPromptInstructions,
  ToolOutputTruncationPolicy? toolTruncationPolicy,
}) {
  const defaultOpenAiBase = 'https://api.openai.com/v1';
  const defaultAnthropicBase = 'https://api.anthropic.com';
  return switch (provider) {
    'openai' => OpenAiResponsesGateway(
      model: model,
      apiKey: apiKey,
      baseUrl: baseUrl ?? defaultOpenAiBase,
      enableSubagents:
          enableSubagents &&
          !allowPrivateHttp &&
          !_isLoopbackHost(baseUrl ?? defaultOpenAiBase),
      enableThinking: enableThinking,
      reasoningEffort: reasoningEffort,
      allowPrivateHttp: allowPrivateHttp,
      summaryPromptInstructions: summaryPromptInstructions,
      toolOutputTruncationPolicyProvider: toolTruncationPolicy == null
          ? null
          : () => toolTruncationPolicy,
      codeTools: codeTools,
    ),
    'anthropic' => AnthropicGateway(
      model: model,
      apiKey: apiKey!,
      baseUrl: baseUrl ?? defaultAnthropicBase,
      enableSubagents:
          enableSubagents &&
          !allowPrivateHttp &&
          !_isLoopbackHost(baseUrl ?? defaultAnthropicBase),
      enableThinking: enableThinking,
      allowPrivateHttp: allowPrivateHttp,
      summaryPromptInstructions: summaryPromptInstructions,
      toolOutputTruncationPolicyProvider: toolTruncationPolicy == null
          ? null
          : () => toolTruncationPolicy,
      codeTools: codeTools,
    ),
    _ => throw StateError('Unknown provider: $provider'),
  };
}

String _cliTraceErrorText(Object error) {
  if (error is FormatException) return error.message;
  if (error is ArgumentError) return '${error.message ?? error}';
  if (error is UnsupportedError) return '${error.message ?? error}';
  if (error is FileSystemException) return error.message;
  return '文件系统或 gateway 关闭失败。';
}

Future<int> _interactive(_ChatSession session) async {
  final showPrompt = stdin.hasTerminal;
  var failed = false;
  final pendingImages = <MessageImage>[];
  while (true) {
    if (showPrompt) {
      stdout.write('\n> ');
      await stdout.flush();
    }
    final inputLine = stdin.readLineSync(encoding: utf8);
    if (inputLine == null) {
      break;
    }
    final input = inputLine.trim();
    if (input.isEmpty) {
      continue;
    }
    if (input == ':quit' || input == ':exit' || input == ':q') {
      break;
    }
    if (input == '/images') {
      stderr.writeln(
        '[图片] 已附加 ${pendingImages.length}/'
        '${MessageImage.maxImagesPerMessage} 张（尚未发送）',
      );
      continue;
    }
    if (input == '/clear-images') {
      pendingImages.clear();
      stderr.writeln('[图片] 已清空尚未发送的图片');
      continue;
    }
    if (input == '/image' || input.startsWith('/image ')) {
      final rawPath = input == '/image' ? '' : input.substring(7).trim();
      try {
        final loaded = loadMessageImages([rawPath]);
        if (pendingImages.length + loaded.length >
            MessageImage.maxImagesPerMessage) {
          throw FormatException(
            '最多附加 ${MessageImage.maxImagesPerMessage} 张图片。',
          );
        }
        pendingImages.addAll(loaded);
        stderr.writeln(
          '[图片] 已附加 ${loaded.single.name ?? rawPath}'
          '（${pendingImages.length}/'
          '${MessageImage.maxImagesPerMessage}）',
        );
      } on FormatException catch (error) {
        stderr.writeln('[图片错误] ${error.message}');
      }
      continue;
    }
    final images = List<MessageImage>.unmodifiable(pendingImages);
    if (!await session.ask(input, images: images)) {
      failed = true;
    } else if (images.isNotEmpty) {
      pendingImages.clear();
    }
  }
  return failed ? 1 : 0;
}

final class _ChatSession {
  _ChatSession({
    required this.gateway,
    required String systemPrompt,
    required this.budget,
    required IOSink outSink,
    required IOSink errSink,
    this.approvalBroker,
    this.contextCompactor,
    String Function()? dynamicContextProvider,
  }) : _out = outSink,
       _err = errSink,
       _assembler = HarnessPromptAssembler(
         stableInstructions: systemPrompt,
         dynamicContextProvider: dynamicContextProvider,
       );

  final ModelGateway gateway;
  final Budget budget;
  final SlhInputApprovalBroker? approvalBroker;
  final CliContextCompactor? contextCompactor;
  final IOSink _out;
  final IOSink _err;
  final HarnessPromptAssembler _assembler;
  final List<Message> _history = [];
  CancelToken? _activeCancel;
  int _nextId = 1;

  bool get isStreaming => _activeCancel != null;

  void cancelActive() {
    _activeCancel?.cancel();
  }

  Future<bool> ask(String input, {List<MessageImage> images = const []}) async {
    final userMessage = Message(
      id: 'm-${_nextId++}',
      role: MessageRole.user,
      content: input,
      images: images,
    );
    var promptHistory = <Message>[..._history, userMessage];
    final compactor = contextCompactor;
    if (compactor != null) {
      final beforeMessageCount = promptHistory.length;
      try {
        final prepared = await compactor.prepare(promptHistory);
        promptHistory = List<Message>.of(prepared.history);
        if (prepared.wasCompressed) {
          final compression = prepared.compression;
          _err.writeln(
            '[上下文摘要] 消息 $beforeMessageCount → ${promptHistory.length}；'
            '本地估算 ${compression.beforeTokens.value} → '
            '${compression.afterTokens.value} tokens',
          );
        }
      } catch (error) {
        _err.writeln('[上下文压缩错误] $error');
        return false;
      }
    }
    final AssembledPrompt prompt;
    try {
      prompt = _assembler.assemble(
        SessionState(id: 'slh-cli-session', history: promptHistory),
        budget,
      );
    } on StateError catch (error) {
      _err.writeln('[预算错误] ${error.message}');
      return false;
    } on FormatException {
      _err.writeln('[上下文错误] 动态上下文无效或已变更，未发送模型请求。');
      return false;
    }

    final cancel = CancelToken();
    _activeCancel = cancel;
    final output = StringBuffer();
    ModelCompleted? completed;
    ModelFailed? failed;
    var cancelled = false;
    final broker = approvalBroker;
    SlhInputApprovalHandler? approvalHandler;
    if (broker != null) {
      approvalHandler = (request, requestCancel) => promptCliInputApproval(
        request,
        readLine: () => stdin.readLineSync(encoding: utf8),
        write: (line) => _err.writeln(line),
        cancel: requestCancel,
      );
      broker.setHandler(approvalHandler);
    }

    try {
      await for (final event in gateway.stream(prompt, cancel)) {
        switch (event) {
          case ModelTextDelta(:final text):
            _out.write(text);
            output.write(text);
            await _out.flush();
          case ModelThinkingDelta(:final text):
            _err.write(text);
          case ModelToolCallStarted(:final name, :final label, :final detail):
            _err.writeln('\n[工具调用 · $name] $label');
            if (detail != null) {
              _err.writeln(detail);
            }
          case ModelToolCallFinished(:final failed, :final output):
            _err.writeln('\n[工具 · ${failed ? '失败' : '完成'}] ${output ?? '无结果'}');
          case ModelCompleted():
            completed = event;
          case ModelFailed():
            failed = event;
          case ModelCancelled():
            cancelled = true;
          case ModelSubagentStarted(:final label):
            _err.writeln('\n[子代理 · 启动] $label');
          case ModelSubagentProgress(:final message):
            _err.writeln('[子代理] $message');
          case ModelSubagentFinished(:final failed, :final resultSummary):
            _err.writeln(
              '\n[子代理 · ${failed ? '失败' : '完成'}] '
              '${resultSummary ?? '无结果摘要'}',
            );
        }
      }
    } catch (error) {
      _err.writeln('\n[请求异常] $error');
      return false;
    } finally {
      if (approvalHandler != null) broker?.clearHandler(approvalHandler);
      _activeCancel = null;
    }

    if (completed != null) {
      _history
        ..clear()
        ..addAll(promptHistory)
        ..add(
          Message(
            id: 'm-${_nextId++}',
            role: MessageRole.assistant,
            content: output.toString(),
          ),
        );
      compactor?.recordCompletedUsage(completed.usage);
      _out.writeln();
      _printUsage(completed.usage);
      return true;
    }
    if (cancelled) {
      _out.writeln();
      _err.writeln('[已取消]');
      return false;
    }
    _out.writeln();
    _err.writeln(
      failed == null
          ? '[错误] 流未给出终止事件。'
          : '[错误${failed.code == null ? '' : ' ${failed.code}'}] ${failed.message}',
    );
    return false;
  }

  void _printUsage(Usage? usage) {
    if (usage == null) {
      _err.writeln('[usage] 后端未报告 token 用量（未知）。');
      return;
    }
    String format(TokenCount count) => '${count.value} ${count.source.name}';
    final cached = usage.cachedPromptTokens == null
        ? '未知'
        : format(usage.cachedPromptTokens!);
    _out.writeln(
      '[usage] prompt ${format(usage.promptTokens)} · '
      'completion ${format(usage.completionTokens)} · cached $cached',
    );
  }
}

final class _Options {
  const _Options({
    required this.provider,
    required this.providerExplicit,
    required this.profile,
    required this.model,
    required this.baseUrl,
    required this.apiKeyEnv,
    required this.contextWindow,
    required this.maxOutputTokens,
    required this.imagePaths,
    required this.enableSubagents,
    required this.allowPrivateHttp,
    required this.enableThinking,
    required this.reasoningEffort,
    required this.systemPrompt,
    required this.workspace,
    required this.codeMode,
    required this.observe,
    required this.bashPath,
    required this.browserPath,
    required this.promptAssetPath,
    required this.modelProfilesPath,
    required this.capabilityStore,
    required this.capabilityIds,
    required this.prompt,
    required this.help,
    required this.listProfiles,
    required this.version,
    required this.jsonOutput,
  });

  final String provider;
  final bool providerExplicit;
  final String? profile;
  final String? model;
  final String? baseUrl;
  final String? apiKeyEnv;
  final int? contextWindow;
  final int? maxOutputTokens;
  final List<String> imagePaths;
  final bool enableSubagents;
  final bool allowPrivateHttp;
  final bool enableThinking;
  final String? reasoningEffort;
  final String? systemPrompt;
  final String? workspace;
  final String? codeMode;
  final bool observe;
  final String? bashPath;
  final String? browserPath;
  final String? promptAssetPath;
  final String? modelProfilesPath;
  final String? capabilityStore;
  final List<String> capabilityIds;
  final String? prompt;
  final bool help;
  final bool listProfiles;
  final bool version;
  final bool jsonOutput;

  static _Options parse(List<String> arguments) {
    var provider = 'openai';
    var providerExplicit = false;
    String? profile;
    String? model;
    String? baseUrl;
    String? apiKeyEnv;
    int? contextWindow;
    int? maxOutputTokens;
    final imagePaths = <String>[];
    var enableSubagents = false;
    var allowPrivateHttp = false;
    var enableThinking = false;
    String? reasoningEffort;
    String? systemPrompt;
    String? workspace;
    String? codeMode;
    var observe = false;
    String? bashPath;
    String? browserPath;
    String? promptAssetPath;
    String? modelProfilesPath;
    String? capabilityStore;
    final capabilityIds = <String>[];
    var help = false;
    var listProfiles = false;
    var version = false;
    var jsonOutput = false;
    final promptParts = <String>[];

    for (var index = 0; index < arguments.length; index += 1) {
      final argument = arguments[index];
      if (argument == '-h' || argument == '--help') {
        help = true;
        continue;
      }
      if (argument == '--list-profiles') {
        listProfiles = true;
        continue;
      }
      if (argument == '--version') {
        version = true;
        continue;
      }
      if (argument == '--json') {
        jsonOutput = true;
        continue;
      }
      if (argument == '--subagents') {
        enableSubagents = true;
        continue;
      }
      if (argument == '--thinking') {
        enableThinking = true;
        continue;
      }
      if (argument == '--observe') {
        observe = true;
        continue;
      }
      if (argument == '--allow-private-http') {
        allowPrivateHttp = true;
        continue;
      }
      if (!argument.startsWith('--')) {
        promptParts.add(argument);
        continue;
      }
      final equals = argument.indexOf('=');
      final name = equals >= 0
          ? argument.substring(2, equals)
          : argument.substring(2);
      String takeValue() {
        if (equals >= 0) {
          return argument.substring(equals + 1);
        }
        if (index + 1 >= arguments.length) {
          throw FormatException('选项 --$name 缺少参数。');
        }
        index += 1;
        return arguments[index];
      }

      switch (name) {
        case 'provider':
          provider = cliEffectiveProvider(
            explicitFlag: takeValue(),
            environmentValue: null,
            profileDefault: null,
          );
          providerExplicit = true;
        case 'profile':
          profile = cliEffectiveProfileId(
            explicitFlag: takeValue(),
            environmentValue: null,
          );
        case 'model':
          model = takeValue();
        case 'base-url':
          baseUrl = takeValue();
        case 'api-key-env':
          apiKeyEnv = takeValue();
        case 'system':
          systemPrompt = takeValue();
        case 'reasoning-effort':
          reasoningEffort = takeValue().trim();
          if (reasoningEffort.isEmpty) {
            throw const FormatException('--reasoning-effort 不能为空。');
          }
        case 'workspace':
          workspace = takeValue().trim();
          if (workspace.isEmpty) {
            throw const FormatException('--workspace 不能为空。');
          }
        case 'code-mode':
          codeMode = takeValue().trim().toLowerCase();
          if (codeMode != 'readonly' && codeMode != 'edit') {
            throw const FormatException('--code-mode 只能是 readonly 或 edit。');
          }
        case 'bash-path':
          bashPath = takeValue().trim();
          if (bashPath.isEmpty) {
            throw const FormatException('--bash-path 不能为空。');
          }
        case 'browser-path':
          browserPath = takeValue().trim();
          if (browserPath.isEmpty) {
            throw const FormatException('--browser-path 不能为空。');
          }
        case 'prompt-assets':
          promptAssetPath = takeValue().trim();
          if (promptAssetPath.isEmpty) {
            throw const FormatException('--prompt-assets 不能为空。');
          }
        case 'model-profiles':
          modelProfilesPath = takeValue().trim();
          if (modelProfilesPath.isEmpty) {
            throw const FormatException('--model-profiles 不能为空。');
          }
        case 'capability-store':
          capabilityStore = takeValue().trim();
          if (capabilityStore.isEmpty) {
            throw const FormatException('--capability-store 不能为空。');
          }
        case 'capability-id':
          final id = takeValue().trim();
          if (id.isEmpty) {
            throw const FormatException('--capability-id 不能为空。');
          }
          capabilityIds.add(id);
        case 'context-window':
          contextWindow = _parsePositiveInt(name, takeValue());
        case 'max-output-tokens':
          maxOutputTokens = _parseNonNegativeInt(name, takeValue());
        case 'image':
          final value = takeValue().trim();
          if (value.isEmpty) {
            throw const FormatException('--image 路径不能为空。');
          }
          imagePaths.add(value);
        default:
          throw FormatException('未知选项 --$name。');
      }
    }

    if (model != null && model.trim().isEmpty) {
      throw const FormatException('--model 不能为空。');
    }
    if (systemPrompt != null && systemPrompt.trim().isEmpty) {
      throw const FormatException('--system 不能为空。');
    }
    if (jsonOutput && !listProfiles && !help) {
      throw const FormatException('--json 仅可与 --list-profiles 一起使用。');
    }
    if ((capabilityStore == null) != capabilityIds.isEmpty) {
      throw const FormatException(
        '--capability-store 与 --capability-id 必须同时提供。',
      );
    }
    if (capabilityIds.length > 8) {
      throw const FormatException('--capability-id 最多 8 个。');
    }
    return _Options(
      provider: provider,
      providerExplicit: providerExplicit,
      profile: profile,
      model: model?.trim(),
      baseUrl: baseUrl?.trim(),
      apiKeyEnv: apiKeyEnv?.trim(),
      contextWindow: contextWindow,
      maxOutputTokens: maxOutputTokens,
      imagePaths: List.unmodifiable(imagePaths),
      enableSubagents: enableSubagents,
      allowPrivateHttp: allowPrivateHttp,
      enableThinking: enableThinking,
      reasoningEffort: reasoningEffort,
      systemPrompt: systemPrompt,
      workspace: workspace,
      codeMode: codeMode,
      observe: observe,
      bashPath: bashPath,
      browserPath: browserPath,
      promptAssetPath: promptAssetPath,
      modelProfilesPath: modelProfilesPath,
      capabilityStore: capabilityStore,
      capabilityIds: List.unmodifiable(capabilityIds),
      prompt: promptParts.isEmpty ? null : promptParts.join(' '),
      help: help,
      listProfiles: listProfiles,
      version: version,
      jsonOutput: jsonOutput,
    );
  }

  static int _parsePositiveInt(String name, String value) {
    final parsed = int.tryParse(value);
    if (parsed == null || parsed <= 0) {
      throw FormatException('--$name 需要正整数。');
    }
    return parsed;
  }

  static int _parseNonNegativeInt(String name, String value) {
    final parsed = int.tryParse(value);
    if (parsed == null || parsed < 0) {
      throw FormatException('--$name 需要非负整数。');
    }
    return parsed;
  }
}
