/// Token limits for one model request.
///
/// Only [contextWindow] belongs to the model; [maxOutputTokens] and
/// [safetyMarginTokens] are explicit reservations. Everything left is available
/// to prompt assembly. Compression thresholds are policy configuration and do
/// not live in this object.
final class Budget {
  factory Budget({
    required int contextWindow,
    required int maxOutputTokens,
    int safetyMarginTokens = 0,
  }) {
    if (contextWindow <= 0) {
      throw ArgumentError.value(
        contextWindow,
        'contextWindow',
        'Context window must be positive.',
      );
    }
    if (maxOutputTokens < 0) {
      throw ArgumentError.value(
        maxOutputTokens,
        'maxOutputTokens',
        'Output reservation cannot be negative.',
      );
    }
    if (safetyMarginTokens < 0) {
      throw ArgumentError.value(
        safetyMarginTokens,
        'safetyMarginTokens',
        'Safety margin cannot be negative.',
      );
    }
    if (contextWindow - maxOutputTokens - safetyMarginTokens <= 0) {
      throw ArgumentError(
        'Output reservation and safety margin leave no prompt budget.',
      );
    }
    return Budget._(
      contextWindow: contextWindow,
      maxOutputTokens: maxOutputTokens,
      safetyMarginTokens: safetyMarginTokens,
    );
  }

  const Budget._({
    required this.contextWindow,
    required this.maxOutputTokens,
    required this.safetyMarginTokens,
  });

  final int contextWindow;
  final int maxOutputTokens;
  final int safetyMarginTokens;

  /// Tokens left for the assembled prompt after explicit reservations.
  int get availablePromptTokens =>
      contextWindow - maxOutputTokens - safetyMarginTokens;

  @override
  bool operator ==(Object other) {
    return other is Budget &&
        other.contextWindow == contextWindow &&
        other.maxOutputTokens == maxOutputTokens &&
        other.safetyMarginTokens == safetyMarginTokens;
  }

  @override
  int get hashCode =>
      Object.hash(contextWindow, maxOutputTokens, safetyMarginTokens);

  @override
  String toString() {
    return 'Budget(contextWindow: $contextWindow, '
        'maxOutputTokens: $maxOutputTokens, '
        'safetyMarginTokens: $safetyMarginTokens, '
        'availablePromptTokens: $availablePromptTokens)';
  }
}
