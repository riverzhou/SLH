import 'dart:convert';

import 'trace_record.dart';
import 'trace_record_codec.dart';

/// Maximum characters produced by one bounded metadata replay rendering.
const int maxTraceMetadataReplayChars = 200000;

/// Counts and recorded token sums for one already-validated metadata sequence.
///
/// These values describe only the supplied records. They are not a complete
/// session accounting when the recorder retained only a bounded prefix.
final class TraceReplaySummary {
  const TraceReplaySummary({
    required this.recordCount,
    required this.modelRequestCount,
    required this.modelUsageCount,
    required this.toolStartedCount,
    required this.toolFinishedSuccessCount,
    required this.toolFinishedFailureCount,
    required this.compressionDecisionCount,
    required this.sessionClosedCount,
    required this.providerReportedInputTokens,
    required this.providerReportedOutputTokens,
    required this.localEstimateInputTokens,
    required this.localEstimateOutputTokens,
    required this.compressionBeforeTokens,
    required this.compressionAfterTokens,
    required this.compressionRetainedMessages,
    required this.compressionDroppedMessages,
  });

  final int recordCount;
  final int modelRequestCount;
  final int modelUsageCount;
  final int toolStartedCount;
  final int toolFinishedSuccessCount;
  final int toolFinishedFailureCount;
  final int compressionDecisionCount;
  final int sessionClosedCount;
  final int providerReportedInputTokens;
  final int providerReportedOutputTokens;
  final int localEstimateInputTokens;
  final int localEstimateOutputTokens;
  final int compressionBeforeTokens;
  final int compressionAfterTokens;
  final int compressionRetainedMessages;
  final int compressionDroppedMessages;

  /// Serializes only bounded aggregate metadata for machine consumption.
  ///
  /// No raw trace record fields (identifiers, tool names, timestamps or text)
  /// are included. The returned plain map is ready for `jsonEncode`.
  Map<String, Object?> toJson() => {
    'schema': 'slh.trace.metadata_summary.v1',
    'scope': 'loaded_records',
    'record_count': recordCount,
    'counts': {
      'model_request': modelRequestCount,
      'model_usage': modelUsageCount,
      'tool_started': toolStartedCount,
      'tool_finished_ok': toolFinishedSuccessCount,
      'tool_finished_failed': toolFinishedFailureCount,
      'compression_decision': compressionDecisionCount,
      'session_closed': sessionClosedCount,
    },
    'tokens': {
      'provider_reported': {
        'input': providerReportedInputTokens,
        'output': providerReportedOutputTokens,
      },
      'local_estimate': {
        'input': localEstimateInputTokens,
        'output': localEstimateOutputTokens,
      },
    },
    'compression': {
      'before_tokens': compressionBeforeTokens,
      'after_tokens': compressionAfterTokens,
      'retained_messages': compressionRetainedMessages,
      'dropped_messages': compressionDroppedMessages,
    },
  };
}

/// Summarizes only metadata actually present in [records].
///
/// The iterable is bounded to [maxTraceRecordCount] records and must carry
/// strictly increasing event indexes. Missing values are never fabricated as
/// zero; token buckets are summed separately by their recorded source.
TraceReplaySummary summarizeTraceMetadata(Iterable<TraceRecord> records) {
  final bounded = _checkedTraceSequence(records);
  var modelRequestCount = 0;
  var modelUsageCount = 0;
  var toolStartedCount = 0;
  var toolFinishedSuccessCount = 0;
  var toolFinishedFailureCount = 0;
  var compressionDecisionCount = 0;
  var sessionClosedCount = 0;
  var providerReportedInputTokens = 0;
  var providerReportedOutputTokens = 0;
  var localEstimateInputTokens = 0;
  var localEstimateOutputTokens = 0;
  var compressionBeforeTokens = 0;
  var compressionAfterTokens = 0;
  var compressionRetainedMessages = 0;
  var compressionDroppedMessages = 0;

  for (final record in bounded) {
    switch (record.kind) {
      case TraceEventKind.modelRequest:
        modelRequestCount++;
        break;
      case TraceEventKind.modelUsage:
        modelUsageCount++;
        if (record.tokenSource == TraceTokenSource.providerReported) {
          providerReportedInputTokens += record.inputTokens ?? 0;
          providerReportedOutputTokens += record.outputTokens ?? 0;
        } else if (record.tokenSource == TraceTokenSource.localEstimate) {
          localEstimateInputTokens += record.inputTokens ?? 0;
          localEstimateOutputTokens += record.outputTokens ?? 0;
        }
        break;
      case TraceEventKind.toolStarted:
        toolStartedCount++;
        break;
      case TraceEventKind.toolFinished:
        if (record.success == true) {
          toolFinishedSuccessCount++;
        } else {
          toolFinishedFailureCount++;
        }
        break;
      case TraceEventKind.compressionDecision:
        compressionDecisionCount++;
        compressionBeforeTokens += record.beforeTokens ?? 0;
        compressionAfterTokens += record.afterTokens ?? 0;
        compressionRetainedMessages += record.retainedMessages ?? 0;
        compressionDroppedMessages += record.droppedMessages ?? 0;
        break;
      case TraceEventKind.sessionClosed:
        sessionClosedCount++;
        break;
    }
  }

  return TraceReplaySummary(
    recordCount: bounded.length,
    modelRequestCount: modelRequestCount,
    modelUsageCount: modelUsageCount,
    toolStartedCount: toolStartedCount,
    toolFinishedSuccessCount: toolFinishedSuccessCount,
    toolFinishedFailureCount: toolFinishedFailureCount,
    compressionDecisionCount: compressionDecisionCount,
    sessionClosedCount: sessionClosedCount,
    providerReportedInputTokens: providerReportedInputTokens,
    providerReportedOutputTokens: providerReportedOutputTokens,
    localEstimateInputTokens: localEstimateInputTokens,
    localEstimateOutputTokens: localEstimateOutputTokens,
    compressionBeforeTokens: compressionBeforeTokens,
    compressionAfterTokens: compressionAfterTokens,
    compressionRetainedMessages: compressionRetainedMessages,
    compressionDroppedMessages: compressionDroppedMessages,
  );
}

