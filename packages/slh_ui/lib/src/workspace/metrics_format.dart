import 'package:slh_domain/slh_domain.dart';

/// Exact integer with thousands separators. No magnitude rounding is applied:
/// every token figure shown in the inspector comes from the stored value.
String formatInteger(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index += 1) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[index]);
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

String tokenSourceLabel(TokenCountSource source) {
  return source == TokenCountSource.providerReported ? '后端回报' : '本地估算';
}

String formatPercent(double ratio) {
  return '${(ratio * 100).clamp(0, 999).toStringAsFixed(1)}%';
}

/// One decimal token/second, or an em dash when no real timing exists.
String formatSpeed(double? tokensPerSecond) {
  if (tokensPerSecond == null ||
      !tokensPerSecond.isFinite ||
      tokensPerSecond < 0) {
    return '—';
  }
  return tokensPerSecond.toStringAsFixed(1);
}

String formatDurationCompact(Duration? duration) {
  if (duration == null) {
    return '—';
  }
  final milliseconds = duration.inMilliseconds;
  if (milliseconds < 1000) {
    return '${milliseconds}ms';
  }
  final seconds = milliseconds / 1000;
  if (seconds < 60) {
    return '${seconds.toStringAsFixed(1)}s';
  }
  final minutes = duration.inMinutes;
  final remainder = duration.inSeconds - minutes * 60;
  return '${minutes}m ${remainder.toString().padLeft(2, '0')}s';
}
