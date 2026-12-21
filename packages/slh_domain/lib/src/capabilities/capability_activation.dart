import '../cancellation/cancel_token.dart';
import '../input/input_approval.dart';
import 'capability_skeleton.dart';

/// Opaque proof of one explicitly approved session/task activation.
///
/// It grants no execution or prompt/tool injection by itself; a future host
/// must still consult the owning [CapabilityActivationGate] for every use.
final class CapabilityActivationLease {
  CapabilityActivationLease._({
    required this.id,
    required this.version,
    required this.scope,
  });

  final String id;
  final int version;
  final CapabilityScope scope;
}

/// Approval-gated, in-memory session/task activation state for manifests.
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

  /// Requests one explicit approval and creates a session/task lease.
  ///
  /// A same-version, same-scope already-active manifest returns its existing
  /// lease without another prompt. A different active version or scope under
  /// the same id is rejected until the caller revokes it. Only session/task
  /// scopes explicitly allowed by the manifest are accepted, otherwise the
  /// request is rejected before any approval surface is invoked.
  Future<CapabilityActivationLease?> activate(
    CapabilityManifest manifest, {
    CancelToken? cancel,
    CapabilityScope scope = CapabilityScope.session,
  }) async {
    if (_disposed) return null;
    if (scope != CapabilityScope.session && scope != CapabilityScope.task) {
      return null;
    }
    if (!manifest.allowedScopes.contains(scope)) return null;
    final existing = _active[manifest.id];
    if (existing != null) {
      return existing.version == manifest.version && existing.scope == scope
          ? existing
          : null;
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
            'for this ${scope.name} only.',
        'Declared permissions (not granted by this lease): $permissions',
        'Allowed scopes: $scopes',
        'Declared budget: prompt<=${manifest.maxPromptTokens} '
            'tool_schema<=${manifest.maxToolSchemaTokens} '
            'per_turn_calls<=${manifest.maxPerTurnCalls} '
            'concurrent<=${manifest.maxConcurrentCalls} '
            'output<=${manifest.maxOutputTokens}',
        'This approval creates only an in-memory ${scope.name} lease. It does '
            'not execute plugin code, grant permissions or inject prompt/tools.',
      ],
    );
    final decision = await approvalBroker.request(request, cancel: cancel);
    if (!decision.approved || _disposed) return null;
    final lease = CapabilityActivationLease._(
      id: manifest.id,
      version: manifest.version,
      scope: scope,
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
