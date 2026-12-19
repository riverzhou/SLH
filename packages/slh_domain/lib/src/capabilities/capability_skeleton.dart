/// Pure, minimal capability-governance skeleton.
///
/// This file deliberately contains no MCP/ACP/background implementation and
/// performs no I/O. It defines the safety gates any future optional capability
/// must pass: safe-by-default switch resolution, versioned prompt fragments
/// with declared token cost, and a hard budget ledger.
enum CapabilityKind {
  mcp,
  acp,
  multiAgent,
  backgroundTask,
  longTermMemory,
  trajectory,
  custom,
}

enum CapabilityScope { global, profile, session, task }

final class CapabilityPromptFragment {
  CapabilityPromptFragment({
    required this.id,
    required this.version,
    required this.content,
    required this.tokenCost,
  }) {
    if (id.trim().isEmpty || version < 1) {
      throw ArgumentError(
        'Capability prompt fragment needs id and version >= 1.',
      );
    }
    if (content.trim().isEmpty || tokenCost <= 0) {
      throw ArgumentError(
        'Capability prompt fragments must be non-empty and cost > 0 tokens.',
      );
    }
  }

  final String id;
  final int version;
  final String content;

  /// Declared local token cost, used by the budget ledger before injection.
  final int tokenCost;
}

final class CapabilityManifest {
  CapabilityManifest({
    required this.id,
    required this.displayName,
    required this.version,
    required this.kind,
    required this.description,
    required List<CapabilityScope> allowedScopes,
    List<String> requiredPermissions = const [],
    required this.maxPromptTokens,
    required this.maxToolSchemaTokens,
    required this.maxPerTurnCalls,
    required this.maxConcurrentCalls,
    this.maxOutputTokens = 0,
    List<CapabilityPromptFragment> promptFragments = const [],
    this.qualityEvidence = '',
    List<String> knownLimitations = const [],
  }) : allowedScopes = Set.unmodifiable(allowedScopes),
       requiredPermissions = List.unmodifiable(requiredPermissions),
       promptFragments = List.unmodifiable(promptFragments),
       knownLimitations = List.unmodifiable(knownLimitations) {
    if (!RegExp(r'^[a-z][a-z0-9_.-]{1,63}$').hasMatch(id)) {
      throw ArgumentError.value(
        id,
        'id',
        'Capability id is not a stable slug.',
      );
    }
    if (displayName.trim().isEmpty ||
        description.trim().isEmpty ||
        version < 1) {
      throw ArgumentError(
        'Capability needs a name, description and version >= 1.',
      );
    }
    if (this.allowedScopes.isEmpty) {
      throw ArgumentError.value(
        allowedScopes,
        'allowedScopes',
        'At least one scope is required.',
      );
    }
    if (maxPromptTokens < 0 ||
        maxToolSchemaTokens < 0 ||
        maxPerTurnCalls < 0 ||
        maxConcurrentCalls < 0 ||
        maxOutputTokens < 0) {
      throw ArgumentError('Capability budgets and limits cannot be negative.');
    }
    final fragmentIds = <String>{};
    for (final fragment in this.promptFragments) {
      if (!fragmentIds.add(fragment.id)) {
        throw ArgumentError.value(
          fragment.id,
          'promptFragments',
          'Duplicate prompt fragment id.',
        );
      }
    }
    final declared = this.promptFragments.fold<int>(
      0,
      (sum, f) => sum + f.tokenCost,
    );
    if (declared > maxPromptTokens) {
      throw ArgumentError(
        'Capability prompt fragments exceed maxPromptTokens.',
      );
    }
  }

  final String id;
  final String displayName;
  final int version;
  final CapabilityKind kind;
  final String description;
  final Set<CapabilityScope> allowedScopes;
  final List<String> requiredPermissions;
  final int maxPromptTokens;
  final int maxToolSchemaTokens;
  final int maxPerTurnCalls;
  final int maxConcurrentCalls;
  final int maxOutputTokens;
  final List<CapabilityPromptFragment> promptFragments;
  final String qualityEvidence;
  final List<String> knownLimitations;

  /// Optional capabilities are never enabled by the manifest itself.
  bool get defaultEnabled => false;
}

/// Layered explicit switches. Resolution is task > session > profile > global,
/// skipping layers outside the manifest's allowed scopes; absent layers fall
/// through to the safe default (off).
final class CapabilitySwitchLayers {
  const CapabilitySwitchLayers({
    this.global,
    this.profile,
    this.session,
    this.task,
  });

  final bool? global;
  final bool? profile;
  final bool? session;
  final bool? task;

  bool resolve(CapabilityManifest manifest) {
    final decision = resolveDecision(manifest);
    return decision?.value ?? manifest.defaultEnabled;
  }

  /// Returns null when no scoped layer applies; callers may show that as the
  /// manifest's safe default rather than pretending there was a user toggle.
  CapabilityScopeDecision? resolveDecision(CapabilityManifest manifest) {
    for (final (scope, value) in [
      (CapabilityScope.task, task),
      (CapabilityScope.session, session),
      (CapabilityScope.profile, profile),
      (CapabilityScope.global, global),
    ]) {
      if (value != null && manifest.allowedScopes.contains(scope)) {
        return CapabilityScopeDecision(scope: scope, value: value);
      }
    }
    return null;
  }
}

