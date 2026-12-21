/// Pure Dart domain API for Super Light Harness.
///
/// Domain types know nothing about Flutter, persistence, HTTP, or model
/// vendors. Adapters translate external data into these types.
library;

export 'src/cancellation/cancel_token.dart';
export 'src/capabilities/capability_skeleton.dart';
export 'src/capabilities/capability_manifest_decoder.dart';
export 'src/capabilities/capability_activation.dart';
export 'src/context/compression_result.dart';
export 'src/context/context_strategy_config.dart';
export 'src/conversation/message.dart';
export 'src/conversation/message_image.dart';
export 'src/conversation/session_state.dart';
export 'src/input/input_approval.dart';
export 'src/model/model_event.dart';
export 'src/prompt/assembled_prompt.dart';
export 'src/tokens/budget.dart';
export 'src/tokens/token_count.dart';
export 'src/tokens/usage.dart';
export 'src/trace/trace_record.dart';
export 'src/trace/trace_record_codec.dart';
export 'src/trace/trace_replay.dart';
