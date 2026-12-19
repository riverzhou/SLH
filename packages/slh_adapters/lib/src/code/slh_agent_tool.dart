/// Public, vendor-neutral tool contract used by the SLH code workspace.
///
/// The model-facing adapter (`HarnessModelGateway`) converts these to the
/// pinned agentic_harness tool shape internally. Vendor types never cross the
/// adapter public API.
final class SlhToolSpec {
  const SlhToolSpec({
    required this.name,
    required this.description,
    required this.inputSchema,
    this.readOnly = true,
    this.maxOutputChars = 24000,
    this.displayName,
  });

  final String name;
  final String description;
  final Map<String, Object?> inputSchema;
  final bool readOnly;
  final int maxOutputChars;
  final String? displayName;
}

final class SlhToolResult {
  const SlhToolResult({required this.text, this.isError = false});
  const SlhToolResult.error(String message) : text = message, isError = true;

  final String text;
  final bool isError;
}

abstract interface class SlhAgentTool {
  SlhToolSpec get spec;

  /// Execute one already-validated call. Expected failures should be returned
  /// as [SlhToolResult.error], not thrown.
  Future<SlhToolResult> call(Map<String, Object?> input);
}
