import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

String _clipUtf16Head(String text, int maxChars) {
  if (text.length <= maxChars) return text;
  if (maxChars <= 0) return '';
  var end = maxChars;
  final lastUnit = text.codeUnitAt(end - 1);
  if (lastUnit >= 0xD800 && lastUnit <= 0xDBFF) end--;
  return text.substring(0, end);
}

const _usage = '''
Usage: dart run apps/slh_app/bin/slh_quality.dart --model <id> [options]

在固定语料上对比 baseline / summary / truncation / combined 四个 arm。
凭真实 provider 返回结果评分；需要从环境变量提供 API key，不打印或落盘 key。

  --corpus <path>        语料 JSON，默认 tool/quality_corpus.json
  --report <path>        报告 JSON，默认 tool/quality_reports/latest.json
  --arms <csv>           baseline,summary,truncation,combined（默认全部）
  --provider <openai|anthropic>
  --base-url <url>       API root
  --model <id>
  --api-key-env <NAME>   指定 key 环境变量（默认 SLH_API_KEY/provider 专用）
  --repeat <N>           重复次数（默认取语料 conditions.requiredRepeats）
  --allow-private-http   显式允许私有网段 Strata 的明文 HTTP 端点
  --reasoning-effort <e> OpenAI reasoning effort（如低/高/xhigh；max 归一为 xhigh）
  --help
''';

enum _Arm { baseline, summary, truncation, combined }

extension on _Arm {
  bool get usesSummary => this == _Arm.summary || this == _Arm.combined;
  bool get usesTruncation => this == _Arm.truncation || this == _Arm.combined;
}

Future<void> main(List<String> arguments) async {
  try {
    exitCode = await _run(arguments);
  } catch (error) {
    stderr.writeln('slh_quality: $error');
    exitCode = 64;
  }
}

