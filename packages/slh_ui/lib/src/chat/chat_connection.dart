import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

import '../settings/app_settings.dart';

/// Everything the presentation layer needs to run one real model connection.
///
/// The composition root owns construction: it builds the gateway from
/// environment/runtime configuration and injects this value through
/// [chatConnectionProvider]. UI code never creates HTTP clients, reads API
/// keys, or imports an adapter package.
final class ChatConnection {
  const ChatConnection({
    required this.gateway,
    required this.promptAssembler,
    required this.budget,
    required this.providerLabel,
    required this.modelName,
    required this.destinationLabel,
    this.subagentsEnabled = false,
    this.thinkingEnabled = false,
    this.visionEnabled = false,
    this.strategyConfig = const ContextStrategyConfig(),
    this.profileId,
    this.promptProfileId,
    this.codeReadOnlyEnabled = false,
    this.codeEditEnabled = false,
    this.pluginToolNames = const [],
    this.inputApprovalBroker,
    this.contextManagerFactory,
    this.applyStrategyConfig,
    this.dispose,
  });

  final ModelGateway gateway;
  final PromptAssembler promptAssembler;
  final Budget budget;

  /// Human-readable standard API family, e.g. `OpenAI · Responses`.
  final String providerLabel;

  final String modelName;

  /// API root host/path shown in the session sidebar.
  final String destinationLabel;

  /// True only when the cloud gateway exposed a real subagent capability;
  /// local Strata connections keep this false.
  final bool subagentsEnabled;

  /// True when this connection requests provider-visible thinking summaries.
  /// Even when true, a response without provider thinking events has no block.
  final bool thinkingEnabled;

  /// True only when the selected model/profile advertises image input. The UI
  /// uses this to expose attachment controls; it never infers vision from a
  /// model name.
  final bool visionEnabled;

  /// In-memory strategy switches/thresholds for this connection.
  final ContextStrategyConfig strategyConfig;

  /// Selected registry profile id, or null for legacy environment-only setup.
  final String? profileId;

  /// Versioned prompt profile requested by the selected model profile.
  final String? promptProfileId;

  /// True when this connection exposes the bounded read-only workspace tools.
  final bool codeReadOnlyEnabled;

  /// True when the explicit edit/bash consent mode is enabled for a workspace.
  final bool codeEditEnabled;

  /// Model-facing names of locally configured plugin tools (for example MCP).
  final List<String> pluginToolNames;

  /// Per-call approval gate for explicitly gated controlled-input tools.
  /// Null means no controlled-input approval surface is attached.
  final SlhInputApprovalBroker? inputApprovalBroker;

  /// Composition-root factory for a real context manager. UI stays free of
  /// vendor types; it only passes SLH's [ContextStrategyConfig].
  final ContextManager Function(ContextStrategyConfig config)?
  contextManagerFactory;

  /// Forwards validated runtime switches to the gateway's tool-output hook.
  final void Function(ContextStrategyConfig config)? applyStrategyConfig;

  /// Releases the HTTP client owned by the composition root, when present.
  final Future<void> Function()? dispose;

  String get routeLabel => '$providerLabel · $modelName';

  Future<void> close() async {
    await dispose?.call();
  }
}

/// Active connection from the persistent app-settings bridge.
///
/// Tests may override this provider directly with a fake connection; the app
/// composition root supplies an [AppSettingsBackend] whose state owns the real
/// connection. `null` means no real model is configured.
final chatConnectionProvider = Provider<ChatConnection?>(
  (ref) => ref.watch(appSettingsProvider.select((state) => state.connection)),
);
