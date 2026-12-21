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