Future<int> _run(List<String> arguments) async {
  final options = _Options.parse(arguments);
  if (options.help) {
    stdout.write(_usage);
    return 0;
  }
  final model = options.model;
  if (model == null || model.trim().isEmpty) {
    throw const FormatException('--model is required.');
  }
  final corpus = jsonDecode(
    File(options.corpus).readAsStringSync(),
  ) as Map<String, Object?>;
  final conditions = (corpus['conditions']! as Map).cast<String, Object?>();
  final tasks = (corpus['tasks']! as List).cast<Map<String, Object?>>();
  final systemPrompt = corpus['systemPrompt']! as String;
  final budget = Budget(
    contextWindow: conditions['contextWindow']! as int,
    maxOutputTokens: conditions['maxOutputTokens']! as int,
  );
  final summaryConfig = ContextStrategyConfig(
    rollingSummaryEnabled: true,
    summaryThresholdRatio: conditions['summaryThresholdRatio']! as double,
    keepRecentMessages: conditions['keepRecentMessages']! as int,
  );
  final truncationPolicy = ToolOutputTruncationPolicy(
    enabled: true,
    maxCharacters: conditions['toolMaxCharacters']! as int,
  );
  final apiKey = _apiKey(options);
  final effectiveBaseUrl =
      options.baseUrl ??
      (options.provider == 'openai'
          ? 'https://api.openai.com/v1'
          : 'https://api.anthropic.com');
  if (apiKey == null && !_isLoopback(effectiveBaseUrl)) {
    throw const FormatException(
      'Set SLH_API_KEY (or provider-specific key env) for a remote endpoint.',
    );
  }
  final gateway = _createGateway(options, model, apiKey, effectiveBaseUrl);
  if (gateway == null) {
    throw const FormatException('--provider must be openai or anthropic.');
  }
  final assembler = HarnessPromptAssembler(stableInstructions: systemPrompt);
  const truncator = ToolOutputTruncator();
  final neutralUsage = Usage(
    promptTokens: TokenCount.zero,
    completionTokens: TokenCount.zero,
  );

  try {
    final records = <Map<String, Object?>>[];
    final repeatCount =
        options.repeat ?? conditions['requiredRepeats'] as int? ?? 1;
    final maxMainTokensPerRepeat =
        conditions['maxMainTokensPerRepetition'] as int?;
    var mainTokensUsed = 0;
    var mainTokensThisRepeat = 0;
    var stoppedForBudget = false;
    ContextManager contextManagerFactory(ContextStrategyConfig config) {
      if (gateway is OpenAiResponsesGateway) {
        return gateway.createContextManager(
          config: config,
          budget: budget,
          systemPrompt: systemPrompt,
        );
      }
      if (gateway is AnthropicGateway) {
        return gateway.createContextManager(
          config: config,
          budget: budget,
          systemPrompt: systemPrompt,
        );
      }
      throw StateError('Unsupported quality gateway.');
    }

    repetitions:
    for (var repeat = 1; repeat <= repeatCount; repeat += 1) {
      mainTokensThisRepeat = 0;
      for (final task in tasks) {
        for (final arm in options.arms) {
          if (maxMainTokensPerRepeat != null &&
              mainTokensThisRepeat >= maxMainTokensPerRepeat) {
            stoppedForBudget = true;
            break repetitions;
          }
          final record = await _runTask(
            task: task,
            arm: arm,
            repeat: repeat,
            gateway: gateway,
            contextManagerFactory: contextManagerFactory,
            assembler: assembler,
            budget: budget,
            systemPrompt: systemPrompt,
            summaryConfig: summaryConfig,
            truncationPolicy: truncationPolicy,
            truncator: truncator,
            neutralUsage: neutralUsage,
          );
          records.add(record);
          final usage = record['usage'] as Map<String, Object?>?;
          if (usage != null) {
            final spent =
                (usage['prompt'] as int? ?? 0) +
                (usage['completion'] as int? ?? 0);
            mainTokensUsed += spent;
            mainTokensThisRepeat += spent;
          }
          stdout.writeln(
            'r$repeat ${record['task']} · ${record['arm']} · '
            '${record['passed'] == true ? 'PASS' : 'FAIL'}'
            '${record['error'] == null ? '' : ' · ${record['error']}'}',
          );
        }
      }
    }

    final gate = _gate(
      tasks: tasks,
      records: records,
      conditions: conditions,
      repeatCount: repeatCount,
    );
    final report = <String, Object?>{
      'schemaVersion': 2,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'provider': options.provider,
      'model': model,
      'baseUrl': effectiveBaseUrl,
      'corpus': options.corpus,
      'corpusVersion': corpus['version'],
      'conditions': conditions,
      'sampleSize': tasks.length,
      'repeatCount': repeatCount,
      'requiredRepeats': conditions['requiredRepeats'] as int? ?? 1,
      'mainTokensUsed': mainTokensUsed,
      'maxMainTokensPerRepetition': maxMainTokensPerRepeat,
      'stoppedForBudget': stoppedForBudget,
      'arms': [for (final arm in options.arms) arm.name],
      'records': records,
      'gate': gate,
      'notes': [
        'Paired within-task comparison only; do not claim general compression quality from this small smoke corpus.',
        'Summary/summarizer usage is not included in main-response usage records.',
        'No approved sampling seed/temperature is exposed; repeated runs are required to estimate variance.',
        'maxPassRateDropPercent and minTasksForDecision are proposed strict gate inputs, not user-ratified thresholds.',
      ],
    };
    final reportFile = File(options.report);
    reportFile.parent.createSync(recursive: true);
    reportFile.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(report)}\n',
    );
    stdout.writeln('\nReport: ${reportFile.path}');
    stdout.writeln(
      'Gate: ${gate['decision']} · ${gate['reason']} · '
      'baseline ${gate['baselinePassRate']}',
    );
    for (final entry in (gate['arms']! as List).cast<Map<String, Object?>>()) {
      stdout.writeln(
        '  ${entry['arm']}: passRate=${entry['passRate']} '
        'drop=${entry['passRateDropPercent']}% '
        'hardRegressions=${entry['hardRegressions']}',
      );
    }
    return 0;
  } finally {
    if (gateway is OpenAiResponsesGateway) {
      await gateway.close();
    } else if (gateway is AnthropicGateway) {
      await gateway.close();
    }
  }
}

