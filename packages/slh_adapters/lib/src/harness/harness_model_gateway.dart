import 'dart:convert' show jsonEncode;
import 'dart:typed_data' show Uint8List;

import 'package:agentic_harness/agentic_harness.dart' as harness;
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

import 'slh_token_estimator.dart';
import '../strategies/tool_output_truncator.dart';
import '../code/slh_agent_tool.dart';

/// Adapts agentic_harness's streaming Runner to SLH's [ModelGateway].
///
/// The model client is supplied by the caller (step 4 wires the OpenAI
/// Responses and Anthropic gateways into this constructor). With
/// [enableSubagents] false this gateway runs one plain-text turn: no tools, no
/// handoffs, no background tasks. With it true — the cloud-model mode — the
/// only tool exposed is `delegate_task`, backed by upstream `SubagentTool`.
/// Its child uses a fresh context, shares the same cloud `ModelClient`, and
/// runs in the foreground. Handoffs, background-resident agents, MCP and tool
/// search stay disabled; Runner's own context compaction is always disabled so
/// prompt/context policies stay under SLH's contracts.
///
/// It calls `Runner.run`, consumes `AgentRun.events`, exhaustively maps the
/// sealed `RunEvent` stream, and relies on the injected `ModelClient.stream`.
/// User messages may carry raster [MessageImage] attachments, which are
/// forwarded as provider-neutral image blocks. Assistant and tool-role
/// messages remain text-only; an unsupported prompt produces a terminal
/// [ModelFailed] without invoking the model.
final class HarnessModelGateway implements ModelGateway {
  HarnessModelGateway({
    required this.modelClient,
    this.agentName = 'super-light-harness',
    this.tokenEstimator = const SlhTokenEstimator(),
    this.enableSubagents = false,
    this.enableThinking = false,
    this.toolOutputPolicyProvider,
    List<SlhAgentTool> codeTools = const [],
  }) {
    if (agentName.trim().isEmpty) {
      throw ArgumentError.value(
        agentName,
        'agentName',
        'Agent name must not be empty.',
      );
    }
    if (enableSubagents) {
      _subagentTool = _TruncatingSubagentTool(
        policyProvider: toolOutputPolicyProvider,
        agent: harness.AgentSpec(
          name: _subagentName,
          instructions: _subagentInstructions,
          model: modelClient,
          settings: enableThinking
              ? const harness.ModelSettings(
                  thinking: harness.ThinkingConfig(enabled: true),
                )
              : const harness.ModelSettings(),
        ),
        name: _subagentToolName,
        description:
            'Delegate a self-contained side task to a fresh-context subagent '
            'and wait for its concise result. Use only when a separate '
            'focused pass helps; the subagent cannot see this conversation.',
        config: const harness.RunConfig(
          maxTurns: 3,
          context: harness.ContextPolicy.disabled,
        ),
      );
    }
    final seenToolNames = <String>{if (enableSubagents) _subagentToolName};
    for (final tool in codeTools) {
      if (!seenToolNames.add(tool.spec.name)) {
        throw ArgumentError.value(
          tool.spec.name,
          'codeTools',
          'Duplicate or reserved tool name.',
        );
      }
    }
    _codeTools = List.unmodifiable(
      codeTools.map(
        (tool) => _SlhHarnessToolAdapter(tool, toolOutputPolicyProvider),
      ),
    );
  }

  final harness.ModelClient modelClient;
  final String agentName;
  final SlhTokenEstimator tokenEstimator;
  final bool enableSubagents;
  final bool enableThinking;
  final ToolOutputTruncationPolicy Function()? toolOutputPolicyProvider;
  harness.SubagentTool? _subagentTool;
  late final List<harness.HarnessTool> _codeTools;

  static const String _subagentToolName = 'delegate_task';
  static const String _subagentName = 'slh-subagent';
  static const String _subagentInstructions =
      'You are a focused subagent of Super Light Harness. Complete the '
      'self-contained task in the brief with concrete, concise findings. '
      'You cannot see the parent conversation; do not ask follow-up questions.';

  @override
  TokenCount countTokens(String text) => tokenEstimator.countTokens(text);

