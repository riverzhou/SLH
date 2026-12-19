/// Adapter-layer public API for Super Light Harness.
///
/// Public types here never mention agentic_harness types. They expose SLH's
/// stable-prefix PromptAssembler and exactly two provider gateways: OpenAI
/// Responses and Anthropic Messages. Local Strata uses the OpenAI Responses
/// gateway with a loopback base URL, not a third provider type. The
/// vendor-dependent Runner and ContextManager plumbing stays internal.
library;

export 'src/harness/harness_prompt_assembler.dart';
export 'src/harness/providers/anthropic_gateway.dart';
export 'src/harness/providers/openai_responses_gateway.dart';
export 'src/strategies/tool_output_truncator.dart';
