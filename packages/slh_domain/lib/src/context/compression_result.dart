import '../conversation/message.dart';
import '../tokens/token_count.dart';

/// Result of asking a ContextManager to compress history for a request.
///
/// When [wasCompressed] is false, [messages] is the unchanged input history and
/// [summary] is null. A produced summary normally lives in [messages] (the
/// agentic_harness adapter prepends an upstream summary as a user message and
/// leaves [summary] null). An implementation may instead surface new rolling
/// summary text through [summary] for the caller to place in SessionState.
final class CompressionResult {
  CompressionResult({
    required List<Message> messages,
    required this.wasCompressed,
    required this.beforeTokens,
    required this.afterTokens,
    this.summary,
  }) : messages = List.unmodifiable(messages) {
    if (!beforeTokens.isLocalEstimate || !afterTokens.isLocalEstimate) {
      throw ArgumentError(
        'Compression before/after counts must both be local estimates.',
      );
    }
    if (summary != null && summary!.trim().isEmpty) {
      throw ArgumentError.value(
        summary,
        'summary',
        'A produced summary must not be empty.',
      );
    }
    if (!wasCompressed && summary != null) {
      throw ArgumentError(
        'An unchanged result must not carry a new rolling summary.',
      );
    }
  }

  final List<Message> messages;
  final bool wasCompressed;
  final TokenCount beforeTokens;
  final TokenCount afterTokens;

  /// Separately surfaced rolling summary, or null when none exists or when the
  /// summary is already represented as a message in [messages].
  final String? summary;

  /// Positive means tokens saved; negative means the result grew. Callers must
  /// only present positive deltas as savings.
  int get tokenDelta => beforeTokens.value - afterTokens.value;

  @override
  String toString() {
    return 'CompressionResult(wasCompressed: $wasCompressed, '
        'messages: ${messages.length}, before: ${beforeTokens.value}, '
        'after: ${afterTokens.value}, hasSummary: ${summary != null})';
  }
}
