import 'dart:math' as math;

import 'package:slh_domain/slh_domain.dart';

/// Deterministic, conservative R4 tool-output cleaning and head/tail trimming.
///
/// Disabled returns the input byte-for-byte. Enabled removes ANSI control
/// sequences and trailing whitespace, collapses excessive blank lines, and
/// keeps a marked head and tail when the cleaned output exceeds the configured
/// character limit. It never calls a model or executes scripts.
final class ToolOutputTruncator {
  const ToolOutputTruncator();

  static final _ansi = RegExp(r'\x1B\[[0-?]*[ -/]*[@-~]');
  static final _trailingWhitespace = RegExp(r'[ \t]+$', multiLine: true);
  static final _excessBlankLines = RegExp(r'\n{4,}');

  String truncate(String text, ToolOutputTruncationPolicy policy) {
    if (!policy.enabled) {
      return text;
    }
    final cleaned = _clean(text);
    if (cleaned.length <= policy.maxCharacters) {
      return cleaned;
    }

    final max = policy.maxCharacters;
    var head = (max * 0.65).floor();
    var tail = max - head;
    for (var attempt = 0; attempt < 8; attempt += 1) {
      final marker = _marker(cleaned.length - head - tail);
      final total = head + marker.length + tail;
      if (total <= max) {
        return '${cleaned.substring(0, head)}$marker'
            '${cleaned.substring(cleaned.length - tail)}';
      }
      final excess = total - max;
      final take = math.min(excess, tail);
      tail -= take;
      if (take < excess) {
        head -= excess - take;
      }
    }
    // The limit is at least 256 characters, so the regular path above always
    // fits; this guard still keeps the result within the limit if rules change.
    return cleaned.substring(cleaned.length - max);
  }

  static String _clean(String text) {
    var value = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(_ansi, '');
    value = value.replaceAll(_trailingWhitespace, '');
    value = value.replaceAll(_excessBlankLines, '\n\n\n');
    return value.trim();
  }

  static String _marker(int omitted) {
    return '\n\n[… 已截断 $omitted 字符；保留头部与尾部信息；完整输出未发送 …]\n\n';
  }
}
