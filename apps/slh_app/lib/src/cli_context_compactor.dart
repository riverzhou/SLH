import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

/// One CLI turn after optional context compaction.
final class CliContextPreparation {
  const CliContextPreparation({
    required this.history,
    required this.compression,
  });

  final List<Message> history;
  final CompressionResult compression;

  bool get wasCompressed => compression.wasCompressed;
}

/// Carries real context-manager calibration across CLI turns.
///
/// The prior turn's usage is consumed before compression runs and cleared until
/// a turn completes, so a failed/cancelled turn cannot calibrate a later turn
/// with stale usage. Only a reported `wasCompressed` result replaces history.
final class CliContextCompactor {
  CliContextCompactor(this._manager);

  final ContextManager _manager;
  Usage _priorUsage = _zeroUsage;

  Future<CliContextPreparation> prepare(List<Message> history) async {
    final usageForThisCall = _priorUsage;
    _priorUsage = _zeroUsage;
    final result = await _manager.maybeCompress(history, usageForThisCall);
    return CliContextPreparation(
      history: result.wasCompressed
          ? List<Message>.unmodifiable(result.messages)
          : history,
      compression: result,
    );
  }

  void recordCompletedUsage(Usage? usage) {
    _priorUsage = usage ?? _zeroUsage;
  }
}

final Usage _zeroUsage = Usage(
  promptTokens: TokenCount.zero,
  completionTokens: TokenCount.zero,
);

/// Parses the explicit CLI summary opt-in and its bounded policy overrides.
///
/// Returns null when `SLH_SUMMARY` is absent/falsey (the default). Enabling it
/// requires a code session with a loaded prompt asset so its versioned summary
/// instructions can be used by the real context manager.
ContextStrategyConfig? cliSummaryStrategyFromEnvironment(
  Map<String, String> environment, {
  required bool hasCodeSession,
}) {
  if (!_truthy(environment['SLH_SUMMARY'])) return null;
  if (!hasCodeSession) {
    throw const FormatException(
      'SLH_SUMMARY=1 requires --workspace code mode with a prompt asset.',
    );
  }

  final rawRatio = environment['SLH_SUMMARY_THRESHOLD']?.trim();
  final ratio = rawRatio == null || rawRatio.isEmpty
      ? 1.0
      : double.tryParse(rawRatio);
  if (ratio == null || !ratio.isFinite || ratio <= 0 || ratio > 1) {
    throw const FormatException(
      'SLH_SUMMARY_THRESHOLD must be a number greater than 0 and at most 1.',
    );
  }

  final rawKeep = environment['SLH_SUMMARY_KEEP']?.trim();
  final keep = rawKeep == null || rawKeep.isEmpty ? 6 : int.tryParse(rawKeep);
  if (keep == null || keep < 1 || keep > 1000) {
    throw const FormatException(
      'SLH_SUMMARY_KEEP must be an integer in 1..1000.',
    );
  }

  return ContextStrategyConfig(
    rollingSummaryEnabled: true,
    summaryThresholdRatio: ratio,
    keepRecentMessages: keep,
  );
}

bool _truthy(String? raw) {
  final value = raw?.trim().toLowerCase();
  return value == '1' || value == 'true' || value == 'on' || value == 'yes';
}
