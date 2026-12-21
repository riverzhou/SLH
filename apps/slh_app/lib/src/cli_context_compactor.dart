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

/// Builds the CLI request budget and reports domain invariant failures as
/// bounded configuration errors rather than uncaught ArgumentErrors.
Budget cliBudget({required int contextWindow, required int maxOutputTokens}) {
  try {
    return Budget(
      contextWindow: contextWindow,
      maxOutputTokens: maxOutputTokens,
    );
  } on ArgumentError catch (error) {
    throw FormatException(
      error.message?.toString() ?? 'Invalid CLI token budget.',
    );
  }
}

/// Parses the explicit CLI summary opt-in and its bounded policy overrides.
///
/// Returns null when `SLH_SUMMARY` is absent/falsey (the default). Enabling it
/// requires a code session with a loaded prompt asset so its versioned summary
/// instructions can be used by the real context manager.
ContextStrategyConfig? cliSummaryStrategyFromEnvironment(
  Map<String, String> environment, {
  required bool hasCodeSession,
  ContextStrategyConfig? defaults,
}) {
  final enabled =
      _optionalFlag(environment['SLH_SUMMARY']) ??
      (defaults?.rollingSummaryEnabled ?? false);
  if (!enabled) return null;
  if (!hasCodeSession) {
    throw const FormatException(
      'SLH_SUMMARY=1 requires --workspace code mode with a prompt asset, '
      'or a selected model profile with a prompt asset.',
    );
  }

  final rawRatio = environment['SLH_SUMMARY_THRESHOLD']?.trim();
  final ratio = rawRatio == null || rawRatio.isEmpty
      ? defaults?.summaryThresholdRatio ?? 1.0
      : double.tryParse(rawRatio);
  if (ratio == null || !ratio.isFinite || ratio <= 0 || ratio > 1) {
    throw const FormatException(
      'SLH_SUMMARY_THRESHOLD must be a number greater than 0 and at most 1.',
    );
  }

  final rawKeep = environment['SLH_SUMMARY_KEEP']?.trim();
  final keep = rawKeep == null || rawKeep.isEmpty
      ? defaults?.keepRecentMessages ?? 6
      : int.tryParse(rawKeep);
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

/// Parses the explicit CLI R4 tool-output truncation opt-in and bound.
///
/// Returns null when `SLH_TOOL_TRUNC` is absent/falsey (the CLI default).
ToolOutputTruncationPolicy? cliToolTruncationPolicyFromEnvironment(
  Map<String, String> environment, {
  ToolOutputTruncationPolicy? defaults,
}) {
  final enabled =
      _optionalFlag(environment['SLH_TOOL_TRUNC']) ??
      (defaults?.enabled ?? false);
  if (!enabled) return null;
  final rawMax = environment['SLH_TOOL_MAX_CHARS']?.trim();
  final max = rawMax == null || rawMax.isEmpty
      ? defaults?.maxCharacters ?? 8000
      : int.tryParse(rawMax);
  if (max == null || max < 256 || max > 24000) {
    throw const FormatException(
      'SLH_TOOL_MAX_CHARS must be an integer in 256..24000.',
    );
  }
  return ToolOutputTruncationPolicy(enabled: true, maxCharacters: max);
}

/// Resolves a CLI boolean whose precedence is explicit flag > env > profile.
bool cliEffectiveSwitch({
  required bool explicitFlag,
  required String? environmentValue,
  required bool profileDefault,
}) {
  if (explicitFlag) return true;
  return _optionalFlag(environmentValue) ?? profileDefault;
}

/// Normalizes the CLI reasoning effort using the same mapping as the app.
///
/// Precedence is explicit flag > `SLH_REASONING_EFFORT` > profile default.
String? cliEffectiveReasoningEffort({
  required String? explicitFlag,
  required String? environmentValue,
  required String? profileDefault,
}) {
  final env = environmentValue?.trim();
  final raw =
      explicitFlag ??
      (env == null || env.isEmpty ? null : env) ??
      profileDefault;
  final normalized = raw?.trim().toLowerCase();
  if (normalized == null || normalized.isEmpty) return null;
  return switch (normalized) {
    'off' || 'none' => 'none',
    'max' || 'xhigh' => 'xhigh',
    final other => other,
  };
}

/// Resolves an integer CLI option with precedence explicit flag > env > default.
///
/// Empty env is treated as absent; a non-integer or below-[minimum] value throws
/// [FormatException] naming the env variable so the CLI can fail closed.
int cliEffectiveIntOption({
  required int? explicitFlag,
  required String? environmentValue,
  required int fallback,
  required int minimum,
  required String envName,
}) {
  if (explicitFlag != null) return explicitFlag;
  final raw = environmentValue?.trim();
  if (raw == null || raw.isEmpty) return fallback;
  final parsed = int.tryParse(raw);
  if (parsed == null || parsed < minimum) {
    throw FormatException('$envName must be an integer >= $minimum.');
  }
  return parsed;
}

/// Resolves provider aliases with precedence explicit flag > env > profile.
String cliEffectiveProvider({
  required String? explicitFlag,
  required String? environmentValue,
  required String? profileDefault,
}) {
  final String raw;
  if (explicitFlag != null) {
    raw = explicitFlag;
  } else {
    final env = environmentValue?.trim();
    raw = env == null || env.isEmpty ? (profileDefault ?? 'openai') : env;
  }
  final normalized = raw.trim().toLowerCase();
  return switch (normalized) {
    'openai' || 'openai-responses' || 'openai_responses' => 'openai',
    'anthropic' || 'anthropic-messages' => 'anthropic',
    _ => throw FormatException(
      '未知 provider "$normalized"；只能是 openai 或 anthropic。',
    ),
  };
}

/// Resolves an explicit CLI profile selector over `SLH_PROFILE`.
String? cliEffectiveProfileId({
  required String? explicitFlag,
  required String? environmentValue,
}) {
  if (explicitFlag != null) {
    final flag = explicitFlag.trim();
    if (flag.isEmpty) {
      throw const FormatException('--profile 不能为空。');
    }
    return flag;
  }
  final env = environmentValue?.trim();
  return env == null || env.isEmpty ? null : env;
}

bool? _optionalFlag(String? raw) {
  final value = raw?.trim().toLowerCase();
  if (value == null || value.isEmpty) return null;
  return value == '1' || value == 'true' || value == 'on' || value == 'yes';
}
