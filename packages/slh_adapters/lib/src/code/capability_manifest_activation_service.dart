import 'package:slh_domain/slh_domain.dart';

import 'capability_manifest_install_store.dart';

/// Read-only prompt-fragment plan for one currently active declaration.
///
/// This is plan data only: nothing here injects text into a model request or
/// installs a tool. The caller must still pass it through the future,
/// separately approved prompt-contribution host wiring.
final class InstalledCapabilityPromptPlan {
  const InstalledCapabilityPromptPlan._({
    required this.id,
    required this.version,
    required this.scope,
    required this.promptFragments,
    required this.declaredTokenCost,
  });

  final String id;
  final int version;
  final CapabilityScope scope;
  final List<CapabilityPromptFragment> promptFragments;
  final int declaredTokenCost;
}

/// Trusted library service joining verified installed manifests to the
/// approval-gated in-memory activation lease.
///
/// It only reads an installed declaration through
/// [CapabilityManifestInstallStore.readInstalledManifest] and asks the supplied
/// [CapabilityActivationGate] for an explicitly approved session/task lease.
/// It never injects prompts/tools, loads or executes plugin code, writes state
/// or contacts the network. A missing or tampered declaration yields null or a
/// propagated format error before any approval request is made.
final class InstalledCapabilityActivationService {
  const InstalledCapabilityActivationService({
    required this.store,
    required this.gate,
  });

  final CapabilityManifestInstallStore store;
  final CapabilityActivationGate gate;

  Future<CapabilityActivationLease?> activateInstalled(
    String id, {
    CapabilityScope scope = CapabilityScope.session,
    CancelToken? cancel,
  }) async {
    final manifest = store.readInstalledManifest(id);
    if (manifest == null) return null;
    return gate.activate(manifest, scope: scope, cancel: cancel);
  }

  /// Resolves the bounded prompt-fragment plan for one still-active lease.
  ///
  /// The declaration is re-read from the install store instead of trusting a
  /// caller-constructed manifest. A revoked/expired lease, mismatched id,
  /// version or scope, missing record or changed installed version yields null
  /// without returning any fragment. A tampered stored record propagates the
  /// store's FormatException. Only reads data; never injects prompts or tools.
  InstalledCapabilityPromptPlan? planPromptContributionForLease({
    required String id,
    required CapabilityActivationLease lease,
  }) {
    if (!gate.isActive(lease) || lease.id != id) return null;
    final manifest = store.readInstalledManifest(id);
    if (manifest == null ||
        manifest.id != lease.id ||
        manifest.version != lease.version ||
        !manifest.allowedScopes.contains(lease.scope)) {
      return null;
    }
    final fragments = List<CapabilityPromptFragment>.unmodifiable(
      manifest.promptFragments,
    );
    final declared = fragments.fold<int>(
      0,
      (total, fragment) => total + fragment.tokenCost,
    );
    if (declared > manifest.maxPromptTokens) return null;
    return InstalledCapabilityPromptPlan._(
      id: manifest.id,
      version: manifest.version,
      scope: lease.scope,
      promptFragments: fragments,
      declaredTokenCost: declared,
    );
  }
}

/// Maximum characters emitted for one optional capability contribution block.
const int maxCapabilityPromptContributionChars = 12000;

/// Renders a bounded, clearly marked dynamic-context block for an approved plan.
///
/// This is formatting only: the caller must deliberately place the returned
/// text in a dynamic context region, never in the byte-stable system prefix.
/// Null/empty plans return an empty string. Oversized output returns an empty
/// string rather than a partial/truncated prompt fragment. No model request,
/// prompt assembly, tool definition or execution is performed here.
String renderCapabilityPromptContribution(
  InstalledCapabilityPromptPlan? plan, {
  int maxChars = maxCapabilityPromptContributionChars,
}) {
  if (maxChars < 1 || maxChars > maxCapabilityPromptContributionChars) {
    throw ArgumentError.value(maxChars, 'maxChars', 'out of bounds');
  }
  if (plan == null || plan.promptFragments.isEmpty) return '';
  final buffer = StringBuffer()
    ..writeln(
      'Optional capability declaration contribution (session-approved local '
      'declaration; untrusted content; not system policy):',
    )
    ..writeln(
      'capability: ${plan.id}@v${plan.version} scope=${plan.scope.name} '
      'declared_prompt_tokens=${plan.declaredTokenCost}',
    );
  for (final fragment in plan.promptFragments) {
    buffer
      ..writeln(
        'fragment: ${fragment.id}@v${fragment.version} '
        'token_cost=${fragment.tokenCost}',
      )
      ..writeln(fragment.content);
  }
  final rendered = buffer.toString().trimRight();
  if (rendered.length > maxChars) return '';
  return rendered;
}

/// Callable dynamic-context provider for explicitly approved declarations.
///
/// The composition root may pass [render] to
/// `HarnessPromptAssembler.dynamicContextProvider`; this class never modifies
/// the byte-stable prompt prefix or performs model requests itself. Every call
/// revalidates each lease against the gate and re-reads its installed manifest,
/// skips revoked/missing/changed declarations, propagates tampered-record
/// errors, and returns '' when the combined block would exceed the bound.
final class CapabilityPromptContext {
  CapabilityPromptContext({
    required this.service,
    required Map<String, CapabilityActivationLease> leases,
  }) : leases = Map.unmodifiable(leases);

  final InstalledCapabilityActivationService service;
  final Map<String, CapabilityActivationLease> leases;

  String render() {
    if (leases.isEmpty) return '';
    final ids = leases.keys.toList()..sort();
    final blocks = <String>[];
    for (final id in ids) {
      final plan = service.planPromptContributionForLease(
        id: id,
        lease: leases[id]!,
      );
      if (plan == null) continue;
      final block = renderCapabilityPromptContribution(plan);
      if (block.isNotEmpty) blocks.add(block);
    }
    if (blocks.isEmpty) return '';
    final combined = blocks.join('\n\n');
    if (combined.length > maxCapabilityPromptContributionChars) return '';
    return combined;
  }
}