Future<Map<String, Object?>> _runTask({
  required Map<String, Object?> task,
  required _Arm arm,
  required int repeat,
  required ModelGateway gateway,
  required ContextManager Function(ContextStrategyConfig config)
  contextManagerFactory,
  required PromptAssembler assembler,
  required Budget budget,
  required String systemPrompt,
  required ContextStrategyConfig summaryConfig,
  required ToolOutputTruncationPolicy truncationPolicy,
  required ToolOutputTruncator truncator,
  required Usage neutralUsage,
}) async {
  final taskId = task['id']! as String;
  final rawMessages = (task['messages']! as List).cast<Map<String, Object?>>();
  final toolOutputIndex = task['toolOutputIndex'] as int?;
  final messages = <Message>[];
  final truncation = <String, Object?>{};
  for (var index = 0; index < rawMessages.length; index += 1) {
    var content = rawMessages[index]['content']! as String;
    if (arm.usesTruncation && index == toolOutputIndex) {
      final before = content.length;
      content = truncator.truncate(content, truncationPolicy);
      truncation['beforeChars'] = before;
      truncation['afterChars'] = content.length;
      truncation['changed'] = before != content.length;
    }
    messages.add(
      Message(
        id: '$taskId-m${index + 1}',
        role: rawMessages[index]['role'] == 'assistant'
            ? MessageRole.assistant
            : MessageRole.user,
        content: content,
      ),
    );
  }

  final record = <String, Object?>{
    'task': taskId,
    'repeat': repeat,
    'category': task['category'],
    'arm': arm.name,
    'passed': false,
    'completed': false,
    'error': null,
    'failures': <String>[],
    'answer': null,
    'ttftMs': null,
    'latencyMs': null,
    'usage': null,
    'promptTokens': null,
    'availablePromptTokens': budget.availablePromptTokens,
    'compression': null,
    'truncation': truncation.isEmpty ? null : truncation,
  };
  var history = messages;
  if (arm.usesSummary) {
    try {
      final manager = contextManagerFactory(summaryConfig);
      final compressed = await manager.maybeCompress(history, neutralUsage);
      history = List<Message>.of(compressed.messages);
      record['compression'] = {
        'wasCompressed': compressed.wasCompressed,
        'beforeTokens': compressed.beforeTokens.value,
        'afterTokens': compressed.afterTokens.value,
        'savedTokens': compressed.tokenDelta,
        'messageCountBefore': messages.length,
        'messageCountAfter': history.length,
        'summaryPresent': history.any(
          (message) =>
              message.isUser &&
              message.content.startsWith(
                '[Summary of the earlier conversation]',
              ),
        ),
      };
      final summaries = history
          .where(
            (message) =>
                message.isUser &&
                message.content.startsWith(
                  '[Summary of the earlier conversation]',
                ),
          )
          .map((message) => message.content)
          .toList();
      if (summaries.isNotEmpty) {
        record['summaryTexts'] = summaries;
      }
    } catch (error) {
      record['error'] = 'context: $error';
      return record;
    }
  }

  final AssembledPrompt prompt;
  try {
    prompt = assembler.assemble(
      SessionState(id: taskId, history: history),
      budget,
    );
  } catch (error) {
    record['error'] = 'assemble: $error';
    return record;
  }
  record['promptTokens'] = prompt.promptTokens.value;

  final stopwatch = Stopwatch()..start();
  final answer = StringBuffer();
  ModelCompleted? completed;
  String? streamError;
  try {
    await for (final event
        in gateway.stream(prompt, null).timeout(const Duration(seconds: 150))) {
      if (event is ModelTextDelta) {
        record['ttftMs'] ??= stopwatch.elapsedMilliseconds;
        answer.write(event.text);
      } else if (event is ModelCompleted) {
        completed = event;
      } else if (event is ModelFailed) {
        streamError = '${event.code}: ${event.message}';
      } else if (event is ModelCancelled) {
        streamError = 'cancelled: ${event.reason}';
      }
    }
  } catch (error) {
    streamError = 'stream: $error';
  }
  stopwatch.stop();
  final text = answer.toString();
  record['answer'] = _clipUtf16Head(text, 4000);
  record['latencyMs'] = stopwatch.elapsedMilliseconds;
  record['completed'] = completed != null && streamError == null;
  record['error'] = streamError;
  final usage = completed?.usage;
  if (usage != null) {
    record['usage'] = {
      'prompt': usage.promptTokens.value,
      'completion': usage.completionTokens.value,
      'cached': usage.cachedPromptTokens?.value,
      'sources': [
        usage.promptTokens.source.name,
        usage.completionTokens.source.name,
        if (usage.cachedPromptTokens != null)
          usage.cachedPromptTokens!.source.name,
      ],
    };
  }
  final failures = _grade(text, task);
  record['failures'] = failures;
  record['passed'] =
      completed != null && streamError == null && failures.isEmpty;
  return record;
}

