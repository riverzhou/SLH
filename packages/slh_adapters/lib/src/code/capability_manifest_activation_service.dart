import 'package:slh_domain/slh_domain.dart';

import 'capability_manifest_install_store.dart';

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
}
