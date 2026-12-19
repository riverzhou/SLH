import 'package:agentic_harness/agentic_harness.dart' as harness;
import 'package:http/http.dart' as http;
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

import '../harness_model_gateway.dart';
import '../harness_context_manager.dart';
import '../../code/slh_agent_tool.dart';
import 'gateway_validation.dart';

/// Anthropic's standard Messages API (`POST {baseUrl}/v1/messages`, streamed).
///
/// The default endpoint is `https://api.anthropic.com`. Callers own an optional
/// [httpClient]; otherwise [close] releases the HTTP client owned by this
/// gateway. The API key is never included in exceptions or formatted output.
///
/// [enableThinking] sends the standard adaptive thinking request and surfaces
/// provider-returned thinking deltas as [ModelThinkingDelta].
final class AnthropicGateway implements ModelGateway {
  factory AnthropicGateway({
    required String model,
    required String apiKey,
    String baseUrl = 'https://api.anthropic.com',
    String apiVersion = '2023-06-01',
    bool enableSubagents = false,
    bool enableThinking = false,
    bool allowPrivateHttp = false,
    ToolOutputTruncationPolicy Function()? toolOutputTruncationPolicyProvider,
    List<SlhAgentTool> codeTools = const [],
    String? summaryPromptInstructions,
    http.Client? httpClient,
  }) {
    if (apiVersion.trim().isEmpty) {
      throw ArgumentError.value(
        apiVersion,
        'apiVersion',
        'Anthropic API version must not be empty.',
      );
    }
    final config = harness.AnthropicConfig(
      model: requireModel(model),
      apiKey: requireSecret(apiKey, 'apiKey'),
      baseUrl: requireApiRoot(
        baseUrl,
        name: 'baseUrl',
        allowPrivateHttp: allowPrivateHttp,
      ),
      apiVersion: apiVersion.trim(),
    );
    final client = harness.AnthropicClient(
      config,
      transport: httpClient == null
          ? null
          : harness.HttpTransport(client: httpClient),
    );
    return AnthropicGateway._(
      HarnessModelGateway(
        modelClient: client,
        agentName: 'slh-anthropic',
        enableSubagents: enableSubagents,
        enableThinking: enableThinking,
        toolOutputPolicyProvider: toolOutputTruncationPolicyProvider,
        codeTools: codeTools,
      ),
      summaryPromptInstructions,
    );
  }

  AnthropicGateway._(this._delegate, this._summaryPromptInstructions);

  final HarnessModelGateway _delegate;
  final String? _summaryPromptInstructions;

  @override
  Stream<ModelEvent> stream(AssembledPrompt prompt, CancelToken? cancel) =>
      _delegate.stream(prompt, cancel);

  @override
  TokenCount countTokens(String text) => _delegate.countTokens(text);

  /// Builds a real SLH context manager backed by the same Anthropic client.
  /// Keep returned managers across turns while their policy is unchanged so
  /// provider-reported usage can calibrate the rolling estimate.
  ContextManager createContextManager({
    required ContextStrategyConfig config,
    required Budget budget,
    required String systemPrompt,
  }) {
    final enabled = config.rollingSummaryEnabled;
    return HarnessContextManager(
      policy: enabled
          ? harness.ContextPolicy(
              compactAt: config.summaryThresholdRatio,
              keepRecentMessages: config.keepRecentMessages,
              summarize: true,
            )
          : harness.ContextPolicy.disabled,
      budget: budget,
      systemPrompt: systemPrompt,
      summarizer: enabled ? _delegate.modelClient : null,
      summaryPromptInstructions: _summaryPromptInstructions,
    );
  }

  /// Releases the HTTP client when it is owned by this gateway.
  Future<void> close() => _delegate.modelClient.close();
}