List<String> _grade(String answer, Map<String, Object?> task) {
  final failures = <String>[];
  final lower = answer.toLowerCase();
  for (final required
      in (task['required'] as List? ?? const []).cast<String>()) {
    if (!lower.contains(required.toLowerCase())) {
      failures.add('missing:$required');
    }
  }
  for (final forbidden
      in (task['forbidden'] as List? ?? const []).cast<String>()) {
    if (lower.contains(forbidden.toLowerCase())) {
      failures.add('forbidden:$forbidden');
    }
  }
  final fields = (task['jsonFields'] as List? ?? const []).cast<String>();
  if (fields.isNotEmpty) {
    final value = _extractJson(answer);
    if (value is! Map) {
      failures.add('json:not-an-object');
    } else {
      for (final field in fields) {
        if (!value.containsKey(field)) {
          failures.add('json:missing-field:$field');
        }
      }
    }
  }
  return failures;
}

Object? _extractJson(String answer) {
  var text = answer.trim();
  final fence = RegExp(r'^```[A-Za-z0-9_-]*\s*([\s\S]*?)\s*```$')
      .firstMatch(text);
  if (fence != null) {
    text = fence.group(1)!.trim();
  }
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end <= start) {
    return null;
  }
  try {
    return jsonDecode(text.substring(start, end + 1));
  } on FormatException {
    return null;
  }
}

