import '../tokens/usage.dart';

/// Why a model response finished normally.
enum FinishReason { stop, length, refusal }

/// A streaming event emitted by a ModelGateway.
///
/// A stream emits zero or more [ModelTextDelta] / [ModelThinkingDelta] and
/// optional subagent/tool-call lifecycle events, followed by exactly one
/// terminal event: [ModelCompleted], [ModelFailed], or [ModelCancelled].
/// Observation events are not terminal and never replace the final event.
sealed class ModelEvent {
  const ModelEvent();
}

/// A delegated subagent task started inside the current model run.
final class ModelSubagentStarted extends ModelEvent {
  const ModelSubagentStarted({required this.taskId, required this.label});

  /// Stable id shared by later progress/finished events for this task.
  final String taskId;

  /// Short human-readable label derived from the delegated task.
  final String label;

  @override
  bool operator ==(Object other) {
    return other is ModelSubagentStarted &&
        other.taskId == taskId &&
        other.label == label;
  }

  @override
  int get hashCode => Object.hash(ModelSubagentStarted, taskId, label);

  @override
  String toString() => 'ModelSubagentStarted(taskId: $taskId, label: $label)';
}

/// Progress text reported while a subagent task is running.
final class ModelSubagentProgress extends ModelEvent {
  const ModelSubagentProgress({required this.taskId, required this.message});

  final String taskId;
  final String message;

  @override
  bool operator ==(Object other) {
    return other is ModelSubagentProgress &&
        other.taskId == taskId &&
        other.message == message;
  }

  @override
  int get hashCode => Object.hash(ModelSubagentProgress, taskId, message);

  @override
  String toString() =>
      'ModelSubagentProgress(taskId: $taskId, message: $message)';
}

/// A subagent task ended. [failed] is true when it returned an error.
final class ModelSubagentFinished extends ModelEvent {
  const ModelSubagentFinished({
    required this.taskId,
    required this.failed,
    this.resultSummary,
  });

  final String taskId;
  final bool failed;

  /// A short summary, or null when the subagent returned no text.
  final String? resultSummary;

  @override
  bool operator ==(Object other) {
    return other is ModelSubagentFinished &&
        other.taskId == taskId &&
        other.failed == failed &&
        other.resultSummary == resultSummary;
  }

  @override
  int get hashCode =>
      Object.hash(ModelSubagentFinished, taskId, failed, resultSummary);

  @override
  String toString() {
    return 'ModelSubagentFinished(taskId: $taskId, failed: $failed, '
        'hasSummary: ${resultSummary != null})';
  }
}

/// Incremental text produced by the model.
final class ModelTextDelta extends ModelEvent {
  ModelTextDelta(this.text) {
    if (text.isEmpty) {
      throw ArgumentError.value(
        text,
        'text',
        'A text delta must contain at least one character.',
      );
    }
  }

  final String text;

  @override
  bool operator ==(Object other) {
    return other is ModelTextDelta && other.text == text;
  }

  @override
  int get hashCode => Object.hash(ModelTextDelta, text);

  @override
  String toString() => 'ModelTextDelta(length: ${text.length})';
}

/// Provider-supplied thinking text (a reasoning summary or thinking delta).
///
/// This is only what the provider exposes; SLH never invents or extracts hidden
/// chain-of-thought locally.
final class ModelThinkingDelta extends ModelEvent {
  ModelThinkingDelta(this.text) {
    if (text.isEmpty) {
      throw ArgumentError.value(
        text,
        'text',
        'A thinking delta must contain at least one character.',
      );
    }
  }

  final String text;

  @override
  bool operator ==(Object other) {
    return other is ModelThinkingDelta && other.text == text;
  }

  @override
  int get hashCode => Object.hash(ModelThinkingDelta, text);

  @override
  String toString() => 'ModelThinkingDelta(length: ${text.length})';
}

/// A tool call started inside the current run. [detail] is the expanded,
/// human-readable input (for example the delegated task brief).
final class ModelToolCallStarted extends ModelEvent {
  const ModelToolCallStarted({
    required this.toolCallId,
    required this.name,
    required this.label,
    this.detail,
  });

  final String toolCallId;
  final String name;
  final String label;
  final String? detail;

  @override
  bool operator ==(Object other) {
    return other is ModelToolCallStarted &&
        other.toolCallId == toolCallId &&
        other.name == name &&
        other.label == label &&
        other.detail == detail;
  }

  @override
  int get hashCode =>
      Object.hash(ModelToolCallStarted, toolCallId, name, label, detail);

  @override
  String toString() =>
      'ModelToolCallStarted(toolCallId: $toolCallId, name: $name, label: $label)';
}

/// A tool call finished. [output] is the tool result when one was available.
final class ModelToolCallFinished extends ModelEvent {
  const ModelToolCallFinished({
    required this.toolCallId,
    required this.failed,
    this.output,
  });

  final String toolCallId;
  final bool failed;
  final String? output;

  @override
  bool operator ==(Object other) {
    return other is ModelToolCallFinished &&
        other.toolCallId == toolCallId &&
        other.failed == failed &&
        other.output == output;
  }

  @override
  int get hashCode =>
      Object.hash(ModelToolCallFinished, toolCallId, failed, output);

  @override
  String toString() =>
      'ModelToolCallFinished(toolCallId: $toolCallId, failed: $failed)';
}

/// Terminal event for a normally completed response.
final class ModelCompleted extends ModelEvent {
  const ModelCompleted({required this.finishReason, this.usage});

  final FinishReason finishReason;

  /// Null when the backend did not report usage; never a fabricated zero.
  final Usage? usage;

  @override
  bool operator ==(Object other) {
    return other is ModelCompleted &&
        other.finishReason == finishReason &&
        other.usage == usage;
  }

  @override
  int get hashCode => Object.hash(ModelCompleted, finishReason, usage);

  @override
  String toString() {
    return 'ModelCompleted(finishReason: ${finishReason.name}, '
        'hasUsage: ${usage != null})';
  }
}

/// Terminal event for a failed request or response.
final class ModelFailed extends ModelEvent {
  ModelFailed({required this.message, this.code, this.retryable = false}) {
    if (message.trim().isEmpty) {
      throw ArgumentError.value(
        message,
        'message',
        'A failure event must carry a non-empty message.',
      );
    }
  }

  final String message;

  /// Optional machine-readable backend error code.
  final String? code;
  final bool retryable;

  @override
  bool operator ==(Object other) {
    return other is ModelFailed &&
        other.message == message &&
        other.code == code &&
        other.retryable == retryable;
  }

  @override
  int get hashCode => Object.hash(ModelFailed, message, code, retryable);

  @override
  String toString() {
    return 'ModelFailed(code: $code, retryable: $retryable, '
        'message: $message)';
  }
}

/// Terminal event for a request cancelled through its CancelToken.
final class ModelCancelled extends ModelEvent {
  const ModelCancelled({this.reason});

  final String? reason;

  @override
  bool operator ==(Object other) {
    return other is ModelCancelled && other.reason == reason;
  }

  @override
  int get hashCode => Object.hash(ModelCancelled, reason);

  @override
  String toString() => 'ModelCancelled(reason: $reason)';
}