  @override
  Stream<ModelEvent> stream(
    AssembledPrompt prompt,
    CancelToken? cancel,
  ) async* {
    if (cancel?.isCancelled ?? false) {
      yield const ModelCancelled(reason: 'Cancelled before start.');
      return;
    }

    final _HarnessConversation conversation;
    try {
      conversation = _toHarnessConversation(prompt.messages);
    } on _InvalidPrompt catch (error) {
      yield ModelFailed(message: error.message, code: error.code);
      return;
    }

    final upstreamCancel = harness.CancelToken();
    void relayCancel() {
      upstreamCancel.cancel('Cancelled by SLH.');
    }

    cancel?.addListener(relayCancel);
    final observedClient = _ObservingModelClient(modelClient);
    final tools = <harness.HarnessTool>[..._codeTools, ?_subagentTool];
    final permissions = tools.isEmpty
        ? const harness.PermissionPolicy()
        : harness.PermissionPolicy(
            rules: [
              if (enableSubagents)
                harness.PermissionRule(
                  _subagentToolName,
                  harness.PermissionBehavior.allow,
                ),
              // Only tools explicitly supplied by the composition root are
              // allowed here. Read-only code tools are safe by annotation;
              // write/bash tools are supplied only after the explicit
              // SLH_CODE_MODE=edit consent in the app bootstrap.
              for (final tool in _codeTools)
                harness.PermissionRule(
                  tool.name,
                  harness.PermissionBehavior.allow,
                ),
            ],
          );
    final spec = harness.AgentSpec(
      name: agentName,
      instructions: prompt.systemPrompt,
      model: observedClient,
      settings: harness.ModelSettings(
        maxOutputTokens: prompt.budget.maxOutputTokens,
        thinking: enableThinking
            ? const harness.ThinkingConfig(enabled: true)
            : null,
      ),
      tools: tools,
      permissions: permissions,
    );
    final runConfig = tools.isEmpty
        ? const harness.RunConfig(
            maxTurns: 1,
            context: harness.ContextPolicy.disabled,
          )
        : const harness.RunConfig(
            maxTurns: 8,
            context: harness.ContextPolicy.disabled,
            maxSubagentDepth: 1,
          );

    var terminalSent = false;
    Usage? reportedUsage;
    ModelFailed? failure;
    final subagentTaskIds = <String>{};
    final toolCallIds = <String>{};

    try {
      final run = const harness.Runner().run(
        spec,
        history: conversation.history,
        input: conversation.input,
        config: runConfig,
        cancel: upstreamCancel,
      );

      await for (final event in run.events) {
        switch (event) {
          case harness.TextDelta(:final text):
            if (text.isNotEmpty && !terminalSent) {
              yield ModelTextDelta(text);
            }
          case harness.ThinkingDelta(:final text):
            if (text.isNotEmpty && !terminalSent) {
              yield ModelThinkingDelta(text);
            }
          case harness.UsageUpdated(:final total):
            // A client that does not report usage still has a numeric default
            // in the vendor type. Never turn that into a provider-reported 0.
            if (modelClient.capabilities.reportsUsage) {
              reportedUsage = _fromHarnessUsage(total);
            }
          case harness.ToolCallStarted(
            :final toolUseId,
            :final name,
            :final input,
            :final displayLabel,
          ):
            if (!terminalSent) {
              final isSubagent =
                  _subagentTool != null && name == _subagentToolName;
              toolCallIds.add(toolUseId);
              yield ModelToolCallStarted(
                toolCallId: toolUseId,
                name: name,
                label: isSubagent ? _subagentLabel(input) : displayLabel,
                detail: _toolDetail(
                  input,
                  isSubagent: isSubagent,
                  toolName: name,
                ),
              );
              if (isSubagent) {
                subagentTaskIds.add(toolUseId);
                yield ModelSubagentStarted(
                  taskId: toolUseId,
                  label: _subagentLabel(input),
                );
              }
            }
          case harness.ToolProgress(:final toolUseId, :final message):
            if (!terminalSent && subagentTaskIds.contains(toolUseId)) {
              yield ModelSubagentProgress(taskId: toolUseId, message: message);
            }
          case harness.ToolResultEvent(
            :final toolUseId,
            :final isError,
            :final content,
            :final structured,
          ):
            if (!terminalSent) {
              final wasSubagent = subagentTaskIds.remove(toolUseId);
              final wasToolCall = toolCallIds.remove(toolUseId);
              if (wasToolCall) {
                yield ModelToolCallFinished(
                  toolCallId: toolUseId,
                  failed: isError,
                  output: content.trim().isEmpty ? null : content.trim(),
                  images: _toolResultImages(structured),
                );
              }
              if (wasSubagent) {
                yield ModelSubagentFinished(
                  taskId: toolUseId,
                  failed: isError,
                  resultSummary: _subagentResult(content),
                );
              }
            }
          case harness.RunError(
            :final message,
            :final errorClass,
            :final error,
          ):
            failure = ModelFailed(
              message: message,
              code: errorClass.name,
              retryable: error is harness.HarnessError && error.isRetryable,
            );
          case harness.RunCompleted(:final stopReason):
            if (terminalSent) {
              continue;
            }
            terminalSent = true;
            yield _terminalEvent(
              stopReason: stopReason,
              modelStopReason: observedClient.lastModelStopReason,
              usage: reportedUsage,
              failure: failure,
            );
          default:
            // RunStarted, TurnStarted, ThinkingDelta, retries, background
            // task events and other sealed RunEvent variants are ignored.
            break;
        }
      }
    } on harness.CancelledException catch (error) {
      if (!terminalSent) {
        terminalSent = true;
        yield ModelCancelled(reason: error.reason);
      }
    } catch (error) {
      if (!terminalSent) {
        terminalSent = true;
        final harnessError = error is harness.HarnessError ? error : null;
        yield ModelFailed(
          message:
              harnessError?.message ?? 'Unexpected error: ${error.runtimeType}',
          code: harness.classifyError(error).name,
          retryable: harnessError?.isRetryable ?? false,
        );
      }
    } finally {
      if (!terminalSent) {
        upstreamCancel.cancel(
          'SLH stream subscription ended before completion.',
        );
      }
      cancel?.removeListener(relayCancel);
    }

    if (!terminalSent) {
      yield failure ??
          ModelFailed(
            message: 'The harness run ended without a terminal event.',
            code: 'missing_terminal_event',
          );
    }
  }