final class CapabilityScopeDecision {
  const CapabilityScopeDecision({required this.scope, required this.value});
  final CapabilityScope scope;
  final bool value;
}

enum CapabilityBudgetRejection {
  invalidAmount,
  manifestPromptLimit,
  manifestToolSchemaLimit,
  promptBudgetExceeded,
  toolSchemaBudgetExceeded,
  perTurnCallLimit,
  manifestOutputLimit,
}

final class CapabilityBudgetDecision {
  const CapabilityBudgetDecision.allowed() : allowed = true, rejection = null;
  const CapabilityBudgetDecision.denied(this.rejection) : allowed = false;

  final bool allowed;
  final CapabilityBudgetRejection? rejection;
}

/// Per-turn hard budget ledger. It never charges a capability that is not
/// reserved; a rejected reservation leaves all counters unchanged.
final class CapabilityBudgetLedger {
  CapabilityBudgetLedger({
    required this.promptBudgetTokens,
    required this.toolSchemaBudgetTokens,
  }) {
    if (promptBudgetTokens < 0 || toolSchemaBudgetTokens < 0) {
      throw ArgumentError('Ledger budgets cannot be negative.');
    }
  }

  final int promptBudgetTokens;
  final int toolSchemaBudgetTokens;

  int _usedPrompt = 0;
  int _usedToolSchema = 0;
  final Map<String, int> _promptByCapability = {};
  final Map<String, int> _toolSchemaByCapability = {};
  final Map<String, int> _callsByCapability = {};
  final Map<String, int> _outputByCapability = {};

  int get usedPromptTokens => _usedPrompt;
  int get usedToolSchemaTokens => _usedToolSchema;
  int get remainingPromptTokens => promptBudgetTokens - _usedPrompt;
  int get remainingToolSchemaTokens => toolSchemaBudgetTokens - _usedToolSchema;

  int promptTokensFor(String capabilityId) =>
      _promptByCapability[capabilityId] ?? 0;
  int toolSchemaTokensFor(String capabilityId) =>
      _toolSchemaByCapability[capabilityId] ?? 0;
  int callsFor(String capabilityId) => _callsByCapability[capabilityId] ?? 0;
  int outputTokensFor(String capabilityId) =>
      _outputByCapability[capabilityId] ?? 0;

  CapabilityBudgetDecision tryReserve({
    required CapabilityManifest manifest,
    int promptTokens = 0,
    int toolSchemaTokens = 0,
    int calls = 0,
    int outputTokens = 0,
  }) {
    if (promptTokens < 0 ||
        toolSchemaTokens < 0 ||
        calls < 0 ||
        outputTokens < 0) {
      return const CapabilityBudgetDecision.denied(
        CapabilityBudgetRejection.invalidAmount,
      );
    }
    if (promptTokensFor(manifest.id) + promptTokens >
        manifest.maxPromptTokens) {
      return const CapabilityBudgetDecision.denied(
        CapabilityBudgetRejection.manifestPromptLimit,
      );
    }
    if (toolSchemaTokensFor(manifest.id) + toolSchemaTokens >
        manifest.maxToolSchemaTokens) {
      return const CapabilityBudgetDecision.denied(
        CapabilityBudgetRejection.manifestToolSchemaLimit,
      );
    }
    if (_usedPrompt + promptTokens > promptBudgetTokens) {
      return const CapabilityBudgetDecision.denied(
        CapabilityBudgetRejection.promptBudgetExceeded,
      );
    }
    if (_usedToolSchema + toolSchemaTokens > toolSchemaBudgetTokens) {
      return const CapabilityBudgetDecision.denied(
        CapabilityBudgetRejection.toolSchemaBudgetExceeded,
      );
    }
    if (callsFor(manifest.id) + calls > manifest.maxPerTurnCalls) {
      return const CapabilityBudgetDecision.denied(
        CapabilityBudgetRejection.perTurnCallLimit,
      );
    }
    if (manifest.maxOutputTokens > 0 &&
        outputTokensFor(manifest.id) + outputTokens >
            manifest.maxOutputTokens) {
      return const CapabilityBudgetDecision.denied(
        CapabilityBudgetRejection.manifestOutputLimit,
      );
    }
    _usedPrompt += promptTokens;
    _usedToolSchema += toolSchemaTokens;
    _add(_promptByCapability, manifest.id, promptTokens);
    _add(_toolSchemaByCapability, manifest.id, toolSchemaTokens);
    _add(_callsByCapability, manifest.id, calls);
    _add(_outputByCapability, manifest.id, outputTokens);
    return const CapabilityBudgetDecision.allowed();
  }

  /// Clears per-turn usage. Budgets and manifests stay unchanged.
  void resetTurn() {
    _usedPrompt = 0;
    _usedToolSchema = 0;
    _promptByCapability.clear();
    _toolSchemaByCapability.clear();
    _callsByCapability.clear();
    _outputByCapability.clear();
  }

  static void _add(Map<String, int> map, String id, int amount) {
    if (amount != 0) map[id] = (map[id] ?? 0) + amount;
  }
}
