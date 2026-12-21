import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

/// Reads one explicitly entered local trace path using the bounded metadata-
/// only reader, then derives only aggregate summary and sanitized timeline.
///
/// The app composition root supplies this callback to the UI; the UI itself
/// never performs file IO. File/format errors propagate to the dialog, which
/// shows a generic failure without echoing trace content.
Future<TraceMetadataViewData> loadLocalTraceMetadataView(
  String path, {
  Set<TraceEventKind>? onlyKinds,
}) async {
  final records = await readTraceMetadataFile(path);
  return TraceMetadataViewData(
    summary: summarizeTraceMetadata(records),
    timelineText: renderTraceMetadataReplay(records, onlyKinds: onlyKinds),
  );
}