  ModelEvent _terminalEvent({
    required harness.StopReason stopReason,
    required harness.ModelStopReason? modelStopReason,
    required Usage? usage,
    required ModelFailed? failure,
  }) {
    return switch (stopReason) {
      harness.StopReason.endTurn => ModelCompleted(
        finishReason: _finishReasonOf(modelStopReason),
        usage: usage,
      ),
      harness.StopReason.refusal => ModelCompleted(
        finishReason: FinishReason.refusal,
        usage: usage,
      ),
      harness.StopReason.cancelled => const ModelCancelled(
        reason: 'Cancelled through the harness run.',
      ),
      harness.StopReason.error =>
        failure ??
            ModelFailed(
              message: 'The harness run ended with an error.',
              code: 'run_error',
            ),
      harness.StopReason.maxTurns => ModelFailed(
        message: 'The harness run reached its turn limit.',
        code: 'max_turns',
      ),
      harness.StopReason.budget => ModelFailed(
        message: 'The harness run exhausted its budget.',
        code: 'budget',
      ),
      harness.StopReason.timeout => ModelFailed(
        message: 'The harness run timed out.',
        code: 'timeout',
        retryable: true,
      ),
      harness.StopReason.interrupted => ModelFailed(
        message:
            'The harness run was interrupted and cannot be resumed by '
            'the v1 plain-text gateway.',
        code: 'interrupted',
      ),
    };
  }

  static FinishReason _finishReasonOf(harness.ModelStopReason? reason) {
    return switch (reason) {
      harness.ModelStopReason.maxTokens => FinishReason.length,
      harness.ModelStopReason.refusal => FinishReason.refusal,
      _ => FinishReason.stop,
    };
  }

  static String _subagentLabel(Map<String, Object?> input) {
    final task = '${input['task'] ?? ''}'.trim();
    if (task.isEmpty) {
      return '子代理任务';
    }
    final line = task.split('\n').first.trim().replaceAll(RegExp(r'\s+'), ' ');
    final runes = line.runes.toList(growable: false);
    return runes.length <= 46
        ? line
        : '${String.fromCharCodes(runes.take(46))}…';
  }

