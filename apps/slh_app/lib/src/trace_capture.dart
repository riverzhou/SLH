import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_contracts/slh_contracts.dart';

/// Explicit, local-only metadata trace capture chosen by the composition root.
///
/// Disabled by default. When enabled, the caller must provide a new explicit
/// Windows export path and owns calling [exportOnClose]. No raw prompt, model
/// text, tool arguments/results or error messages are captured or written.
final class OptInTraceCapture {
  OptInTraceCapture._(this.exportPath, this._recorder);

  final String exportPath;
  final TraceMetadataRecorder _recorder;

  static OptInTraceCapture? maybeCreate({
    required bool enabled,
    required String? exportPath,
    required String profileId,
    required String promptProfileId,
  }) {
    if (!enabled) return null;
    final path = exportPath?.trim() ?? '';
    if (path.isEmpty) {
      throw ArgumentError.value(
        exportPath,
        'SLH_TRACE_EXPORT_PATH',
        'Explicit new export path is required when SLH_TRACE_CAPTURE=1.',
      );
    }
    if (!Platform.isWindows) {
      throw UnsupportedError(
        'Trace metadata export is currently verified on Windows only.',
      );
    }
    try {
      if (FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw ArgumentError.value(
          exportPath,
          'SLH_TRACE_EXPORT_PATH',
          'Export destination must not already exist.',
        );
      }
      final parent = File(path).parent;
      if (FileSystemEntity.typeSync(parent.path, followLinks: true) !=
          FileSystemEntityType.directory) {
        throw ArgumentError.value(
          exportPath,
          'SLH_TRACE_EXPORT_PATH',
          'Export parent directory must already exist.',
        );
      }
    } on FileSystemException {
      throw ArgumentError.value(
        exportPath,
        'SLH_TRACE_EXPORT_PATH',
        'Export destination could not be checked.',
      );
    }
    return OptInTraceCapture._(
      path,
      TraceMetadataRecorder(
        profileId: profileId,
        promptProfileId: promptProfileId,
      ),
    );
  }

  ModelGateway wrap(ModelGateway inner) => _recorder.recordingGateway(inner);

  ContextManager wrapContextManager(ContextManager inner) =>
      _recorder.recordingContextManager(inner);

  int get droppedRecords => _recorder.droppedRecords;

  /// Writes only metadata records observed so far to the new export path.
  Future<void> exportOnClose() async {
    await writeNewTraceMetadataFile(exportPath, _recorder.records);
  }
}
