import 'message_image.dart';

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
  Message({
    required this.id,
    required this.role,
    required this.content,
    List<MessageImage> images = const [],
  }) : images = List.unmodifiable(images) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Message id must not be empty.');
    }
    if (this.images.isNotEmpty && role != MessageRole.user) {
      throw ArgumentError.value(
        images,
        'images',
        'Only user messages may carry images.',
      );
    }
    if (this.images.length > MessageImage.maxImagesPerMessage) {
      throw ArgumentError.value(
        images,
        'images',
        'At most ${MessageImage.maxImagesPerMessage} images are supported per '
            'message.',
      );
    }
  }

  final String id;
  final MessageRole role;
  final String content;
  final List<MessageImage> images;

  bool get isUser => role == MessageRole.user;
  bool get isAssistant => role == MessageRole.assistant;
  bool get isTool => role == MessageRole.tool;

  @override
  bool operator ==(Object other) {
    return other is Message &&
        other.id == id &&
        other.role == role &&
        other.content == content &&
        _sameImages(other.images, images);
  }

  @override
  int get hashCode => Object.hash(id, role, content, Object.hashAll(images));

  @override
  String toString() =>
      'Message(id: $id, role: ${role.name}${images.isEmpty ? '' : ', images: ${images.length}'})';

  static bool _sameImages(List<MessageImage> a, List<MessageImage> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
