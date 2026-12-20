import 'package:slh_domain/slh_domain.dart';

/// SLH's deterministic local token heuristic.
///
/// This is intentionally not a vendor tokenizer: it labels every result as
/// [TokenCountSource.localEstimate]. ASCII letters/digits are grouped roughly
/// four characters per token; whitespace separates groups and costs nothing;
/// punctuation and non-ASCII characters count as one token each. Messages add
/// a small fixed framing overhead; each attached image is charged a fixed
/// 1200-token allowance independent of pixels (matching the pinned context
/// manager's coarse allowance). Treat the number as a relative budget signal,
/// not an exact tokenizer result.
final class SlhTokenEstimator {
  const SlhTokenEstimator();

  static const int _messageFramingTokens = 4;
  static const int _imageTokens = 1200;

  TokenCount countTokens(String text) {
    return TokenCount.localEstimate(_countText(text));
  }

  TokenCount countMessages(Iterable<Message> messages) {
    var total = 0;
    for (final message in messages) {
      total +=
          _messageFramingTokens +
          _countText(message.content) +
          message.images.length * _imageTokens;
    }
    return TokenCount.localEstimate(total);
  }

  /// Estimate a rendered system prompt plus conversation messages.
  TokenCount countPrompt({
    required String systemPrompt,
    required Iterable<Message> messages,
  }) {
    return TokenCount.localEstimate(
      _countText(systemPrompt) + countMessages(messages).value,
    );
  }

  int _countText(String text) {
    var tokens = 0;
    var asciiRun = 0;

    void flushAscii() {
      if (asciiRun > 0) {
        tokens += (asciiRun + 3) ~/ 4;
        asciiRun = 0;
      }
    }

    for (final rune in text.runes) {
      if (_isAsciiAlphaNumeric(rune)) {
        asciiRun += 1;
        continue;
      }
      flushAscii();
      if (!_isWhitespace(rune)) {
        tokens += 1;
      }
    }
    flushAscii();
    return tokens;
  }

  bool _isAsciiAlphaNumeric(int rune) {
    return (rune >= 0x30 && rune <= 0x39) ||
        (rune >= 0x41 && rune <= 0x5A) ||
        (rune >= 0x61 && rune <= 0x7A);
  }

  bool _isWhitespace(int rune) {
    return rune == 0x20 ||
        rune == 0x09 ||
        rune == 0x0A ||
        rune == 0x0D ||
        rune == 0x0B ||
        rune == 0x0C;
  }
}
