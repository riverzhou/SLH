import 'dart:async';

/// One-shot cooperative cancellation signal passed to ModelGateway.stream.
///
/// Cancellation is idempotent. [whenCancelled] is useful for transport clients
/// that can abort a request; synchronous adapters can inspect [isCancelled] or
/// register a listener. A cancelled token can never be reset.
final class CancelToken {
  final List<void Function()> _listeners = [];
  final Completer<void> _cancelled = Completer<void>();
  bool _isCancelled = false;

  bool get isCancelled => _isCancelled;

  /// Completes once when [cancel] is first called.
  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (_isCancelled) {
      return;
    }
    _isCancelled = true;
    if (!_cancelled.isCompleted) {
      _cancelled.complete();
    }
    final listeners = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final listener in listeners) {
      listener();
    }
  }

  /// Registers [listener]; calls it immediately if already cancelled.
  void addListener(void Function() listener) {
    if (_isCancelled) {
      listener();
      return;
    }
    _listeners.add(listener);
  }

  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }
}