/// Renders the aggregate metadata summary as one bounded JSON line.
///
/// The same sequence validation as the text replay applies; missing recorded
/// values are never invented and token sources stay separate. Only counts,
/// token sums and compression totals are emitted (no timeline or raw fields).
String renderTraceMetadataSummaryJson(Iterable<TraceRecord> records) =>
    '${jsonEncode(summarizeTraceMetadata(records).toJson())}\n';

/// Renders a read-only plain-text metadata timeline with at most
/// [maxTraceMetadataReplayChars] UTF-16 code units.
///
/// It performs no I/O, model calls, tool execution or state restoration. The
/// output is controlled-vocabulary ASCII: identifiers/timestamps were already
/// validated by [TraceRecord], so untrusted metadata cannot inject HTML or
/// Markdown structure. When the timeline exceeds the output bound, it is cut
/// only at a record boundary and an explicit `timeline_truncated` line states
/// how many records were shown while summary counts still cover all records.
/// With [summaryOnly] true, the timeline is omitted and an explicit
/// `timeline_omitted` marker is emitted; all input validation and summary
/// counts still cover every loaded record.
String renderTraceMetadataReplay(
  Iterable<TraceRecord> records, {
  bool summaryOnly = false,
  Set<TraceEventKind>? onlyKinds,
}) {
  if (onlyKinds != null && onlyKinds.isEmpty) {
    throw ArgumentError.value(onlyKinds, 'onlyKinds', 'must not be empty');
  }
  if (summaryOnly && onlyKinds != null) {
    throw ArgumentError(
      'onlyKinds cannot be combined with summaryOnly output.',
    );
  }
  final bounded = _checkedTraceSequence(records);
  final summary = summarizeTraceMetadata(bounded);
  final buffer = StringBuffer()
    ..writeln(
      'SLH trace metadata replay '
      '(read-only; metadata only; untrusted input; '
      'partial traces are not complete sessions)',
    )
    ..writeln('records: ${summary.recordCount}')
    ..writeln(
      'counts: model_request=${summary.modelRequestCount} '
      'model_usage=${summary.modelUsageCount} '
      'tool_started=${summary.toolStartedCount} '
      'tool_finished_ok=${summary.toolFinishedSuccessCount} '
      'tool_finished_failed=${summary.toolFinishedFailureCount} '
      'compression_decision=${summary.compressionDecisionCount} '
      'session_closed=${summary.sessionClosedCount}',
    )
    ..writeln(
      'tokens: provider_reported '
      'input=${summary.providerReportedInputTokens} '
      'output=${summary.providerReportedOutputTokens}; '
      'local_estimate '
      'input=${summary.localEstimateInputTokens} '
      'output=${summary.localEstimateOutputTokens} '
      '(recorded usage sums only)',
    )
    ..writeln(
      'compression: before_tokens=${summary.compressionBeforeTokens} '
      'after_tokens=${summary.compressionAfterTokens} '
      'retained_messages=${summary.compressionRetainedMessages} '
      'dropped_messages=${summary.compressionDroppedMessages} '
      '(recorded decisions only; not a savings claim)',
    );

  if (summaryOnly) {
    buffer.writeln(
      'timeline_omitted: true (summary-only output; summary counts cover all '
      'loaded records)',
    );
    return buffer.toString();
  }
  buffer.writeln('timeline:');
  final sortedKinds = onlyKinds == null
      ? null
      : (onlyKinds.toList()..sort((a, b) => a.index.compareTo(b.index)));
  if (sortedKinds != null) {
    buffer.writeln(
      'timeline_filter: kinds=${sortedKinds.map(_kindName).join(',')} '
      '(summary counts still cover all ${bounded.length} loaded records)',
    );
  }
  final timelineRecords = sortedKinds == null
      ? bounded
      : bounded.where((record) => sortedKinds.contains(record.kind)).toList();

  if (timelineRecords.isEmpty) {
    buffer.writeln(
      sortedKinds == null
          ? 'timeline_empty: true (no metadata records in this file)'
          : 'timeline_empty_filtered: true (0 matching of ${bounded.length} '
                'loaded metadata records)',
    );
    return buffer.toString();
  }

  // Leave room for the explicit truncation line so a large valid trace never
  // disappears silently or overruns the output bound.
  const truncationReserve = 180;
  var shown = 0;
  for (final record in timelineRecords) {
    final line = _recordTimelineLine(record);
    if (buffer.length + line.length + 1 + truncationReserve >
        maxTraceMetadataReplayChars) {
      break;
    }
    buffer.writeln(line);
    shown++;
  }
  if (shown < timelineRecords.length) {
    buffer.writeln(
      'timeline_truncated: true shown=$shown total=${timelineRecords.length} '
      'omitted=${timelineRecords.length - shown} '
      '(summary counts cover all loaded records)',
    );
  }
  return buffer.toString();
}

