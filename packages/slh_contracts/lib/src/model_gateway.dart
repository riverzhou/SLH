import 'dart:async';

import 'package:slh_domain/slh_domain.dart';

/// Talks to an inference backend through one streaming contract.
///
/// A stream emits zero or more [ModelTextDelta] / [ModelThinkingDelta] events,
/// optional [ModelToolCallStarted] / [ModelToolCallFinished] and
/// [ModelSubagentStarted] / [ModelSubagentProgress] / [ModelSubagentFinished]
/// lifecycle observations from the same run, followed by exactly one terminal
/// event: [ModelCompleted], [ModelFailed], or [ModelCancelled].
/// Failures are delivered in-band as the terminal [ModelFailed]; implementations
/// must not leave a request hanging or append events after the terminal one.
///
/// If [cancel] is already cancelled, the stream emits only [ModelCancelled].
/// If it is cancelled while streaming, backend work must be stopped and the
/// stream must finish with [ModelCancelled]. [ModelCompleted.usage] is null
/// when the backend did not report usage; it must never be synthesized.
///
/// [countTokens] is SLH's own deterministic local estimate. Its result must
/// have [TokenCountSource.localEstimate] and is never provider-reported usage.
abstract interface class ModelGateway {
  Stream<ModelEvent> stream(AssembledPrompt prompt, CancelToken? cancel);

  TokenCount countTokens(String text);
}
