import 'dart:async';

import 'package:slh_domain/slh_domain.dart';

/// Decides whether and how conversation history is compressed before a call.
///
/// The manager receives its switches and thresholds as construction-time
/// policy. When a policy is disabled, or no threshold is crossed, it returns a
/// result with [CompressionResult.wasCompressed] false and the input history
/// unchanged. [CompressionResult.beforeTokens] and
/// [CompressionResult.afterTokens] must be local estimates.
///
/// Compression must preserve load-bearing facts (paths, parameters, error
/// essentials, format constraints) and a new rolling summary is returned only
/// through [CompressionResult.summary]. Calling this method must not mutate
/// [history] or [usage].
///
/// The operation is asynchronous because real implementations may compress in
/// stages that call a model to summarize older history. That is exactly what
/// agentic_harness's `ContextManager.compact` does.
abstract interface class ContextManager {
  Future<CompressionResult> maybeCompress(List<Message> history, Usage usage);
}
