import '../cancellation/cancel_token.dart';
import '../input/input_approval.dart';
import 'capability_skeleton.dart';

/// Opaque proof of one explicitly approved, session-scoped activation.
///
/// It grants no execution or prompt/tool injection by itself; a future host
/// must still consult the owning [CapabilityActivationGate] for every use.
final class CapabilityActivationLease {
  CapabilityActivationLease._({required this.id, required this.version});

  final String id;
  final int version;
}

/// Approval-gated, in-memory session activation state for capability manifests.
///
/// Activation asks the existing single-use [SlhInputApprovalBroker] through its
/// real installed surface. Without a handler, with cancellation/denial or after
/// revocation/dispose no active lease is reported. This class never injects
/// prompts/tools, loads plugin code, executes commands, reads files or writes
/// state. Leases are in memory only and disappear when this gate is revoked,
/// disposed or the process ends.
final class CapabilityActivationGate {
  CapabilityActivationGate({required this.approvalBroker});

  final SlhInputApprovalBroker approvalBroker;
  final Map<String, CapabilityActivationLease> _active = {};
  bool _disposed = false;

  /// Returns true only for the current, non-revoked lease of this gate.
  bool isActive(CapabilityActivationLease? lease) {
    if (lease == null || _disposed) return false;
    final current = _active[lease.id];
    return identical(current, lease);
  }

  /// Requests one explicit approval and creates a session lease on approval.
  ///
  /// A same-version already-active manifest returns its existing lease without
  /// another prompt. A different active version under the same id is rejected
  /// until the caller revokes it. Without a session scope the request is
  /// rejected before any approval surface is invoked.
  Future<CapabilityActivationLease?> activate(
    CapabilityManifest manifest, {
    CancelToken? cancel,
  }) async {
    if (_disposed) return null;
    if (!manifest.allowedScopes.contains(CapabilityScope.session)) return null;
    final existing = _active[manifest.id];
    if (existing != null) {
      return existing.version == manifest.version ? existing : null;
    }
    final permissions = manifest.requiredPermissions.isEmpty
        ? '(none)'
        : manifest.requiredPermissions.join(', ');
    final scopes = manifest.allowedScopes.map((scope) => scope.name).join(', ');
    final request = SlhInputApprovalRequest(
      toolName: 'capability_activate',
      target: '${manifest.id}@v${manifest.version}',
      actions: [
        'Activate declaration ${manifest.displayName} '
            '(${manifest.id}@v${manifest.version}, ${manifest.kind.name}) '
            'for this session only.',
        'Declared permissions (not granted by this lease): $permissions',
        'Allowed scopes: $scopes',
        'Declared budget: prompt<=${manifest.maxPromptTokens} '
            'tool_schema<=${manifest.maxToolSchemaTokens} '
            'per_turn_calls<=${manifest.maxPerTurnCalls} '
            'concurrent<=${manifest.maxConcurrentCalls} '
            'output<=${manifest.maxOutputTokens}',
        'This approval creates only an in-memory session lease. It does not '
            'execute plugin code, grant permissions or inject prompt/tools.',
      ],
    );
    final decision = await approvalBroker.request(request, cancel: cancel);
    if (!decision.approved || _disposed) return null;
    final lease = CapabilityActivationLease._(
      id: manifest.id,
      version: manifest.version,
    );
    _active[manifest.id] = lease;
    return lease;
  }

  void revoke(String id) {
    _active.remove(id);
  }

  void revokeAll() {
    _active.clear();
  }

  void dispose() {
    _disposed = true;
    _active.clear();
  }
}
