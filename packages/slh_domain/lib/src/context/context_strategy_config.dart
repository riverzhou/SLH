/// Configuration for SLH's context-saving strategies.
///
/// Stable-prefix layering is an invariant of [PromptAssembler] (R3), not a
/// switch. Rolling summary and tool-output truncation are real, configurable
/// strategies. Both default to off until their quality gates are approved.
final class ContextStrategyConfig {
  const ContextStrategyConfig({
    this.rollingSummaryEnabled = false,
    this.summaryThresholdRatio = 1.0,
    this.keepRecentMessages = 6,
    this.toolOutputTruncation = const ToolOutputTruncationPolicy(),
  }) : assert(
         summaryThresholdRatio > 0 && summaryThresholdRatio <= 1,
         'summaryThresholdRatio must be in (0, 1].',
       ),
       assert(
         keepRecentMessages >= 1 && keepRecentMessages <= 1000,
         'keepRecentMessages must be in [1, 1000].',
       );

  final bool rollingSummaryEnabled;

  /// Fraction of the usable window at which rolling compaction may run.
  final double summaryThresholdRatio;

  /// Messages always kept verbatim after compaction.
  final int keepRecentMessages;

  final ToolOutputTruncationPolicy toolOutputTruncation;

  ContextStrategyConfig copyWith({
    bool? rollingSummaryEnabled,
    double? summaryThresholdRatio,
    int? keepRecentMessages,
    ToolOutputTruncationPolicy? toolOutputTruncation,
  }) {
    return ContextStrategyConfig(
      rollingSummaryEnabled:
          rollingSummaryEnabled ?? this.rollingSummaryEnabled,
      summaryThresholdRatio:
          summaryThresholdRatio ?? this.summaryThresholdRatio,
      keepRecentMessages: keepRecentMessages ?? this.keepRecentMessages,
      toolOutputTruncation: toolOutputTruncation ?? this.toolOutputTruncation,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ContextStrategyConfig &&
        other.rollingSummaryEnabled == rollingSummaryEnabled &&
        other.summaryThresholdRatio == summaryThresholdRatio &&
        other.keepRecentMessages == keepRecentMessages &&
        other.toolOutputTruncation == toolOutputTruncation;
  }

  @override
  int get hashCode => Object.hash(
    rollingSummaryEnabled,
    summaryThresholdRatio,
    keepRecentMessages,
    toolOutputTruncation,
  );
}

/// Deterministic head/tail retention for long tool output (R4).
final class ToolOutputTruncationPolicy {
  const ToolOutputTruncationPolicy({
    this.enabled = false,
    this.maxCharacters = 8000,
  }) : assert(maxCharacters >= 256, 'maxCharacters must be at least 256.');

  final bool enabled;

  /// Maximum characters of the model-facing output after cleaning/marking.
  final int maxCharacters;

  ToolOutputTruncationPolicy copyWith({bool? enabled, int? maxCharacters}) {
    return ToolOutputTruncationPolicy(
      enabled: enabled ?? this.enabled,
      maxCharacters: maxCharacters ?? this.maxCharacters,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ToolOutputTruncationPolicy &&
        other.enabled == enabled &&
        other.maxCharacters == maxCharacters;
  }

  @override
  int get hashCode => Object.hash(enabled, maxCharacters);
}
