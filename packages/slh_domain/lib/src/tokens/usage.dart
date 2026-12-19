import 'token_count.dart';

/// Token usage for a model exchange.
///
/// Counts carry their own [TokenCount.source]. A missing cached count is
/// unknown, not zero. When [cachedPromptTokens] is present, both it and
/// [promptTokens] must be provider-reported so a cache hit ratio compares the
/// same kind of measurement.
final class Usage {
  Usage({
    required this.promptTokens,
    required this.completionTokens,
    this.cachedPromptTokens,
  }) {
    final cached = cachedPromptTokens;
    if (cached != null) {
      if (!cached.isProviderReported || !promptTokens.isProviderReported) {
        throw ArgumentError(
          'Cached prompt usage requires provider-reported prompt and cached '
          'token counts.',
        );
      }
      if (cached.value > promptTokens.value) {
        throw ArgumentError.value(
          cached.value,
          'cachedPromptTokens',
          'Cached prompt tokens cannot exceed prompt tokens.',
        );
      }
    }
  }

  final TokenCount promptTokens;
  final TokenCount completionTokens;

  /// Null means the backend did not report cache usage.
  final TokenCount? cachedPromptTokens;

  bool get hasProviderReportedPrompt => promptTokens.isProviderReported;

  @override
  bool operator ==(Object other) {
    return other is Usage &&
        other.promptTokens == promptTokens &&
        other.completionTokens == completionTokens &&
        other.cachedPromptTokens == cachedPromptTokens;
  }

  @override
  int get hashCode =>
      Object.hash(promptTokens, completionTokens, cachedPromptTokens);

  @override
  String toString() {
    return 'Usage(promptTokens: $promptTokens, '
        'completionTokens: $completionTokens, '
        'cachedPromptTokens: $cachedPromptTokens)';
  }
}