Map<String, Object?> _gate({
  required List<Map<String, Object?>> tasks,
  required List<Map<String, Object?>> records,
  required Map<String, Object?> conditions,
  required int repeatCount,
}) {
  double rate(String arm) {
    final armRecords = records.where((record) => record['arm'] == arm).toList();
    if (armRecords.isEmpty) return 0;
    final passed = armRecords
        .where((record) => record['passed'] == true)
        .length;
    return passed / armRecords.length;
  }

  final baselineByTask = {
    for (final record in records)
      if (record['arm'] == 'baseline')
        '${record['task']}|${record['repeat']}': record,
  };
  final baselinePassRate = rate('baseline');
  final maxDrop = (conditions['maxPassRateDropPercent']! as num).toDouble();
  final minimumTasks = conditions['minTasksForDecision']! as int;
  final arms = <Map<String, Object?>>[];
  for (final arm in records.map((record) => record['arm']! as String).toSet()) {
    if (arm == 'baseline') continue;
    var hardRegressions = 0;
    var paired = 0;
    for (final record in records.where((record) => record['arm'] == arm)) {
      final baseline = baselineByTask['${record['task']}|${record['repeat']}'];
      if (baseline == null) continue;
      paired += 1;
      if (baseline['passed'] == true && record['passed'] != true) {
        hardRegressions += 1;
      }
    }
    final armRate = rate(arm);
    final drop = (baselinePassRate - armRate) * 100;
    final armRecords = records.where((record) => record['arm'] == arm).toList();
    final passedCount = armRecords
        .where((record) => record['passed'] == true)
        .length;
    final overallFailures = paired - passedCount;
    final allowedOverallFailures = (paired * maxDrop / 100).floor();
    final summaryArm = arm == 'summary' || arm == 'combined';
    final truncationArm = arm == 'truncation' || arm == 'combined';
    final expectedSummaryApplications = summaryArm
        ? armRecords
              .where((record) => record['category'] == 'long_history')
              .length
        : 0;
    final summaryApplications = summaryArm
        ? armRecords
              .where(
                (record) =>
                    (record['compression']
                        as Map<String, Object?>?)?['summaryPresent'] ==
                    true,
              )
              .length
        : 0;
    final expectedTruncationApplications = truncationArm
        ? armRecords
              .where((record) => record['category'] == 'large_tool_output')
              .length
        : 0;
    final truncationApplications = truncationArm
        ? armRecords
              .where(
                (record) =>
                    (record['truncation']
                        as Map<String, Object?>?)?['changed'] ==
                    true,
              )
              .length
        : 0;
    final applicationComplete =
        (!summaryArm ||
            (expectedSummaryApplications > 0 &&
                summaryApplications == expectedSummaryApplications)) &&
        (!truncationArm ||
            (expectedTruncationApplications > 0 &&
                truncationApplications == expectedTruncationApplications));
    arms.add({
      'arm': arm,
      'pairedTasks': paired,
      'passRate': double.parse(armRate.toStringAsFixed(4)),
      'passRateDropPercent': double.parse(drop.toStringAsFixed(2)),
      'hardRegressions': hardRegressions,
      'overallFailures': overallFailures,
      'allowedOverallFailures': allowedOverallFailures,
      'summaryApplications': summaryApplications,
      'expectedSummaryApplications': expectedSummaryApplications,
      'truncationApplications': truncationApplications,
      'expectedTruncationApplications': expectedTruncationApplications,
      'strategyApplicationComplete': applicationComplete,
      'passesProposedZeroDropGate':
          hardRegressions == 0 &&
          overallFailures <= allowedOverallFailures &&
          armRate >= baselinePassRate &&
          applicationComplete,
    });
  }
  final String decision;
  final String reason;
  final failedArms = arms.any(
    (arm) => arm['passesProposedZeroDropGate'] != true,
  );
  final requiredRepeats = conditions['requiredRepeats'] as int? ?? 1;
  if (failedArms) {
    decision = 'gate_not_met';
    final applicationMissing = arms.any(
      (arm) => arm['strategyApplicationComplete'] != true,
    );
    reason =
        '${applicationMissing ? 'a strategy did not actually apply at every expected long-history/tool-output task' : 'one or more arms regressed a hard constraint or lost pass rate'}'
        '${tasks.length < minimumTasks || repeatCount < requiredRepeats ? '; sample/repeats also below the minimum' : ''}';
  } else if (tasks.length < minimumTasks || repeatCount < requiredRepeats) {
    decision = 'evidence_insufficient';
    reason =
        '${tasks.length} tasks × $repeatCount repeats is below the proposed minimum ($minimumTasks tasks × $requiredRepeats repeats); compression stays off';
  } else if (baselinePassRate < 0.8) {
    decision = 'evidence_insufficient';
    reason = 'baseline pass rate is below 0.8; fix corpus/task clarity first';
  } else {
    decision = 'gate_met';
    reason = 'all arms meet the configured drop/hard-regression and strategy-application gates; changing defaults still needs user approval';
  }
  return {
    'baselinePassRate': double.parse(baselinePassRate.toStringAsFixed(4)),
    'maxPassRateDropPercent': maxDrop,
    'minTasksForDecision': minimumTasks,
    'sampleSize': tasks.length,
    'repeatCount': repeatCount,
    'requiredRepeats': requiredRepeats,
    'arms': arms,
    'decision': decision,
    'reason': reason,
  };
}

