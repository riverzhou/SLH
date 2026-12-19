import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

const _defaultSystemPrompt = 'You are a helpful assistant.';

const _usage =
    '''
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
  --context-window <N>  模型最大上下文窗口，默认 1000000；只预留 --max-output-tokens
  --max-output-tokens <N> 输出预留，默认 1024
  --subagents           云端模型允许调用真实 delegate_task 子代理；本地 loopback 始终关闭
  --thinking            请求模型返回思考内容（上游标准 reasoning / thinking）；默认关闭
  --system <text>       稳定 system 指令，默认 "$_defaultSystemPrompt"
  -h, --help            显示帮助

环境变量:
  SLH_API_KEY / OPENAI_API_KEY / ANTHROPIC_API_KEY
  后两个是 provider 专用备选。loopback 上的 Strata 兼容端点可无 key。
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

  final model = options.model ?? _env('SLH_MODEL');
  if (model == null || model.isEmpty) {
    stderr.writeln('缺少 --model <id>（或环境变量 SLH_MODEL）。');
    return 64;
  }

  final apiKey = _resolveApiKey(options);
  final keyOptional =
      options.provider == 'openai' && _isLoopbackBaseUrl(options.baseUrl);
  if (!keyOptional && apiKey == null) {
    final variable =
        options.apiKeyEnv ??
        (options.provider == 'openai'
            ? 'SLH_API_KEY 或 OPENAI_API_KEY'
            : 'SLH_API_KEY 或 ANTHROPIC_API_KEY');
    stderr.writeln('缺少 API key：请设置 $variable。API key 只从环境变量读取。');
    return 64;
  }

  final ModelGateway gateway;
  try {
    gateway = _createGateway(options, model, apiKey);
  } on ArgumentError catch (error) {
    stderr.writeln('配置错误: ${error.message ?? error}');
    return 64;
  }

  final session = _ChatSession(
    gateway: gateway,
    systemPrompt: options.systemPrompt,
    budget: Budget(
      contextWindow: options.contextWindow,
      maxOutputTokens: options.maxOutputTokens,
    ),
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

  try {
    if (options.prompt != null) {
      return await session.ask(options.prompt!) ? 0 : 1;
    }
    return await _interactive(session);
  } finally {
    await sigint?.cancel();
    await _closeGateway(gateway);
  }
}

String? _resolveApiKey(_Options options) {
  final explicitName = options.apiKeyEnv;
  if (explicitName != null) {
    return _env(explicitName);
  }
  return _env('SLH_API_KEY') ??
      switch (options.provider) {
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

ModelGateway _createGateway(_Options options, String model, String? apiKey) {
  final baseUrl = options.baseUrl;
  return switch (options.provider) {
    'openai' => OpenAiResponsesGateway(
      model: model,
      apiKey: apiKey,
      baseUrl: baseUrl ?? 'https://api.openai.com/v1',
      enableSubagents:
          options.enableSubagents &&
          !_isLoopbackHost(baseUrl ?? 'https://api.openai.com/v1'),
      enableThinking: options.enableThinking,
    ),
    'anthropic' => AnthropicGateway(
      model: model,
      apiKey: apiKey!,
      baseUrl: baseUrl ?? 'https://api.anthropic.com',
      enableSubagents:
          options.enableSubagents &&
          !_isLoopbackHost(baseUrl ?? 'https://api.anthropic.com'),
      enableThinking: options.enableThinking,
    ),
    _ => throw StateError('Unknown provider: ${options.provider}'),
  };
}

Future<void> _closeGateway(ModelGateway gateway) async {
  if (gateway is OpenAiResponsesGateway) {
    await gateway.close();
  } else if (gateway is AnthropicGateway) {
    await gateway.close();
  }
}

Future<int> _interactive(_ChatSession session) async {
  final showPrompt = stdin.hasTerminal;
  final iterator = StreamIterator<String>(
    stdin.transform(utf8.decoder).transform(const LineSplitter()),
  );
  var failed = false;
  try {
    while (true) {
      if (showPrompt) {
        stdout.write('\n> ');
        await stdout.flush();
      }
      if (!await iterator.moveNext()) {
        break;
      }
      final input = iterator.current.trim();
      if (input.isEmpty) {
        continue;
      }
      if (input == ':quit' || input == ':exit' || input == ':q') {
        break;
      }
      if (!await session.ask(input)) {
        failed = true;
      }
    }
  } finally {
    await iterator.cancel();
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
  }) : _out = outSink,
       _err = errSink,
       _assembler = HarnessPromptAssembler(stableInstructions: systemPrompt);

  final ModelGateway gateway;
  final Budget budget;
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

  Future<bool> ask(String input) async {
    final userMessage = Message(
      id: 'm-${_nextId++}',
      role: MessageRole.user,
      content: input,
    );
    final AssembledPrompt prompt;
    try {
      prompt = _assembler.assemble(
        SessionState(
          id: 'slh-cli-session',
          history: [..._history, userMessage],
        ),
        budget,
      );
    } on StateError catch (error) {
      _err.writeln('[预算错误] ${error.message}');
      return false;
    }

    final cancel = CancelToken();
    _activeCancel = cancel;
    final output = StringBuffer();
    ModelCompleted? completed;
    ModelFailed? failed;
    var cancelled = false;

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
      _activeCancel = null;
    }

    if (completed != null) {
      _history
        ..add(userMessage)
        ..add(
          Message(
            id: 'm-${_nextId++}',
            role: MessageRole.assistant,
            content: output.toString(),
          ),
        );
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
    required this.model,
    required this.baseUrl,
    required this.apiKeyEnv,
    required this.contextWindow,
    required this.maxOutputTokens,
    required this.enableSubagents,
    required this.enableThinking,
    required this.systemPrompt,
    required this.prompt,
    required this.help,
  });

  final String provider;
  final String? model;
  final String? baseUrl;
  final String? apiKeyEnv;
  final int contextWindow;
  final int maxOutputTokens;
  final bool enableSubagents;
  final bool enableThinking;
  final String systemPrompt;
  final String? prompt;
  final bool help;

  static _Options parse(List<String> arguments) {
    var provider = 'openai';
    String? model;
    String? baseUrl;
    String? apiKeyEnv;
    var contextWindow = 1000000;
    var maxOutputTokens = 1024;
    var enableSubagents = false;
    var enableThinking = false;
    var systemPrompt = _defaultSystemPrompt;
    var help = false;
    final promptParts = <String>[];

    for (var index = 0; index < arguments.length; index += 1) {
      final argument = arguments[index];
      if (argument == '-h' || argument == '--help') {
        help = true;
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
          final raw = takeValue().trim().toLowerCase();
          provider = switch (raw) {
            'openai' || 'openai-responses' => 'openai',
            'anthropic' => 'anthropic',
            _ => throw FormatException(
              '未知 provider "$raw"；只能是 openai 或 anthropic。',
            ),
          };
        case 'model':
          model = takeValue();
        case 'base-url':
          baseUrl = takeValue();
        case 'api-key-env':
          apiKeyEnv = takeValue();
        case 'system':
          systemPrompt = takeValue();
        case 'context-window':
          contextWindow = _parsePositiveInt(name, takeValue());
        case 'max-output-tokens':
          maxOutputTokens = _parseNonNegativeInt(name, takeValue());
        default:
          throw FormatException('未知选项 --$name。');
      }
    }

    if (model != null && model.trim().isEmpty) {
      throw const FormatException('--model 不能为空。');
    }
    if (systemPrompt.trim().isEmpty) {
      throw const FormatException('--system 不能为空。');
    }
    return _Options(
      provider: provider,
      model: model?.trim(),
      baseUrl: baseUrl?.trim(),
      apiKeyEnv: apiKeyEnv?.trim(),
      contextWindow: contextWindow,
      maxOutputTokens: maxOutputTokens,
      enableSubagents: enableSubagents,
      enableThinking: enableThinking,
      systemPrompt: systemPrompt,
      prompt: promptParts.isEmpty ? null : promptParts.join(' '),
      help: help,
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
