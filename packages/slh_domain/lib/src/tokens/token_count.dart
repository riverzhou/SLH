/// Where a token number came from.
enum TokenCountSource {
  /// Calculated locally by SLH (for example, a conservative estimator).
  localEstimate,

  /// Returned by the inference backend, such as an API `usage` field.
  providerReported,
}

/// A non-negative token number together with its provenance.
///
/// Equality includes [source]: ten locally estimated tokens are not the same
/// fact as ten tokens reported by a backend. Use [localEstimate] for results of
/// `ModelGateway.countTokens` and compression measurements; use
/// [providerReported] only when a backend actually returned the number.
final class TokenCount {
  const TokenCount._(this.value, this.source);

  factory TokenCount.localEstimate(int value) {
    return _create(value, TokenCountSource.localEstimate);
  }

  factory TokenCount.providerReported(int value) {
    return _create(value, TokenCountSource.providerReported);
  }

  /// Zero in the local-estimate domain. Does not mean "backend reported zero".
  static const TokenCount zero = TokenCount._(
    0,
    TokenCountSource.localEstimate,
  );

  final int value;
  final TokenCountSource source;

  bool get isLocalEstimate => source == TokenCountSource.localEstimate;

  bool get isProviderReported => source == TokenCountSource.providerReported;

  static TokenCount _create(int value, TokenCountSource source) {
    if (value < 0) {
      throw ArgumentError.value(
        value,
        'value',
        'Token count cannot be negative.',
      );
    }
    return TokenCount._(value, source);
  }

  @override
  bool operator ==(Object other) {
    return other is TokenCount &&
        other.value == value &&
        other.source == source;
  }

  @override
  int get hashCode => Object.hash(value, source);

  @override
  String toString() => 'TokenCount(value: $value, source: ${source.name})';
}