String? _apiKey(_Options options) {
  final names = [
    if (options.apiKeyEnv != null) options.apiKeyEnv!,
    'SLH_API_KEY',
    options.provider == 'openai' ? 'OPENAI_API_KEY' : 'ANTHROPIC_API_KEY',
  ];
  for (final name in names) {
    final value = Platform.environment[name]?.trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

bool _isLoopback(String baseUrl) {
  final host = Uri.tryParse(baseUrl)?.host;
  return host == 'localhost' || host == '127.0.0.1' || host == '::1';
}

ModelGateway? _createGateway(
  _Options options,
  String model,
  String? apiKey,
  String baseUrl,
) {
  return switch (options.provider) {
    'openai' => OpenAiResponsesGateway(
      model: model,
      apiKey: apiKey,
      baseUrl: baseUrl,
      enableThinking: options.reasoningEffort != null,
      reasoningEffort: switch (options.reasoningEffort) {
        'max' => 'xhigh',
        final effort => effort,
      },
      allowPrivateHttp: options.allowPrivateHttp,
    ),
    'anthropic' => AnthropicGateway(
      model: model,
      apiKey: apiKey ?? '',
      baseUrl: baseUrl,
      allowPrivateHttp: options.allowPrivateHttp,
    ),
    _ => null,
  };
}

final class _Options {
  const _Options({
    required this.corpus,
    required this.report,
    required this.arms,
    required this.provider,
    required this.model,
    required this.baseUrl,
    required this.apiKeyEnv,
    required this.help,
    this.repeat,
    required this.allowPrivateHttp,
    required this.reasoningEffort,
  });

  final String corpus;
  final String report;
  final List<_Arm> arms;
  final String provider;
  final String? model;
  final String? baseUrl;
  final String? apiKeyEnv;
  final bool help;
  final int? repeat;
  final bool allowPrivateHttp;
  final String? reasoningEffort;

  static _Options parse(List<String> arguments) {
    var corpus = 'tool/quality_corpus.json';
    var report = 'tool/quality_reports/latest.json';
    var arms = _Arm.values.toList();
    var provider = 'openai';
    String? model;
    String? baseUrl;
    String? apiKeyEnv;
    var help = false;
    int? repeat;
    var allowPrivateHttp = false;
    String? reasoningEffort;
    for (var index = 0; index < arguments.length; index += 1) {
      final argument = arguments[index];
      if (argument == '--help' || argument == '-h') {
        help = true;
        continue;
      }
      String takeValue() {
        if (index + 1 >= arguments.length) {
          throw FormatException('$argument needs a value.');
        }
        index += 1;
        return arguments[index];
      }

      switch (argument) {
        case '--corpus':
          corpus = takeValue();
        case '--report':
          report = takeValue();
        case '--arms':
          final names = takeValue().split(',').map((name) => name.trim());
          arms = [
            for (final name in names)
              _Arm.values.firstWhere(
                (arm) => arm.name == name,
                orElse: () => throw FormatException('Unknown arm: $name'),
              ),
          ];
        case '--provider':
          provider = takeValue();
        case '--model':
          model = takeValue();
        case '--base-url':
          baseUrl = takeValue();
        case '--api-key-env':
          apiKeyEnv = takeValue();
        case '--repeat':
          repeat = int.tryParse(takeValue());
          if (repeat == null || repeat < 1) {
            throw const FormatException('--repeat must be a positive integer.');
          }
        case '--allow-private-http':
          allowPrivateHttp = true;
        case '--reasoning-effort':
          reasoningEffort = takeValue();
        default:
          throw FormatException('Unknown option $argument.');
      }
    }
    return _Options(
      corpus: corpus,
      report: report,
      arms: arms,
      provider: provider,
      model: model,
      baseUrl: baseUrl,
      apiKeyEnv: apiKeyEnv,
      help: help,
      repeat: repeat,
      allowPrivateHttp: allowPrivateHttp,
      reasoningEffort: reasoningEffort,
    );
  }
}
