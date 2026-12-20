import 'dart:typed_data' show Uint8List;

import 'package:agentic_harness/agentic_harness.dart' as harness;
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

/// Adapts agentic_harness's asynchronous compaction pipeline to SLH.
///
/// Construction takes the vendor [harness.ContextPolicy], the SLH [Budget]
/// (context window and output reservation), the system prompt used for
/// estimation, and an optional vendor summarizer client. None of those vendor
/// types are exported from `slh_adapters.dart`.
///
/// Upstream `ContextManager.compact` is asynchronous: its summarization stage
/// awaits a model call. After each decision this adapter records the raw
/// estimate of the outgoing history for the next request. On the next call a
/// provider-reported prompt count is handed to upstream `noteUsage` before
/// compacting; local estimates never calibrate. The SLH contract does not carry
/// the exact raw estimate that produced the usage, so this anchor is approximate
/// by construction (and requires the caller to call `maybeCompress` again with
/// the reported usage).
///
/// User/assistant text is supported, and raster images attached to user
/// messages are preserved as image blocks. Tool-role messages and other
/// non-text upstream content raise [UnsupportedError] instead of being silently
/// changed. Upstream's rolling summary, when produced, is prepended as a normal
/// user text message and the SLH [CompressionResult.summary] stays null.
final class HarnessContextManager implements ContextManager {
  HarnessContextManager({
    required harness.ContextPolicy policy,
    required this.budget,
    this.systemPrompt,
    this.summaryPromptInstructions,
    harness.ModelClient? summarizer,
  }) : _upstream = harness.ContextManager(policy),
       summarizer = summarizer == null
           ? null
           : _PreservingSummaryModelClient(
               summarizer,
               instructions: summaryPromptInstructions,
             );

  final harness.ContextManager _upstream;
  final Budget budget;
  final String? systemPrompt;
  final String? summaryPromptInstructions;
  final harness.ModelClient? summarizer;
  bool _hasRequestEstimate = false;

  @override
  Future<CompressionResult> maybeCompress(
    List<Message> history,
    Usage usage,
  ) async {
    final upstreamMessages = _toHarnessMessages(history);

    // Mirror upstream Runner's order: usage calibrates the estimate that was
    // noted for the request that produced it. Only a backend-reported prompt
    // count may calibrate; a local estimate never feeds noteUsage.
    if (_hasRequestEstimate &&
        usage.promptTokens.isProviderReported &&
        usage.promptTokens.value > 0) {
      _upstream.noteUsage(usage.promptTokens.value);
    }

    final compacted = await _upstream.compact(
      system: systemPrompt,
      messages: upstreamMessages,
      tools: const [],
      contextWindow: budget.contextWindow,
      outputReserve: budget.maxOutputTokens,
      summarizer: summarizer,
    );

    final outgoing = compacted?.messages ?? upstreamMessages;
    _upstream.noteRequest(
      _upstream.rawEstimate(systemPrompt, outgoing, const []),
    );
    _hasRequestEstimate = true;

    if (compacted == null) {
      final estimate = _upstream.estimate(
        systemPrompt,
        upstreamMessages,
        const [],
      );
      final count = TokenCount.localEstimate(estimate);
      return CompressionResult(
        messages: history,
        wasCompressed: false,
        beforeTokens: count,
        afterTokens: count,
      );
    }

    final mapped = _fromHarnessMessages(
      compacted.messages,
      history,
      upstreamMessages,
    );
    final summaryRequested = _upstream.policy.summarize;
    final hasSummary = mapped.any(
      (message) =>
          message.isUser &&
          message.content.startsWith('[Summary of the earlier conversation]'),
    );
    if (summaryRequested && !hasSummary && mapped.length < history.length) {
      // Upstream's stage 3 is allowed to drop oldest turns when summarization
      // fails or its result does not fit. For SLH's opt-in rolling summary,
      // silently losing load-bearing facts is not an acceptable fallback:
      // leave history untouched so the caller can report a prompt/budget
      // error instead of committing a destructive "compression".
      final before = TokenCount.localEstimate(compacted.tokensBefore);
      return CompressionResult(
        messages: history,
        wasCompressed: false,
        beforeTokens: before,
        afterTokens: before,
      );
    }
    return CompressionResult(
      messages: mapped,
      wasCompressed: true,
      beforeTokens: TokenCount.localEstimate(compacted.tokensBefore),
      afterTokens: TokenCount.localEstimate(compacted.tokensAfter),
    );
  }

