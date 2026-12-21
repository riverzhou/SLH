import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_contracts/slh_contracts.dart';

import 'trace_capture.dart';

/// CLI-owned explicit metadata trace lifecycle.
///
/// Disabled unless `SLH_TRACE_CAPTURE` is truthy. When enabled it reuses the
/// same Windows-first, metadata-only writer as the app, and the CLI owns
/// closing the unwrapped gateway followed by exporting the selected new file.
final class CliTraceCapture {
  CliTraceCapture._(this._capture);

  final OptInTraceCapture _capture;

  static CliTraceCapture? fromEnvironment(
    Map<String, String> environment, {
    required String promptProfileId,
    String profileId = 'cli-legacy-profile',
  }) {
    final rawPath = environment['SLH_TRACE_EXPORT_PATH']?.trim();
    final capture = OptInTraceCapture.maybeCreate(
      enabled: _truthy(environment['SLH_TRACE_CAPTURE']),
      exportPath: rawPath == null || rawPath.isEmpty ? null : rawPath,
      profileId: profileId,
      promptProfileId: promptProfileId,
    );
    return capture == null ? null : CliTraceCapture._(capture);
  }

  ModelGateway wrap(ModelGateway inner) => _capture.wrap(inner);

  ContextManager wrapContextManager(ContextManager inner) =>
      _capture.wrapContextManager(inner);

  /// Closes [inner], then exports metadata even if closing threw.
  Future<void> closeAndExport(ModelGateway inner) async {
    try {
      await closeCliGateway(inner);
    } finally {
      await _capture.exportOnClose();
    }
  }
}

bool _truthy(String? raw) {
  final value = raw?.trim().toLowerCase();
  return value == '1' || value == 'true' || value == 'on' || value == 'yes';
}

/// Closes the concrete provider gateway owned by the CLI; no-op for wrappers.
Future<void> closeCliGateway(ModelGateway gateway) async {
  if (gateway is OpenAiResponsesGateway) {
    await gateway.close();
  } else if (gateway is AnthropicGateway) {
    await gateway.close();
  }
}
