import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slh_domain/slh_domain.dart';

/// Already-validated metadata summary and sanitized timeline for one trace.
class TraceMetadataViewData {
  const TraceMetadataViewData({
    required this.summary,
    required this.timelineText,
  });

  final TraceReplaySummary summary;
  final String timelineText;
}

/// Composition-root supplied loader for one explicitly entered local trace path.
///
/// The UI never opens files itself. The app layer uses the bounded trace
/// reader, validates every record, and returns only aggregate metadata plus
/// already-sanitized timeline text.
typedef TraceMetadataLoader = Future<TraceMetadataViewData> Function(
  String path, {
  Set<TraceEventKind>? onlyKinds,
});

/// Null in tests/embeddings that do not provide a loader; the entry is hidden.
final traceMetadataLoaderProvider = Provider<TraceMetadataLoader?>(
  (ref) => null,
);
