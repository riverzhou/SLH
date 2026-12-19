/// Authorship of a conversational message.
///
/// There is deliberately no `system` role here: the system prompt is assembled
/// separately into `AssembledPrompt.stablePrefix` and `dynamicContext`, so
/// timestamps or IDs cannot accidentally change the cache-stable prefix.
enum MessageRole { user, assistant, tool }

/// One immutable item in conversation history.
///
/// [id] is a stable caller-provided identity used for lists, selection, and
/// manual context removal. [content] is preserved verbatim; cleaning or
/// truncating tool output is the ContextManager's responsibility.
final class Message {
  Message({required this.id, required this.role, required this.content}) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Message id must not be empty.');
    }
  }

  final String id;
  final MessageRole role;
  final String content;

  bool get isUser => role == MessageRole.user;
  bool get isAssistant => role == MessageRole.assistant;
  bool get isTool => role == MessageRole.tool;

  @override
  bool operator ==(Object other) {
    return other is Message &&
        other.id == id &&
        other.role == role &&
        other.content == content;
  }

  @override
  int get hashCode => Object.hash(id, role, content);

  @override
  String toString() => 'Message(id: $id, role: ${role.name})';
}