  static String? _subagentResult(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final line = trimmed
        .split('\n')
        .first
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    final runes = line.runes.toList(growable: false);
    return runes.length <= 140
        ? line
        : '${String.fromCharCodes(runes.take(140))}…';
  }

  static String? _toolDetail(
    Map<String, Object?> input, {
    required bool isSubagent,
    required String toolName,
  }) {
    if (isSubagent) {
      final task = input['task'];
      if (task is String && task.trim().isNotEmpty) {
        return task.trim();
      }
    }
    if (input.isEmpty) return null;
    if (toolName == 'browser_interact' || toolName == 'desktop_interact') {
      final redacted = Map<String, Object?>.of(input);
      if (toolName == 'browser_interact') {
        final actions = input['actions'];
        if (actions is List) {
          redacted['actions'] = [
            for (final action in actions)
              if (action is Map)
                {
                  for (final entry in action.entries)
                    if (entry.key == 'text' && entry.value is String)
                      entry.key:
                          '<redacted: ${(entry.value as String).runes.length} chars>'
                    else
                      entry.key: entry.value,
                }
              else
                action,
          ];
        }
      }
      if (toolName == 'desktop_interact' && input['value'] is String) {
        redacted['value'] =
            '<redacted: ${(input['value'] as String).runes.length} chars>';
      }
      return jsonEncode(redacted);
    }
    return jsonEncode(input);
  }

  _HarnessConversation _toHarnessConversation(List<Message> messages) {
    if (messages.isEmpty) {
      throw const _InvalidPrompt(
        'The harness gateway needs at least one user message.',
        'empty_prompt',
      );
    }
    if (messages.any((message) => message.role == MessageRole.tool)) {
      throw const _InvalidPrompt(
        'The v1 harness gateway supports plain user/assistant text only; tool '
            'messages are not enabled.',
        'unsupported_tool_message',
      );
    }
    if (messages.last.role != MessageRole.user) {
      throw const _InvalidPrompt(
        'The last prompt message must be a user message.',
        'last_message_not_user',
      );
    }

    harness.AgentMessage convert(Message message) {
      return switch (message.role) {
        MessageRole.user => harness.AgentMessage.user(
          message.content,
          images: [
            for (final image in message.images)
              harness.ImageBlock(
                bytes: Uint8List.fromList(image.bytes),
                mediaType: image.mediaType,
              ),
          ],
        ),
        MessageRole.assistant => harness.AgentMessage.assistant(
          message.content,
        ),
        MessageRole.tool => throw StateError('tool messages were rejected'),
      };
    }

    return _HarnessConversation(
      history: [
        for (final message in messages.take(messages.length - 1))
          convert(message),
      ],
      input: convert(messages.last),
    );
  }

  static Usage _fromHarnessUsage(harness.Usage usage) {
    return Usage(
      promptTokens: TokenCount.providerReported(usage.inputTokens),
      completionTokens: TokenCount.providerReported(usage.outputTokens),
      // Upstream uses 0 when a provider does not report caching. SLH treats
      // missing cache usage as unknown, so only positive reported hits map.
      cachedPromptTokens: usage.cacheReadTokens > 0
          ? TokenCount.providerReported(usage.cacheReadTokens)
          : null,
    );
  }
}

/// Keeps the vendor HarnessTool type inside `lib/src/harness/`.
List<MessageImage> _toolResultImages(Object? structured) {
  if (structured is! Map) return const [];
  final raw = structured['images'];
  if (raw is! List || raw.length > MessageImage.maxImagesPerMessage) {
    return const [];
  }
  final images = <MessageImage>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final mediaType = item['media_type'];
    final bytes = item['bytes'];
    final name = item['name'];
    if (mediaType is! String || bytes is! List) continue;
    final List<int> imageBytes;
    if (bytes is Uint8List) {
      imageBytes = bytes;
    } else if (bytes is List<int>) {
      imageBytes = bytes;
    } else {
      continue;
    }
    try {
      final image = MessageImage.fromBytes(
        imageBytes,
        name: name is String ? name : null,
      );
      if (image.mediaType != mediaType) continue;
      images.add(image);
    } on Object {
      // Host-display metadata is best-effort; malformed images are ignored.
    }
  }
  return List.unmodifiable(images);
}

