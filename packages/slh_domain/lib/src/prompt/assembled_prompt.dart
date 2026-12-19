import '../conversation/message.dart';
import '../tokens/budget.dart';
import '../tokens/token_count.dart';

/// The complete, immutable prompt handed to a ModelGateway.
///
/// [stablePrefix] must remain byte-identical across requests. Anything that
/// changes per turn belongs in [dynamicContext]. [systemPrompt] is the stable
/// prefix followed by the dynamic region; [messages] are conversation turns
/// ordered oldest to newest and never contain system text.
final class AssembledPrompt {
  AssembledPrompt({
    required String stablePrefix,
    this.dynamicContext = '',
    List<Message> messages = const [],
    required this.budget,
    required this.promptTokens,
  }) : stablePrefix = _validateStablePrefix(stablePrefix),
       messages = List.unmodifiable(messages) {
    if (promptTokens.source != TokenCountSource.localEstimate) {
      throw ArgumentError.value(
        promptTokens,
        'promptTokens',
        'An assembled prompt must carry a local token estimate, not a '
            'provider-reported usage count.',
      );
    }
    final ids = <String>{};
    for (final message in this.messages) {
      if (!ids.add(message.id)) {
        throw ArgumentError.value(
          message.id,
          'messages',
          'Assembled messages contain duplicate ids.',
        );
      }
    }
  }

  final String stablePrefix;
  final String dynamicContext;
  final List<Message> messages;
  final Budget budget;

  /// Local estimate of the full [systemPrompt] plus [messages].
  final TokenCount promptTokens;

  bool get hasDynamicContext => dynamicContext.isNotEmpty;

  /// Stable prefix followed by the dynamic region, separated by a blank line.
  String get systemPrompt {
    return dynamicContext.isEmpty
        ? stablePrefix
        : '$stablePrefix\n\n$dynamicContext';
  }

  static String _validateStablePrefix(String value) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(
        value,
        'stablePrefix',
        'The stable system prefix must not be empty.',
      );
    }
    return value;
  }

  @override
  String toString() {
    return 'AssembledPrompt(stablePrefixLength: ${stablePrefix.length}, '
        'hasDynamicContext: $hasDynamicContext, messages: ${messages.length}, '
        'promptTokens: $promptTokens)';
  }
}
