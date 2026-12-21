import 'dart:async';

import '../cancellation/cancel_token.dart';

/// A concrete, single-use controlled-input request shown to the user.
///
/// The request is built by a tool before any input is sent. [target] and
/// [actions] are already bounded/redacted display summaries; they never carry
/// raw fill/set-value text, credentials or page instructions.
final class SlhInputApprovalRequest {
  SlhInputApprovalRequest({
    required this.toolName,
    required this.target,
    required List<String> actions,
  }) : actions = List.unmodifiable(actions) {
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]{0,63}$').hasMatch(toolName)) {
      throw ArgumentError.value(toolName, 'toolName', 'invalid tool name');
    }
    if (target.trim().isEmpty ||
        target.length > 4096 ||
        _hasControlCharacter(target)) {
      throw ArgumentError.value(target, 'target', 'invalid display target');
    }
    if (actions.isEmpty || actions.length > 32) {
      throw ArgumentError.value(actions.length, 'actions', 'invalid count');
    }
    var totalChars = 0;
    for (final action in actions) {
      if (action.trim().isEmpty ||
          action.length > 4096 ||
          _hasControlCharacter(action)) {
        throw ArgumentError.value(action, 'actions', 'invalid display action');
      }
      totalChars += action.length;
    }
    if (totalChars > 16384) {
      throw ArgumentError.value(totalChars, 'actions', 'display plan too long');
    }
  }

  final String toolName;
  final String target;
  final List<String> actions;
}

bool _hasControlCharacter(String value) =>
    value.codeUnits.any((unit) => unit < 0x20 || unit == 0x7F);

/// The user's explicit decision for one [SlhInputApprovalRequest].
final class SlhInputApprovalDecision {
  const SlhInputApprovalDecision.approved() : approved = true, reason = null;

  const SlhInputApprovalDecision.denied(this.reason) : approved = false;

  final bool approved;

  /// Bounded machine/human reason when [approved] is false.
  final String? reason;
}

/// Presents one request through the composition-root approval surface.
///
/// UI and interactive CLI install a handler for the duration of a model
/// request. The model, a webpage, a tool result and non-interactive CLI code
/// cannot install this handler.
typedef SlhInputApprovalHandler = Future<SlhInputApprovalDecision> Function(
  SlhInputApprovalRequest request,
  CancelToken? cancel,
);

/// Single-use approval gate shared by controlled-input tools and the UI/CLI.
///
/// The broker is fail-closed: no installed handler, a cancelled request, a
/// disposed broker or an overlapping request all return a structured denial
/// without invoking the handler. A decision approves at most the exact request
/// passed to one [request] call; nothing is remembered for later calls.
final class SlhInputApprovalBroker {
  SlhInputApprovalHandler? _handler;
  int _surfaceGeneration = 0;
  bool _active = false;
  bool _disposed = false;

  bool get hasHandler => !_disposed && _handler != null;
  bool get isActive => _active;

  /// Installs the single active approval surface. A handler is required for
  /// every request; the caller must clear it when the request lifecycle ends.
  void setHandler(SlhInputApprovalHandler handler) {
    if (_disposed) {
      throw StateError('Input approval broker has been disposed.');
    }
    _handler = handler;
    _surfaceGeneration++;
  }

  void clearHandler(SlhInputApprovalHandler handler) {
    if (identical(_handler, handler)) {
      _handler = null;
      _surfaceGeneration++;
    }
  }

  Future<SlhInputApprovalDecision> request(
    SlhInputApprovalRequest request, {
    CancelToken? cancel,
  }) async {
    if (_disposed) {
      return const SlhInputApprovalDecision.denied('broker_disposed');
    }
    if (cancel?.isCancelled ?? false) {
      return const SlhInputApprovalDecision.denied('cancelled');
    }
    final handler = _handler;
    if (handler == null) {
      return const SlhInputApprovalDecision.denied('no_approval_surface');
    }
    if (_active) {
      return const SlhInputApprovalDecision.denied('approval_in_progress');
    }
    _active = true;
    final surfaceGeneration = _surfaceGeneration;
    try {
      final decision = await handler(request, cancel);
      if (_disposed) {
        return const SlhInputApprovalDecision.denied('broker_disposed');
      }
      if (cancel?.isCancelled ?? false) {
        return const SlhInputApprovalDecision.denied('cancelled');
      }
      if (surfaceGeneration != _surfaceGeneration ||
          !identical(_handler, handler)) {
        return const SlhInputApprovalDecision.denied('approval_surface_closed');
      }
      if (!decision.approved &&
          (decision.reason == null || decision.reason!.isEmpty)) {
        return const SlhInputApprovalDecision.denied('denied');
      }
      return decision;
    } on Object {
      return const SlhInputApprovalDecision.denied('approval_failed');
    } finally {
      _active = false;
    }
  }

  void dispose() {
    _disposed = true;
    _handler = null;
  }
}