final class _SlhHarnessToolAdapter extends harness.HarnessTool {
  _SlhHarnessToolAdapter(this._tool, this.policyProvider);

  final SlhAgentTool _tool;
  final ToolOutputTruncationPolicy Function()? policyProvider;
  static const _truncator = ToolOutputTruncator();

  @override
  String get name => _tool.spec.name;

  @override
  String get description => _tool.spec.description;

  @override
  Map<String, Object?> get inputSchema => _tool.spec.inputSchema;

  @override
  harness.ToolAnnotations get annotations => _tool.spec.readOnly
      ? harness.ToolAnnotations.readOnlyLocal
      : const harness.ToolAnnotations();

  @override
  int get maxOutputChars => _tool.spec.maxOutputChars;

  @override
  String displayLabel(Map<String, Object?> input) =>
      _tool.spec.displayName ?? _tool.spec.name;

  @override
  Future<harness.ToolOutput> call(
    Map<String, Object?> input,
    harness.ToolContext context,
  ) async {
    try {
      final result = await _tool.call(input);
      final policy = policyProvider?.call();
      final text = policy == null || !policy.enabled
          ? result.text
          : _truncator.truncate(result.text, policy);
      return harness.ToolOutput(
        content: [
          harness.TextBlock(text),
          for (final image in result.images)
            harness.ImageBlock(
              bytes: Uint8List.fromList(image.bytes),
              mediaType: image.mediaType,
            ),
        ],
        structured: result.images.isEmpty
            ? null
            : {
                'images': [
                  for (final image in result.images)
                    {
                      'media_type': image.mediaType,
                      'bytes': image.bytes,
                      'name': image.name,
                    },
                ],
              },
        isError: result.isError,
      );
    } on Object catch (error) {
      return harness.ToolOutput.error('Tool failed: ${error.runtimeType}');
    }
  }
}

/// Forwards every ModelClient.stream event while remembering the final
/// MessageStop reason. Runner reports all plain completions as endTurn, so the
/// wrapper is how the gateway keeps maxTokens (length) distinguishable.
final class _ObservingModelClient implements harness.ModelClient {
  _ObservingModelClient(this._inner);

  final harness.ModelClient _inner;
  harness.ModelStopReason? lastModelStopReason;

  @override
  String get id => _inner.id;

  @override
  harness.ModelCapabilities get capabilities => _inner.capabilities;

  @override
  Stream<harness.ModelStreamEvent> stream(
    harness.ModelRequest request, {
    harness.CancelToken? cancel,
  }) async* {
    await for (final event in _inner.stream(request, cancel: cancel)) {
      if (event is harness.MessageStop) {
        lastModelStopReason = event.reason;
      }
      yield event;
    }
  }

  @override
  Future<void> close() => _inner.close();
}

/// R4 hook for the cloud subagent result: cleaned/trimmed before Runner adds
/// the result to the parent's next request. The policy is read at call time so
/// a UI toggle applies without rebuilding the gateway. Ordinary SLH code tools
/// use the same live policy in [_SlhHarnessToolAdapter].
final class _TruncatingSubagentTool extends harness.SubagentTool {
  _TruncatingSubagentTool({
    required super.agent,
    required super.name,
    required super.description,
    super.config,
    this.policyProvider,
  });

  final ToolOutputTruncationPolicy Function()? policyProvider;
  static const _truncator = ToolOutputTruncator();

  @override
  Future<harness.ToolOutput> call(
    Map<String, Object?> input,
    harness.ToolContext context,
  ) async {
    final output = await super.call(input, context);
    final policy = policyProvider?.call();
    if (policy == null || !policy.enabled) {
      return output;
    }
    final text = output.text;
    final truncated = _truncator.truncate(text, policy);
    if (truncated == text) {
      return output;
    }
    return harness.ToolOutput(
      content: [
        harness.TextBlock(truncated),
        ...output.content.where((block) => block is! harness.TextBlock),
      ],
      structured: output.structured,
      isError: output.isError,
    );
  }
}

final class _HarnessConversation {
  const _HarnessConversation({required this.history, required this.input});

  final List<harness.AgentMessage> history;
  final harness.AgentMessage input;
}

final class _InvalidPrompt implements Exception {
  const _InvalidPrompt(this.message, this.code);

  final String message;
  final String code;
}
