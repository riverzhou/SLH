/// Firewall interfaces for Super Light Harness.
///
/// These three roles are the only seam between SLH's domain/UI and any kernel,
/// inference backend, or adapter. They depend on `slh_domain` only.
library;

export 'src/context_manager.dart';
export 'src/model_gateway.dart';
export 'src/prompt_assembler.dart';