List<TraceRecord> _checkedTraceSequence(Iterable<TraceRecord> records) {
  final result = <TraceRecord>[];
  var previousIndex = -1;
  for (final record in records) {
    if (result.length >= maxTraceRecordCount) {
      throw const FormatException(
        'trace replay exceeds the record count bound.',
      );
    }
    if (record.index <= previousIndex) {
      throw const FormatException(
        'trace replay requires strictly increasing event indexes.',
      );
    }
    previousIndex = record.index;
    result.add(record);
  }
  return result;
}

String _recordTimelineLine(TraceRecord record) {
  final buffer = StringBuffer()
    ..write('[${record.index}] ')
    ..write(
      'timestamp=${record.timestamp?.toUtc().toIso8601String() ?? 'unknown'}',
    )
    ..write(' ${_kindName(record.kind)}');
  switch (record.kind) {
    case TraceEventKind.modelRequest:
      buffer.write(
        ' profile=${record.profileId ?? 'unknown'} '
        'prompt_profile=${record.promptProfileId ?? 'unknown'}',
      );
      break;
    case TraceEventKind.modelUsage:
      buffer.write(
        ' input_tokens=${record.inputTokens ?? 'unknown'} '
        'output_tokens=${record.outputTokens ?? 'unknown'} '
        'source=${_sourceName(record.tokenSource)} '
        'duration_ms=${record.durationMs ?? 'unknown'}',
      );
      break;
    case TraceEventKind.toolStarted:
      buffer.write(' tool=${record.toolName ?? 'unknown'}');
      break;
    case TraceEventKind.toolFinished:
      buffer.write(
        ' tool=${record.toolName ?? 'unknown'} '
        'success=${record.success ?? 'unknown'} '
        'duration_ms=${record.durationMs ?? 'unknown'}',
      );
      break;
    case TraceEventKind.compressionDecision:
      buffer.write(
        ' before_tokens=${record.beforeTokens ?? 'unknown'} '
        'after_tokens=${record.afterTokens ?? 'unknown'} '
        'retained_messages=${record.retainedMessages ?? 'unknown'} '
        'dropped_messages=${record.droppedMessages ?? 'unknown'} '
        'source=${_sourceName(record.tokenSource)}',
      );
      break;
    case TraceEventKind.sessionClosed:
      buffer.write(' duration_ms=${record.durationMs ?? 'unknown'}');
      break;
  }
  return buffer.toString();
}

String _kindName(TraceEventKind kind) => switch (kind) {
  TraceEventKind.modelRequest => 'model_request',
  TraceEventKind.modelUsage => 'model_usage',
  TraceEventKind.toolStarted => 'tool_started',
  TraceEventKind.toolFinished => 'tool_finished',
  TraceEventKind.compressionDecision => 'compression_decision',
  TraceEventKind.sessionClosed => 'session_closed',
};

/// Parses a timeline filter kind name; returns null for an unsupported name.
TraceEventKind? traceEventKindFromName(String name) => switch (name) {
  'model_request' => TraceEventKind.modelRequest,
  'model_usage' => TraceEventKind.modelUsage,
  'tool_started' => TraceEventKind.toolStarted,
  'tool_finished' => TraceEventKind.toolFinished,
  'compression_decision' => TraceEventKind.compressionDecision,
  'session_closed' => TraceEventKind.sessionClosed,
  _ => null,
};

String _sourceName(TraceTokenSource? source) => switch (source) {
  TraceTokenSource.providerReported => 'provider_reported',
  TraceTokenSource.localEstimate => 'local_estimate',
  null => 'unknown',
};
