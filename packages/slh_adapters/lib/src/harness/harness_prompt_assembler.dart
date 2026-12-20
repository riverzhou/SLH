import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

import 'slh_token_estimator.dart';

/// SLH-owned prompt layering used alongside the harness adapter.
///
/// The instructions passed at construction are the byte-stable prefix. Only
/// the rolling summary and an optional caller-provided dynamic context are
/// placed in the dynamic region. Conversation history is kept separate from
/// system text and never mutates the prefix.
final class HarnessPromptAssembler implements PromptAssembler {
  /// [dynamicContextProvider], when provided, is invoked on every [assemble]
  /// so it can reflect fresh local state. Its non-empty result goes only in
  /// [AssembledPrompt.dynamicContext], never in the byte-stable prefix.
  HarnessPromptAssembler({
    required String stableInstructions,
    this.dynamicContextProvider,
  }) : stableInstructions = _validateInstructions(stableInstructions);

  final String stableInstructions;
  final String Function()? dynamicContextProvider;

  static const _estimator = SlhTokenEstimator();
  static const _summaryHeading = 'Conversation summary:\n';

  @override
  AssembledPrompt assemble(SessionState session, Budget budget) {
    final summary = session.rollingSummary;
    final summaryContext = summary == null ? '' : '$_summaryHeading$summary';
    final extraContext = dynamicContextProvider?.call().trim() ?? '';
    final dynamicContext = [
      if (summaryContext.isNotEmpty) summaryContext,
      if (extraContext.isNotEmpty) extraContext,
    ].join('\n\n');
    final systemPrompt = dynamicContext.isEmpty
        ? stableInstructions
        : '$stableInstructions\n\n$dynamicContext';
    final promptTokens = _estimator.countPrompt(
      systemPrompt: systemPrompt,
      messages: session.history,
    );

    if (promptTokens.value > budget.availablePromptTokens) {
      throw StateError(
        'Prompt requires ${promptTokens.value} tokens, but the budget allows '
        '${budget.availablePromptTokens}. Compress history before assembling.',
      );
    }

    return AssembledPrompt(
      stablePrefix: stableInstructions,
      dynamicContext: dynamicContext,
      messages: session.history,
      budget: budget,
      promptTokens: promptTokens,
    );
  }

  static String _validateInstructions(String value) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(
        value,
        'stableInstructions',
        'The stable instruction prefix must not be empty.',
      );
    }
    return value;
  }
}
