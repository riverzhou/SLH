import 'dart:convert';

import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

/// Explicit opt-in observer that records only bounded TraceRecord metadata.
///
/// It never stores prompts, reasoning, text deltas, tool arguments/results or
/// error messages, and never writes files. Events and errors pass through
/// unchanged; observer accounting failures are ignored rather than disrupting a
/// model stream. Callers choose whether/when to export [records].
final class TraceMetadataRecorder {
  TraceMetadataRecorder({
    required this.profileId,
    required this.promptProfileId,
  });
  final String profileId;
  final String promptProfileId;
  final List<TraceRecord> _records = [];
  int _nextIndex = 0;
  int _dropped = 0;
  int _storedBytes = 0;

  List<TraceRecord> get records => List.unmodifiable(_records);

  /// Count of metadata records skipped to keep the observed model stream safe.
  int get droppedRecords => _dropped;

  void _safe(TraceRecord Function(int index) create) {
    try {
      final record = create(_nextIndex);
      final encodedBytes = utf8
          .encode(encodeTraceRecordJsonLine(record))
          .length;
      if (_records.length >= maxTraceRecordCount ||
          _storedBytes + encodedBytes > maxTraceRecordTotalBytes) {
        // Keep memory bounded to what the explicit exporter can represent.
        _dropped++;
        return;
      }
      _nextIndex++;
      _storedBytes += encodedBytes;
      _records.add(record);
    } on Object {
      // Tracing is an observer: malformed/oversized metadata must never alter
      // the model stream. Count the skip; never expose its raw content.
      _dropped++;
    }
  }

  ModelGateway recordingGateway(ModelGateway inner) =>
      _RecordingModelGateway(inner, this);

  ContextManager recordingContextManager(ContextManager inner) =>
      _RecordingContextManager(inner, this);
}

final class _StreamTraceState {
  _StreamTraceState(this.recorder) : started = Stopwatch()..start();
  final TraceMetadataRecorder recorder;
  final Stopwatch started;
  final Map<String, ({String name, Stopwatch elapsed})> tools = {};
}

final class _RecordingModelGateway implements ModelGateway {
  _RecordingModelGateway(this.inner, this.recorder);
  final ModelGateway inner;
  final TraceMetadataRecorder recorder;

  @override
  TokenCount countTokens(String text) => inner.countTokens(text);

  @override
  Stream<ModelEvent> stream(
    AssembledPrompt prompt,
    CancelToken? cancel,
  ) async* {
    final state = _StreamTraceState(recorder);
    recorder._safe(
      (index) => TraceRecord.modelRequest(
        index: index,
        profileId: recorder.profileId,
        promptProfileId: recorder.promptProfileId,
        timestamp: DateTime.now().toUtc(),
      ),
    );
    try {
      await for (final event in inner.stream(prompt, cancel)) {
        _observe(state, event);
        yield event;
      }
    } finally {
      for (final tool in state.tools.values) {
        tool.elapsed.stop();
      }
      state.started.stop();
      recorder._safe(
        (index) => TraceRecord.sessionClosed(
          index: index,
          durationMs: state.started.elapsedMilliseconds,
          timestamp: DateTime.now().toUtc(),
        ),
      );
    }
  }

  void _observe(_StreamTraceState state, ModelEvent event) {
    if (event is ModelToolCallStarted) {
      state.tools[event.toolCallId] = (
        name: event.name,
        elapsed: Stopwatch()..start(),
      );
      recorder._safe(
        (index) => TraceRecord.toolStarted(
          index: index,
          toolName: event.name,
          timestamp: DateTime.now().toUtc(),
        ),
      );
    } else if (event is ModelToolCallFinished) {
      final started = state.tools.remove(event.toolCallId);
      final elapsed = started?.elapsed;
      elapsed?.stop();
      final name = started?.name ?? 'unknown_tool';
      recorder._safe(
        (index) => TraceRecord.toolFinished(
          index: index,
          toolName: name,
          success: !event.failed,
          durationMs: elapsed?.elapsedMilliseconds,
          timestamp: DateTime.now().toUtc(),
        ),
      );
    } else if (event is ModelCompleted && event.usage != null) {
      final usage = event.usage!;
      final source =
          usage.promptTokens.isProviderReported &&
              usage.completionTokens.isProviderReported
          ? TraceTokenSource.providerReported
          : TraceTokenSource.localEstimate;
      recorder._safe(
        (index) => TraceRecord.modelUsage(
          index: index,
          inputTokens: usage.promptTokens.value,
          outputTokens: usage.completionTokens.value,
          source: source,
          timestamp: DateTime.now().toUtc(),
        ),
      );
    }
  }
}

/// Observes only actual compression decisions from a real ContextManager.
///
/// Messages/usage and the returned [CompressionResult] pass through unchanged.
/// Actual failures propagate untouched; a no-op result emits no metadata.
final class _RecordingContextManager implements ContextManager {
  _RecordingContextManager(this.inner, this.recorder);

  final ContextManager inner;
  final TraceMetadataRecorder recorder;

  @override
  Future<CompressionResult> maybeCompress(
    List<Message> history,
    Usage usage,
  ) async {
    final result = await inner.maybeCompress(history, usage);
    if (result.wasCompressed) {
      final removed = history.length - result.messages.length;
      recorder._safe(
        (index) => TraceRecord.compressionDecision(
          index: index,
          beforeTokens: result.beforeTokens.value,
          afterTokens: result.afterTokens.value,
          retainedMessages: result.messages.length,
          droppedMessages: removed < 0 ? 0 : removed,
          timestamp: DateTime.now().toUtc(),
        ),
      );
    }
    return result;
  }
}
