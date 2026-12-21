import 'dart:async';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

import 'model_profiles.dart';
import 'prompt_assets.dart';
import 'trace_capture.dart';

/// Default stable system instruction for the UI chat. It only establishes the
/// assistant baseline; no token strategies or tool policies are hidden here.
const defaultUiSystemPrompt = 'You are a helpful assistant.';

/// Builds the real gateway and prompt assembler from environment variables.
///
/// Supported providers are only OpenAI Responses (`SLH_PROVIDER=openai`,
/// default) and Anthropic Messages (`SLH_PROVIDER=anthropic`). Local Strata is
/// reached with `SLH_PROVIDER=openai` plus a loopback `SLH_BASE_URL` such as
/// `http://127.0.0.1:8080/v1`; it is not a third provider kind.
///
/// Returns null when required configuration is absent/invalid. API keys are
/// read only from the supplied environment map and never logged.
ChatConnection? chatConnectionFromEnvironment(
  Map<String, String> env, {
  ModelProfileRegistry? profiles,
  PromptAssetRegistry? promptAssets,
  List<SlhAgentTool> extraTools = const [],
  SlhInputApprovalBroker? extraApprovalBroker,
}) {
  String? value(String name) {
    final raw = env[name]?.trim();
    return raw == null || raw.isEmpty ? null : raw;
  }

  final profileId = value('SLH_PROFILE');
  final ModelProfile? profile;
  if (profileId == null) {
    profile = null;
  } else {
    profile = profiles?.byId(profileId);
    if (profile == null) {
      return null;
    }
  }
  PromptAssetProfile? promptAsset;
  if (profile != null) {
    promptAsset = promptAssets?.byId(profile.promptProfile);
    if (promptAsset == null) {
      // A selected profile pins a versioned prompt asset; do not silently
      // fall back to a different prompt version.
      return null;
    }
  }
  final workspacePath = value('SLH_WORKSPACE');
  final codeMode = (value('SLH_CODE_MODE') ?? '').toLowerCase();
  final codeEditEnabled =
      workspacePath != null &&
      (codeMode == 'edit' || codeMode == 'write' || codeMode == 'full');
  final codeReadOnlyEnabled =
      workspacePath != null &&
      !codeEditEnabled &&
      _flag(value('SLH_CODE_READONLY'), fallback: true);
  WorkspaceInstructions? workspaceInstructions;
  List<SlhAgentTool> codeTools = const [];
  SlhInputApprovalBroker? inputApprovalBroker = extraApprovalBroker;
  if (codeEditEnabled || codeReadOnlyEnabled) {
    try {
      if (codeEditEnabled) {
        final observe = _flag(value('SLH_OBSERVE'), fallback: false);
        final browserInteract =
            observe && _flag(value('SLH_BROWSER_INTERACT'), fallback: false);
        final desktopAllowlist = parseDesktopInputAllowlist(
          value('SLH_DESKTOP_ALLOWLIST'),
        );
        final desktopInteract =
            observe &&
            _flag(value('SLH_DESKTOP_INTERACT'), fallback: false) &&
            desktopAllowlist.isNotEmpty;
        final hasControlledInput = browserInteract || desktopInteract;
        if (hasControlledInput) {
          inputApprovalBroker ??= SlhInputApprovalBroker();
        }
        final controlledInputBroker = hasControlledInput
            ? inputApprovalBroker
            : null;
        codeTools = [
          ...createCodingWorkspaceTools(
            workspacePath,
            bashPath: value('SLH_BASH_PATH'),
            capabilityManifestRead:
                observe &&
                _flag(value('SLH_CAPABILITY_MANIFEST_READ'), fallback: false),
          ),
          if (observe)
            ...createObservationTools(
              workspacePath,
              browserPath: value('SLH_BROWSER_PATH'),
            ),
          if (controlledInputBroker != null)
            ...createControlledInputTools(
              workspacePath,
              approvalBroker: controlledInputBroker,
              browserPath: value('SLH_BROWSER_PATH'),
              browserInteract: browserInteract,
              desktopInteract: desktopInteract,
              desktopProcessAllowlist: desktopAllowlist,
              desktopRawKeys: desktopInteract,
              desktopRawMouse: desktopInteract,
              desktopRawText: desktopInteract,
            ),
        ];
        promptAsset = promptAssets?.byId(
          controlledInputBroker != null
              ? 'code_workspace.v11'
              : (observe ? 'code_workspace.v10' : 'code_workspace.v6'),
        );
      } else {
        codeTools = createReadOnlyWorkspaceTools(workspacePath);
        promptAsset = promptAssets?.byId('code_readonly.v1');
      }
      workspaceInstructions = WorkspaceInstructionsLoader(workspacePath).load();
      if (promptAsset == null) return null;
    } on Object {
      return null;
    }
  }
  if (extraTools.isNotEmpty) {
    codeTools = [...codeTools, ...extraTools];
  }
  // Explicit SLH_* values override the selected profile; when no profile is
  // selected these expressions are identical to the legacy behavior.
  final providerRaw = (value('SLH_PROVIDER') ?? profile?.gateway ?? 'openai')
      .toLowerCase();
  final String provider;
  switch (providerRaw) {
    case 'openai':
    case 'openai-responses':
    case 'openai_responses':
      provider = 'openai';
    case 'anthropic':
    case 'anthropic-messages':
      provider = 'anthropic';
    default:
      return null;
  }

  final model = value('SLH_MODEL') ?? profile?.model;
  if (model == null) {
    return null;
  }
  final profileBaseUrl = profile == null ? null : value(profile.baseUrlEnv);
  final baseUrl = value('SLH_BASE_URL') ?? profileBaseUrl;
  if (profile != null && baseUrl == null) {
    // A selected profile never silently falls back to a public provider URL
    // when its private endpoint variable is missing.
    return null;
  }
  final baseSystemPrompt =
      value('SLH_SYSTEM_PROMPT') ??
      promptAsset?.stableInstructions ??
      defaultUiSystemPrompt;
  final systemPrompt =
      workspaceInstructions == null || workspaceInstructions.text.isEmpty
      ? baseSystemPrompt
      : '$baseSystemPrompt\n\n${workspaceInstructions.text}';
  String Function()? workingSetContextProvider;
  if (workspacePath != null &&
      (codeEditEnabled || codeReadOnlyEnabled) &&
      _flag(value('SLH_WORKING_SET_CONTEXT'), fallback: false)) {
    final root = workspacePath;
    workingSetContextProvider = () => workingSetDynamicContext(root);
  }
  final contextWindow = _parseInt(
    value('SLH_CONTEXT_WINDOW'),
    // The tested cloud model exposes a 1,000,000-token window (the same
    // window shown by the reference DSH client). Other models must override
    // SLH_CONTEXT_WINDOW with their real maximum; the reservation below keeps
    // room only for this turn's output.
    fallback: profile?.contextWindow ?? 1000000,
    minimum: 1,
  );
  final maxOutputTokens = _parseInt(
    value('SLH_MAX_OUTPUT_TOKENS'),
    fallback: profile?.maxOutputTokens ?? 1024,
    minimum: 0,
  );
  final Budget budget;
  try {
    budget = Budget(
      contextWindow: contextWindow,
      maxOutputTokens: maxOutputTokens,
    );
  } on ArgumentError {
    return null;
  }

  final effectiveBaseUrl =
      baseUrl ??
      (provider == 'openai'
          ? 'https://api.openai.com/v1'
          : 'https://api.anthropic.com');
  final parsedBase = Uri.tryParse(effectiveBaseUrl);
  if (parsedBase == null) {
    return null;
  }
  final allowPrivateHttp = _flag(
    value('SLH_ALLOW_PRIVATE_HTTP'),
    fallback: profile?.allowPrivateHttp ?? false,
  );
  final localEndpoint =
      _isLoopbackHost(parsedBase.host) ||
      (allowPrivateHttp && _isPrivateNetworkHost(parsedBase.host));
  final apiKey =
      value('SLH_API_KEY') ??
      (profile == null ? null : value(profile.credentialEnv)) ??
      (localEndpoint ? value('STRATA_API_KEY') : null) ??
      value(provider == 'openai' ? 'OPENAI_API_KEY' : 'ANTHROPIC_API_KEY');
  if (apiKey == null && !localEndpoint) {
    return null;
  }
  if (provider == 'anthropic' && apiKey == null) {
    return null;
  }

  final subagentFlag = value('SLH_SUBAGENTS')?.toLowerCase();
  final subagentsRequested = subagentFlag == null
      ? (profile?.subagentsEnabled ?? true)
      : !(subagentFlag == '0' ||
            subagentFlag == 'false' ||
            subagentFlag == 'off');
  final subagentsEnabled = !localEndpoint && subagentsRequested;
  final thinkingFlag = value('SLH_THINKING')?.toLowerCase();
  final reasoningEffort = _reasoningEffort(
    value('SLH_REASONING_EFFORT') ?? profile?.reasoningEffort,
  );
  final defaultThinking =
      profile?.thinkingEnabled ??
      ((reasoningEffort != null && reasoningEffort != 'none')
          ? true
          : !localEndpoint);
  final thinkingEnabled = thinkingFlag == null
      ? defaultThinking
      : !(thinkingFlag == '0' ||
            thinkingFlag == 'false' ||
            thinkingFlag == 'off');
  final strategyDefaults =
      profile?.strategyDefaults ??
      const ContextStrategyConfig(
        rollingSummaryEnabled: true,
        toolOutputTruncation: ToolOutputTruncationPolicy(
          enabled: true,
          maxCharacters: 8000,
        ),
      );
  var strategyConfig = ContextStrategyConfig(
    // User-approved on 2026-12-20 after normal-v6 met the gate (summary
    // 30/30, 6/6 actual applications, zero hard regressions). SLH_SUMMARY=0
    // opts out; low-level ContextStrategyConfig remains safe-by-default off.
    rollingSummaryEnabled: _flag(
      value('SLH_SUMMARY'),
      fallback: strategyDefaults.rollingSummaryEnabled,
    ),
    summaryThresholdRatio: _ratio(
      value('SLH_SUMMARY_THRESHOLD'),
      fallback: strategyDefaults.summaryThresholdRatio,
    ),
    keepRecentMessages: _parseInt(
      value('SLH_SUMMARY_KEEP'),
      fallback: strategyDefaults.keepRecentMessages,
      minimum: 1,
    ).clamp(1, 1000),
    toolOutputTruncation: ToolOutputTruncationPolicy(
      // User-approved on 2026-12-20 after R4 passed 30/30 paired quality
      // comparisons with zero hard regressions (threshold: <=3% overall drop).
      enabled: _flag(
        value('SLH_TOOL_TRUNC'),
        fallback: strategyDefaults.toolOutputTruncation.enabled,
      ),
      maxCharacters: _parseInt(
        value('SLH_TOOL_MAX_CHARS'),
        fallback: strategyDefaults.toolOutputTruncation.maxCharacters,
        minimum: 256,
      ).clamp(256, 24000),
    ),
  );

  final ModelGateway gateway;
  final String providerLabel;
  try {
    if (provider == 'openai') {
      gateway = OpenAiResponsesGateway(
        model: model,
        apiKey: apiKey,
        baseUrl: effectiveBaseUrl,
        enableSubagents: subagentsEnabled,
        enableThinking: thinkingEnabled,
        reasoningEffort: reasoningEffort,
        allowPrivateHttp: allowPrivateHttp,
        summaryPromptInstructions: promptAsset?.summaryInstructions,
        codeTools: codeTools,
        toolOutputTruncationPolicyProvider: () =>
            strategyConfig.toolOutputTruncation,
      );
      providerLabel = localEndpoint
          ? 'Strata · Responses'
          : 'OpenAI · Responses';
    } else {
      gateway = AnthropicGateway(
        model: model,
        apiKey: apiKey!,
        baseUrl: effectiveBaseUrl,
        enableSubagents: subagentsEnabled,
        enableThinking: thinkingEnabled,
        allowPrivateHttp: allowPrivateHttp,
        summaryPromptInstructions: promptAsset?.summaryInstructions,
        codeTools: codeTools,
        toolOutputTruncationPolicyProvider: () =>
            strategyConfig.toolOutputTruncation,
      );
      providerLabel = localEndpoint
          ? 'Strata · Messages'
          : 'Anthropic · Messages';
    }
  } on ArgumentError {
    return null;
  }

  final gatewayToClose = gateway;
  OptInTraceCapture? traceCapture;
  try {
    traceCapture = OptInTraceCapture.maybeCreate(
      enabled: _flag(value('SLH_TRACE_CAPTURE'), fallback: false),
      exportPath: value('SLH_TRACE_EXPORT_PATH'),
      profileId: profile?.id ?? 'legacy-profile',
      promptProfileId:
          promptAsset?.id ?? profile?.promptProfile ?? 'legacy-prompt',
    );
  } on ArgumentError {
    unawaited(_closeGateway(gatewayToClose));
    return null;
  } on UnsupportedError {
    unawaited(_closeGateway(gatewayToClose));
    return null;
  }
  return ChatConnection(
    gateway: traceCapture?.wrap(gatewayToClose) ?? gatewayToClose,
    promptAssembler: HarnessPromptAssembler(
      stableInstructions: systemPrompt,
      dynamicContextProvider: workingSetContextProvider,
    ),
    budget: budget,
    providerLabel: providerLabel,
    modelName: model,
    destinationLabel: _destinationLabel(effectiveBaseUrl),
    subagentsEnabled: subagentsEnabled,
    thinkingEnabled: thinkingEnabled,
    visionEnabled: _flag(
      value('SLH_VISION'),
      fallback: profile?.supportsImages ?? false,
    ),
    strategyConfig: strategyConfig,
    profileId: profile?.id,
    promptProfileId: promptAsset?.id ?? profile?.promptProfile,
    codeReadOnlyEnabled: codeReadOnlyEnabled,
    codeEditEnabled: codeEditEnabled,
    pluginToolNames: [for (final tool in extraTools) tool.spec.name],
    inputApprovalBroker: inputApprovalBroker,
    contextManagerFactory: (config) {
      final ContextManager manager = switch (gatewayToClose) {
        OpenAiResponsesGateway() => gatewayToClose.createContextManager(
          config: config,
          budget: budget,
          systemPrompt: systemPrompt,
        ),
        AnthropicGateway() => gatewayToClose.createContextManager(
          config: config,
          budget: budget,
          systemPrompt: systemPrompt,
        ),
        _ => throw StateError('Unsupported gateway for context strategies.'),
      };
      return traceCapture?.wrapContextManager(manager) ?? manager;
    },
    applyStrategyConfig: (config) {
      strategyConfig = config;
    },
    dispose: () async {
      inputApprovalBroker?.dispose();
      if (gatewayToClose is OpenAiResponsesGateway) {
        await gatewayToClose.close();
      } else if (gatewayToClose is AnthropicGateway) {
        await gatewayToClose.close();
      }
      if (traceCapture != null) {
        await traceCapture.exportOnClose();
      }
    },
  );
}

