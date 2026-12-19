import 'package:agentic_harness/agentic_harness.dart' as harness;
import 'package:http/http.dart' as http;
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

import '../harness_model_gateway.dart';
import '../harness_context_manager.dart';
import '../../code/slh_agent_tool.dart';
import 'gateway_validation.dart';
import 'openai_reasoning_compat_client.dart';

/// OpenAI's standard Responses API (`POST {baseUrl}/responses`).
///
/// The default endpoint is `https://api.openai.com/v1`. An `apiKey` is required
/// for OpenAI itself but may be omitted for a keyless loopback Strata
/// OpenAI-compatible endpoint (for example `http://127.0.0.1:8080/v1`).
/// Plain HTTP is accepted on loopback, or on a private-network Strata address
/// when the caller explicitly sets [allowPrivateHttp]. Callers own the optional
/// [httpClient]; otherwise the gateway owns and closes its HTTP client when
/// [close] is called. The API key is held only in the vendor client and is never
/// included in errors or `toString` output.
///
/// [enableThinking] requests provider reasoning summaries through the standard
/// Responses `reasoning` field and maps normalized thinking deltas to SLH's
/// [ModelThinkingDelta]. Some compatible gateways emit the non-standard
/// `response.reasoning_text.delta`; the adapter normalizes that frame to the
/// standard summary shape without claiming access to hidden reasoning.
final class OpenAiResponsesGateway implements ModelGateway {
  factory OpenAiResponsesGateway({
    required String model,
    String? apiKey,
    String baseUrl = 'https://api.openai.com/v1',
    bool? reasoningModel,
    String? reasoningEffort,
    String? reasoningSummary,
    bool enableSubagents = false,
    bool enableThinking = false,
    bool allowPrivateHttp = false,
    ToolOutputTruncationPolicy Function()? toolOutputTruncationPolicyProvider,
    List<SlhAgentTool> codeTools = const [],
    String? summaryPromptInstructions,
    http.Client? httpClient,
  }) {
    final trimmedKey = apiKey?.trim();
    final config = harness.OpenAiResponsesConfig(
      model: requireModel(model),
      apiKey: trimmedKey == null || trimmedKey.isEmpty ? null : trimmedKey,
      baseUrl: requireApiRoot(
        baseUrl,
        name: 'baseUrl',
        allowPrivateHttp: allowPrivateHttp,
      ),
      reasoningModel: enableThinking ? true : reasoningModel,
      reasoningEffort: reasoningEffort,
      reasoningSummary: reasoningSummary ?? 'auto',
    );
    final baseClient = httpClient ?? http.Client();
    final client = harness.OpenAiResponsesClient(
      config,
      transport: harness.HttpTransport(
        client: OpenAiReasoningCompatClient(baseClient),
      ),
    );
    return OpenAiResponsesGateway._(
      HarnessModelGateway(
        modelClient: client,
        agentName: 'slh-openai-responses',
        enableSubagents: enableSubagents,
        enableThinking: enableThinking,
        toolOutputPolicyProvider: toolOutputTruncationPolicyProvider,
        codeTools: codeTools,
      ),
      summaryPromptInstructions,
      httpClient == null ? baseClient : null,
    );
  }

  OpenAiResponsesGateway._(
    this._delegate,
    this._summaryPromptInstructions,
    this._ownedHttpClient,
  );

  final HarnessModelGateway _delegate;
  final String? _summaryPromptInstructions;
  final http.Client? _ownedHttpClient;

  @override
  Stream<ModelEvent> stream(AssembledPrompt prompt, CancelToken? cancel) =>
      _delegate.stream(prompt, cancel);

  @override
  TokenCount countTokens(String text) => _delegate.countTokens(text);

  /// Builds a real SLH context manager backed by the same provider client.
  /// Config changes create a fresh manager; callers keep it across turns while
  /// its policy stays the same so provider-reported usage can calibrate it.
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
  Future<void> close() async {
    _delegate.modelClient.close();
    _ownedHttpClient?.close();
  }
}