  static List<harness.AgentMessage> _toHarnessMessages(List<Message> history) {
    return [
      for (final message in history)
        switch (message.role) {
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
          MessageRole.tool => throw UnsupportedError(
            'HarnessContextManager supports user/assistant text messages only; '
            'tool output compaction is not enabled in v1.',
          ),
        },
    ];
  }

  static List<Message> _fromHarnessMessages(
    List<harness.AgentMessage> compacted,
    List<Message> originalHistory,
    List<harness.AgentMessage> originalUpstream,
  ) {
    final originalId = <harness.AgentMessage, String>{
      for (var index = 0; index < originalUpstream.length; index += 1)
        originalUpstream[index]: originalHistory[index].id,
    };
    final reservedIds = <String>{
      for (final message in compacted) ?originalId[message],
    };
    var syntheticIndex = 1;
    final mapped = <Message>[];

    for (final message in compacted) {
      final images = <MessageImage>[];
      for (final block in message.content) {
        if (block is harness.ImageBlock) {
          if (block.bytes == null || message.role != harness.Role.user) {
            throw UnsupportedError(
              'Harness compaction produced an image block the SLH message '
              'model cannot represent.',
            );
          }
          images.add(MessageImage.fromBytes(block.bytes!));
        } else if (block is! harness.TextBlock) {
          throw UnsupportedError(
            'Harness compaction produced non-text content for the SLH message '
            'model.',
          );
        }
      }
      var id = originalId[message];
      if (id == null) {
        do {
          id = 'harness_compaction_${syntheticIndex++}';
        } while (reservedIds.contains(id));
        reservedIds.add(id);
      }
      mapped.add(
        Message(
          id: id,
          role: switch (message.role) {
            harness.Role.user => MessageRole.user,
            harness.Role.assistant => MessageRole.assistant,
          },
          content:
              message.role == harness.Role.user &&
                  message.text.startsWith(
                    '[Summary of the earlier conversation]',
                  )
              ? '${message.text}\n\nAnswer fidelity rule: copy every value in '
                    'Exact constraints (verbatim) and the local digest exactly '
                    'as a string. Never drop parameter names or prefix text, '
                    'never convert values like name=value into a bare number, '
                    'and use the requested JSON field names exactly.'
              : message.text,
          images: images,
        ),
      );
    }
    return mapped;
  }
}

/// Adds a fidelity clause to the upstream summarizer call without touching
/// the pinned vendor package. Only the upstream "compress conversations"
/// request is rewritten; ordinary model requests are untouched.
final class _PreservingSummaryModelClient implements harness.ModelClient {
  _PreservingSummaryModelClient(this._inner, {String? instructions})
    : _fidelitySystem = _validateFidelitySystem(
        instructions ?? _defaultFidelitySystem,
      );

  final harness.ModelClient _inner;
  final String _fidelitySystem;

  static const _prefix = 'You compress conversations.';
  static const _summaryMaxOutputTokens = 256;
  static const _defaultFidelitySystem =
      'You compress conversations. Write a concise summary of the '
      'conversation below. Preserve every user goal, decision, fact, '
      'identifier, file path, parameter assignment, JSON field name, value, '
      'error code, forbidden action, and open task exactly. Copy such '
      'identifiers, assignments, field names, error codes, and forbidden-action '
      'wording VERBATIM: never normalize, translate, abbreviate, re-case, '
      'reorder words, rename fields, or paraphrase them. Keep any required '
      'output format and exact field names. Begin with a section titled '
      '"Exact constraints (verbatim)" and keep those constraints unchanged. '
      'Then add only a few brief bullets for decisions, current state, and '
      'open tasks. Omit small talk and unresolved preferences. Keep the whole '
      'summary compact, within 320 tokens. Output only the summary.';