Future<void> _closeGateway(ModelGateway gateway) async {
  if (gateway is OpenAiResponsesGateway) {
    await gateway.close();
  } else if (gateway is AnthropicGateway) {
    await gateway.close();
  }
}

int _parseInt(String? raw, {required int fallback, required int minimum}) {
  final parsed = raw == null ? null : int.tryParse(raw);
  if (parsed == null || parsed < minimum) {
    return fallback;
  }
  return parsed;
}

double _ratio(String? raw, {required double fallback}) {
  final parsed = raw == null ? null : double.tryParse(raw);
  if (parsed == null || !parsed.isFinite || parsed <= 0 || parsed > 1) {
    return fallback;
  }
  return parsed;
}

bool _flag(String? raw, {required bool fallback}) {
  if (raw == null) {
    return fallback;
  }
  final normalized = raw.trim().toLowerCase();
  if (normalized.isEmpty) {
    return fallback;
  }
  return !(normalized == '0' ||
      normalized == 'false' ||
      normalized == 'off' ||
      normalized == 'no');
}

bool _isLoopbackHost(String host) {
  return host == 'localhost' || host == '127.0.0.1' || host == '::1';
}

bool _isPrivateNetworkHost(String host) {
  final parts = host.split('.');
  if (parts.length == 4) {
    final octets = <int>[];
    for (final part in parts) {
      final value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) return false;
      octets.add(value);
    }
    final a = octets[0];
    final b = octets[1];
    return a == 10 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) ||
        (a == 169 && b == 254);
  }
  final lower = host.toLowerCase();
  return lower.startsWith('fc') ||
      lower.startsWith('fd') ||
      lower.startsWith('fe80:');
}

String? _reasoningEffort(String? raw) {
  final normalized = raw?.trim().toLowerCase();
  if (normalized == null || normalized.isEmpty) return null;
  return switch (normalized) {
    'off' || 'none' => 'none',
    'max' || 'xhigh' => 'xhigh',
    final other => other,
  };
}

String _destinationLabel(String baseUrl) {
  final uri = Uri.tryParse(baseUrl);
  if (uri == null) {
    return baseUrl;
  }
  final port = uri.hasPort && uri.port != 443 && uri.port != 80
      ? ':${uri.port}'
      : '';
  final path = uri.path == '/' ? '' : uri.path.replaceFirst(RegExp(r'/+$'), '');
  return '${uri.host}$port$path';
}
