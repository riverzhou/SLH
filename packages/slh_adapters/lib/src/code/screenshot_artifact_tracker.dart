import 'dart:io';

/// Tracks the single screenshot artifact created by one approved browser
/// interaction so it can be discarded if the call fails or times out.
///
/// Once [markFailed] is called the tracker is terminal: pending artifacts are
/// removed and any late [record] (for example a capture that finished after
/// the outer timeout) is deleted immediately. Successful calls simply keep the
/// recorded artifact.
final class ScreenshotArtifactTracker {
  bool _failed = false;
  String? _pending;

  bool get isFailed => _failed;

  void record(String path) {
    if (_failed) {
      _delete(path);
      return;
    }
    _pending = path;
  }

  void markFailed() {
    _failed = true;
    final path = _pending;
    _pending = null;
    if (path != null) _delete(path);
  }

  static void _delete(String path) {
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
    } on Object {
      // A failed/timed-out call must not rely on this artifact being removed.
    }
  }
}