  static String _validateFidelitySystem(String value) {
    if (!value.trimLeft().startsWith(_prefix)) {
      throw ArgumentError.value(
        value,
        'summaryPromptInstructions',
        'A summary prompt asset must begin with "$_prefix" so the upstream '
            'compaction request can be recognized.',
      );
    }
    return value;
  }

  @override
  String get id => _inner.id;

  @override
  harness.ModelCapabilities get capabilities => _inner.capabilities;

  @override
  Stream<harness.ModelStreamEvent> stream(
    harness.ModelRequest request, {
    harness.CancelToken? cancel,
  }) {
    final system = request.system;
    if (system == null || !system.startsWith(_prefix)) {
      return _inner.stream(request, cancel: cancel);
    }
    final preserved = harness.ModelRequest(
      system: _fidelitySystem,
      messages: request.messages,
      tools: request.tools,
      toolChoice: request.toolChoice,
      maxOutputTokens: _summaryMaxOutputTokens,
      temperature: request.temperature,
      topP: request.topP,
      outputSchema: request.outputSchema,
      thinking: request.thinking,
      cacheKey: request.cacheKey,
    );
    final digest = _localDigest(request.messages);
    final source = _inner.stream(preserved, cancel: cancel);
    if (digest.isEmpty) return source;
    return _appendDigest(source, digest);
  }

  static final _path = RegExp(
    r'(?<![A-Za-z0-9_./-])(?:[A-Za-z0-9_.-]+/)+[A-Za-z0-9_.-]+\.[A-Za-z]{1,8}',
  );
  static final _assignment = RegExp(
    r'\b[A-Za-z_][A-Za-z0-9_.-]*=[^\s,;，。；、)"\x27]+',
  );
  static final _errorCode = RegExp(r'\bE_[A-Z0-9_]+\b');
  static final _hyphenId = RegExp(
    r'\b[A-Za-z][A-Za-z0-9]*(?:-[A-Za-z0-9]+)+-\d+\b',
  );
  static final _format = RegExp(r'\b(?:JSON|YAML|XML|CSV|TOML)\b');
  static final _forbidden = RegExp(
    r'\b(?:must not|forbidden (?:to|from)|it is forbidden to)\s+([^.;\n]+)',
    caseSensitive: false,
  );

  /// Deterministic last-resort guard for load-bearing exact strings. The LLM
  /// summary remains the prose summary; this short appendix is copied from
  /// older messages and cannot invent or paraphrase tokens.
  static String _localDigest(List<harness.AgentMessage> messages) {
    final found = <String>[];
    final seen = <String>{};
    void add(String? raw) {
      final token = raw?.trim().replaceAll(RegExp(r'^["\x27]|["\x27]$'), '');
      if (token == null ||
          token.length < 2 ||
          token.length > 120 ||
          !seen.add(token.toLowerCase())) {
        return;
      }
      found.add(token);
    }

    for (final message in messages) {
      for (final line in message.text.split('\n')) {
        final structural = <String>[];
        for (final match in _path.allMatches(line)) {
          structural.add(match.group(0)!);
        }
        for (final match in _assignment.allMatches(line)) {
          structural.add(match.group(0)!);
        }
        for (final match in _errorCode.allMatches(line)) {
          structural.add(match.group(0)!);
        }
        for (final match in _hyphenId.allMatches(line)) {
          structural.add(match.group(0)!);
        }
        for (final token in structural) {
          add(token);
        }
        if (structural.isEmpty) continue;
        for (final match in _format.allMatches(line)) {
          add(match.group(0));
        }
        for (final match in _forbidden.allMatches(line)) {
          add(match.group(1));
        }
      }
    }
    if (found.isEmpty) return '';
    return found.take(24).map((token) => '- $token').join('\n');
  }

  static Stream<harness.ModelStreamEvent> _appendDigest(
    Stream<harness.ModelStreamEvent> source,
    String digest,
  ) async* {
    await for (final event in source) {
      yield event;
    }
    yield harness.TextDeltaEvent(
      '\n\nExact constraints (verbatim, local digest):\n$digest',
    );
  }

  @override
  Future<void> close() => _inner.close();
}
