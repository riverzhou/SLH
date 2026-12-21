/// Versioned metadata-only diagnostic trace record (no raw prompts or tool data).
///
/// This pure domain model does not capture, persist or replay anything. A future
/// opt-in app-owned sink/reader must enforce byte limits and untrusted display.
const String traceSchemaVersion = 'slh.trace.v1';

enum TraceEventKind {
  modelRequest,
  modelUsage,
  toolStarted,
  toolFinished,
  compressionDecision,
  sessionClosed,
}

enum TraceTokenSource { localEstimate, providerReported }

final class TraceRecord {
  TraceRecord._({
    required this.index,
    required this.kind,
    this.timestamp,
    this.durationMs,
    this.profileId,
    this.promptProfileId,
    this.toolName,
    this.success,
    this.inputTokens,
    this.outputTokens,
    this.tokenSource,
    this.beforeTokens,
    this.afterTokens,
    this.retainedMessages,
    this.droppedMessages,
  }) {
    if (index < 0 || index > 100000000) {
      throw ArgumentError(
        'trace index must be a bounded non-negative integer.',
      );
    }
    if (timestamp != null && !timestamp!.isUtc) {
      throw ArgumentError('trace timestamp must be UTC when present.');
    }
    if (durationMs != null && (durationMs! < 0 || durationMs! > 3600000)) {
      throw ArgumentError('trace duration must be 0..3600000 ms.');
    }
    if (toolName != null &&
        !RegExp(r'^[a-zA-Z][a-zA-Z0-9_.-]{0,79}$').hasMatch(toolName!)) {
      throw ArgumentError('trace tool name is not a bounded identifier.');
    }
    for (final value in [
      inputTokens,
      outputTokens,
      beforeTokens,
      afterTokens,
    ]) {
      if (value != null && (value < 0 || value > 1000000000)) {
        throw ArgumentError('trace token count is outside its bound.');
      }
    }
    for (final value in [retainedMessages, droppedMessages]) {
      if (value != null && (value < 0 || value > 1000000)) {
        throw ArgumentError('trace message count is outside its bound.');
      }
    }
    final hasTokens =
        inputTokens != null ||
        outputTokens != null ||
        tokenSource != null ||
        beforeTokens != null ||
        afterTokens != null ||
        retainedMessages != null ||
        droppedMessages != null;
    final hasTool = toolName != null || success != null;
    final hasProfile = profileId != null || promptProfileId != null;
    switch (kind) {
      case TraceEventKind.modelRequest:
        _requireSlug(profileId, 'profileId');
        _requireSlug(promptProfileId, 'promptProfileId');
        _forbid(
          hasTokens || hasTool || durationMs != null,
          'modelRequest carries only profile/prompt identifiers.',
        );
      case TraceEventKind.modelUsage:
        _forbid(
          inputTokens == null ||
              outputTokens == null ||
              tokenSource == null ||
              hasTool ||
              hasProfile ||
              beforeTokens != null ||
              afterTokens != null ||
              retainedMessages != null ||
              droppedMessages != null,
          'modelUsage needs input/output tokens, a source and no other metadata.',
        );
      case TraceEventKind.toolStarted:
        _forbid(
          toolName == null ||
              success != null ||
              durationMs != null ||
              hasTokens ||
              hasProfile,
          'toolStarted needs only toolName.',
        );
      case TraceEventKind.toolFinished:
        _forbid(
          toolName == null || success == null || hasTokens || hasProfile,
          'toolFinished needs toolName and success only (plus optional duration).',
        );
      case TraceEventKind.compressionDecision:
        _forbid(
          beforeTokens == null ||
              afterTokens == null ||
              retainedMessages == null ||
              droppedMessages == null ||
              tokenSource != TraceTokenSource.localEstimate ||
              hasTool ||
              hasProfile ||
              inputTokens != null ||
              outputTokens != null ||
              durationMs != null,
          'compressionDecision carries before/after local-estimate tokens and message counts only.',
        );
      case TraceEventKind.sessionClosed:
        _forbid(
          hasTokens || hasTool || hasProfile,
          'sessionClosed carries only timing metadata.',
        );
    }
  }

  factory TraceRecord.modelRequest({
    required int index,
    required String profileId,
    required String promptProfileId,
    DateTime? timestamp,
  }) => TraceRecord._(
    index: index,
    kind: TraceEventKind.modelRequest,
    timestamp: timestamp,
    profileId: profileId,
    promptProfileId: promptProfileId,
  );

  factory TraceRecord.modelUsage({
    required int index,
    required int inputTokens,
    required int outputTokens,
    required TraceTokenSource source,
    int? durationMs,
    DateTime? timestamp,
  }) => TraceRecord._(
    index: index,
    kind: TraceEventKind.modelUsage,
    timestamp: timestamp,
    durationMs: durationMs,
    inputTokens: inputTokens,
    outputTokens: outputTokens,
    tokenSource: source,
  );

  factory TraceRecord.toolStarted({
    required int index,
    required String toolName,
    DateTime? timestamp,
  }) => TraceRecord._(
    index: index,
    kind: TraceEventKind.toolStarted,
    timestamp: timestamp,
    toolName: toolName,
  );

  factory TraceRecord.toolFinished({
    required int index,
    required String toolName,
    required bool success,
    int? durationMs,
    DateTime? timestamp,
  }) => TraceRecord._(
    index: index,
    kind: TraceEventKind.toolFinished,
    timestamp: timestamp,
    durationMs: durationMs,
    toolName: toolName,
    success: success,
  );

  factory TraceRecord.compressionDecision({
    required int index,
    required int beforeTokens,
    required int afterTokens,
    required int retainedMessages,
    required int droppedMessages,
    DateTime? timestamp,
  }) => TraceRecord._(
    index: index,
    kind: TraceEventKind.compressionDecision,
    timestamp: timestamp,
    beforeTokens: beforeTokens,
    afterTokens: afterTokens,
    tokenSource: TraceTokenSource.localEstimate,
    retainedMessages: retainedMessages,
    droppedMessages: droppedMessages,
  );

  factory TraceRecord.sessionClosed({
    required int index,
    int? durationMs,
    DateTime? timestamp,
  }) => TraceRecord._(
    index: index,
    kind: TraceEventKind.sessionClosed,
    timestamp: timestamp,
    durationMs: durationMs,
  );

  final int index;
  final TraceEventKind kind;
  final DateTime? timestamp;
  final int? durationMs;
  final String? profileId;
  final String? promptProfileId;
  final String? toolName;
  final bool? success;
  final int? inputTokens;
  final int? outputTokens;
  final TraceTokenSource? tokenSource;
  final int? beforeTokens;
  final int? afterTokens;
  final int? retainedMessages;
  final int? droppedMessages;

  String get schemaVersion => traceSchemaVersion;

  static void _forbid(bool bad, String message) {
    if (bad) throw ArgumentError(message);
  }

  static void _requireSlug(String? value, String name) {
    if (value == null ||
        value.isEmpty ||
        value.length > 128 ||
        !RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(value)) {
      throw ArgumentError('$name must be a bounded identifier.');
    }
  }
}
