import 'package:slh_domain/slh_domain.dart';

/// Decides what is sent to the model for one turn.
///
/// Implementations are responsible for prompt layering and token discipline:
///
/// * keep [AssembledPrompt.stablePrefix] byte-identical across calls; volatile
///   facts belong in [AssembledPrompt.dynamicContext];
/// * never emit a system message inside [AssembledPrompt.messages];
/// * respect the prompt budget derived from [Budget.availablePromptTokens] and
///   report a local [TokenCount] estimate that labels itself as such;
/// * produce the same output for the same [SessionState], [Budget], and
///   configured policy.
///
/// Assembling a prompt must not call a model or mutate the session.
abstract interface class PromptAssembler {
  AssembledPrompt assemble(SessionState session, Budget budget);
}
