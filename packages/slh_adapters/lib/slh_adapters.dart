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
export 'src/code/observation_tools.dart';
export 'src/code/slh_agent_tool.dart';
export 'src/code/workspace_instructions.dart';
export 'src/code/workspace_read_only_tools.dart';
export 'src/code/capability_manifest_install_store.dart';
export 'src/code/capability_manifest_activation_service.dart';
export 'src/plugins/mcp_stdio_plugin.dart';
export 'src/plugins/verification_check_tool.dart';
export 'src/code/trace_metadata_reader.dart';
export 'src/code/trace_metadata_writer.dart';
export 'src/strategies/tool_output_truncator.dart';
export 'src/strategies/trace_metadata_recorder.dart';
